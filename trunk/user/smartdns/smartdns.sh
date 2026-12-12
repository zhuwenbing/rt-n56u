#!/bin/sh

CONF=/tmp/smartdns.conf
FLAG=/tmp/smartdns.up
WD_PID=/tmp/smartdns_watchdog.pid

stop_watchdog() {
	if [ -f "$WD_PID" ]; then
		kill "$(cat "$WD_PID")" 2>/dev/null
		rm -f "$WD_PID"
	fi
}

start_watchdog() {
	if [ -f "$WD_PID" ]; then
		wd=$(cat "$WD_PID" 2>/dev/null)
		if [ -n "$wd" ] && kill -0 "$wd" 2>/dev/null; then
			return 0
		fi
	fi

	(
		while :; do
			sleep 60
			[ "$(nvram get smartdns_enable)" = "1" ] || exit 0
			if ! pidof smartdns >/dev/null 2>&1; then
				logger -st smartdns "watchdog: restart smartdns"
				/usr/bin/smartdns.sh start >/dev/null 2>&1
			fi
		done
	) >/dev/null 2>&1 &
	echo $! > "$WD_PID"
}

start_smartdns() {
	[ "$(nvram get smartdns_enable)" = "1" ] || { stop_watchdog; rm -f "$FLAG"; logger -st smartdns "disabled"; return 0; }

	killall -q smartdns 2>/dev/null

	port=$(nvram get smartdns_port)
	case "$port" in ''|*[!0-9]*) port=6053 ;; esac
	[ "$port" -ge 1 ] && [ "$port" -le 65535 ] || port=6053

	cache=$(nvram get smartdns_cache)
	case "$cache" in ''|*[!0-9]*) cache=2048 ;; esac

	upstream=$(nvram get smartdns_upstream)
	[ -n "$upstream" ] || upstream="223.5.5.5 119.29.29.29"
	upstream=$(echo "$upstream" | tr ',' ' ')

	{
		echo "server-name smartdns"
		echo "bind 127.0.0.1:$port"
		echo "bind-tcp 127.0.0.1:$port"
		echo "cache-size $cache"
		echo "prefetch-domain yes"
		echo "serve-expired yes"
		echo "log-level error"
		echo "log-file /tmp/smartdns.log"
		echo "log-size 32k"
		echo "log-num 1"
		case "$(nvram get smartdns_tls_mode)" in
		1)
			echo "server 223.5.5.5 -bootstrap-dns"
			echo "server-https https://dns.alidns.com/dns-query"
			;;
		2)
			echo "server 223.5.5.5 -bootstrap-dns"
			echo "server-tls 223.5.5.5:853 -host-name dns.alidns.com -tls-host-verify dns.alidns.com"
			;;
		3)
			echo "server 119.29.29.29 -bootstrap-dns"
			echo "server-https https://doh.pub/dns-query"
			;;
		4)
			echo "server 119.29.29.29 -bootstrap-dns"
			echo "server-tls 119.29.29.29:853 -host-name dot.pub -tls-host-verify dot.pub"
			;;
		*)
			for s in $upstream; do
				case "$s" in
					127.0.0.1|127.0.0.1:*|localhost|localhost:*) continue ;;
				esac
				echo "server $s"
			done
			;;
		esac
	} > "$CONF"

	/usr/bin/smartdns -c "$CONF" &
	sleep 1

	if pidof smartdns >/dev/null 2>&1; then
		touch "$FLAG"
		start_watchdog
		logger -st smartdns "started on port $port"
	else
		stop_watchdog
		rm -f "$FLAG"
		logger -st smartdns "start failed, see /tmp/smartdns.log"
		return 1
	fi
}

stop_smartdns() {
	stop_watchdog
	killall -q smartdns 2>/dev/null
	rm -f "$FLAG"
	logger -st smartdns "stopped"
}

case "$1" in
start)
	start_smartdns
	;;
stop)
	stop_smartdns
	;;
restart)
	stop_smartdns
	start_smartdns
	;;
status)
	pidof smartdns
	;;
*)
	echo "Usage: $0 { start | stop | restart | status }"
	exit 1
	;;
esac
