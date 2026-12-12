#!/bin/sh

CONF=/tmp/smartdns.conf
FLAG=/tmp/smartdns.up
WD_PID=/tmp/smartdns_watchdog.pid
START_LOG=/tmp/smartdns.start.log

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

	if pidof smartdns >/dev/null 2>&1; then
		touch "$FLAG"
		start_watchdog
		logger -st smartdns "already running"
		return 0
	fi

	killall -q smartdns 2>/dev/null
	i=0
	while pidof smartdns >/dev/null 2>&1 && [ "$i" -lt 5 ]; do
		sleep 1
		i=$((i + 1))
	done
	if pidof smartdns >/dev/null 2>&1; then
		logger -st smartdns "old process did not exit, killing"
		killall -9 smartdns 2>/dev/null
		sleep 1
	fi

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

	echo "--- $(date '+%F %T') starting smartdns on port $port ---" >>"$START_LOG"
	/usr/bin/smartdns -c "$CONF" >>"$START_LOG" 2>&1 &
	sleep 2

	if pidof smartdns >/dev/null 2>&1; then
		touch "$FLAG"
		start_watchdog
		logger -st smartdns "started on port $port"
	else
		logger -st smartdns "start failed, retrying in 2 seconds"
		sleep 2
		echo "--- $(date '+%F %T') retry starting smartdns on port $port ---" >>"$START_LOG"
		/usr/bin/smartdns -c "$CONF" >>"$START_LOG" 2>&1 &
		sleep 2
		if pidof smartdns >/dev/null 2>&1; then
			touch "$FLAG"
			start_watchdog
			logger -st smartdns "started on port $port after retry"
			return 0
		fi

		stop_watchdog
		rm -f "$FLAG"
		logger -st smartdns "start failed, see $START_LOG"
		tail -n 10 "$START_LOG" 2>/dev/null | while IFS= read -r line; do
			[ -n "$line" ] && logger -st smartdns "startup: $line"
		done
		return 1
	fi
}

stop_smartdns() {
	local was_running
	was_running=0
	if pidof smartdns >/dev/null 2>&1 || [ -f "$WD_PID" ]; then
		was_running=1
	fi
	stop_watchdog
	killall -q smartdns 2>/dev/null
	rm -f "$FLAG"
	[ "$was_running" = "1" ] && logger -st smartdns "stopped"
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
