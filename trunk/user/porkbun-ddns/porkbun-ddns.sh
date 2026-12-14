#!/bin/sh
# Porkbun DDNS updater for Padavan (BusyBox ash)
# Updates existing A and/or AAAA records. Secrets are stored in /etc/storage.

PATH=/usr/sbin:/usr/bin:/sbin:/bin
PID=/tmp/porkbun-ddns.pid
STATE=/tmp/porkbun-ddns.state
LOG=/tmp/porkbun-ddns.log
API=https://api.porkbun.com/api/json/v3
CONF=/etc/storage/porkbun.conf
CA=/etc/ssl/certs/ca-certificates.crt
[ -f "$CA" ] || CA=/etc_ro/ssl/certs/ca-certificates.crt

log() {
	msg="$*"
	echo "$(date '+%F %T') $msg" >>"$LOG" 2>/dev/null
	logger -st porkbun-ddns "$msg" 2>/dev/null
}

cfg() {
	nvram get "$1" 2>/dev/null
}

trim() {
	echo "$1" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//'
}

parse_txt() {
	printf '%s\n' "$1" | sed -n 's/.*TXT[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1
}

sql_escape() {
	printf '%s' "$1" | sed "s/'/'\\\\''/g"
}

write_secrets() {
	api="$1"
	secret="$2"
	mkdir -p /etc/storage 2>/dev/null
	umask 077
	tmp="$CONF.tmp"
	{
		printf "PORKBUN_API_KEY='%s'\n" "$(sql_escape "$api")"
		printf "PORKBUN_SECRET_KEY='%s'\n" "$(sql_escape "$secret")"
	} >"$tmp" || return 1
	chmod 600 "$tmp" 2>/dev/null
	mv -f "$tmp" "$CONF" || return 1
	nvram set porkbun_has_key=1
	nvram commit
	return 0
}

load_secrets() {
	api_key=""
	secret=""
	if [ -f "$CONF" ]; then
		. "$CONF" 2>/dev/null
		api_key="${PORKBUN_API_KEY:-}"
		secret="${PORKBUN_SECRET_KEY:-}"
	fi

	# Migrate old nvram-stored keys once.
	if [ -z "$api_key" ] && [ -z "$secret" ]; then
		old_api=$(cfg porkbun_apikey)
		old_secret=$(cfg porkbun_secret)
		if [ -n "$old_api" ] && [ -n "$old_secret" ]; then
			write_secrets "$old_api" "$old_secret"
			api_key="$old_api"
			secret="$old_secret"
			nvram set porkbun_apikey=""
			nvram set porkbun_secret=""
			nvram commit
		fi
	fi

	if [ -n "$api_key" ] && [ -n "$secret" ]; then
		nvram set porkbun_has_key=1
	else
		nvram set porkbun_has_key=0
	fi
}

save_new_secrets() {
	new_api=$(cfg porkbun_apikey_new)
	new_secret=$(cfg porkbun_secret_new)
	[ -n "$new_api" ] || [ -n "$new_secret" ] || return 0

	load_secrets
	changed=0
	if [ -n "$new_api" ]; then
		api_key="$new_api"
		changed=1
	fi
	if [ -n "$new_secret" ]; then
		secret="$new_secret"
		changed=1
	fi
	if [ "$changed" = "1" ] && [ -n "$api_key" ] && [ -n "$secret" ]; then
		write_secrets "$api_key" "$secret"
	fi
	nvram set porkbun_apikey_new=""
	nvram set porkbun_secret_new=""
	nvram commit
}

get_ip4() {
	out=$(drill -4 @1.1.1.1 whoami.cloudflare TXT CH 2>/dev/null)
	ip=$(parse_txt "$out")
	[ -n "$ip" ] || {
		out=$(drill -4 @ns1.google.com o-o.myaddr.l.google.com TXT 2>/dev/null)
		ip=$(parse_txt "$out")
	}
	echo "$ip"
}

get_ip6() {
	# Only use a global address assigned to the WAN interface.
	# The IPv6 default route may fall back to a LAN address before WAN DHCPv6 completes.
	for iface in $(nvram get wan_ifname_t) $(nvram get wan_ifname) ppp0; do
		[ -n "$iface" ] || continue
		[ "$iface" = "br0" ] && continue
		ip=$(ip -6 addr show dev "$iface" scope global 2>/dev/null | sed -n 's/.*inet6 \([^/]*\)\/.*/\1/p' | grep -v '^fe80' | head -n 1)
		[ -n "$ip" ] && {
			echo "$ip"
			return 0
		}
	done

	return 1
}

state_get() {
	[ -f "$STATE" ] || return 0
	grep "^$1 " "$STATE" 2>/dev/null | head -n 1 | cut -d' ' -f2-
}

state_set() {
	tmp="$STATE.tmp"
	if [ -f "$STATE" ]; then
		grep -v "^$1 " "$STATE" >"$tmp" 2>/dev/null || : >"$tmp"
	else
		: >"$tmp"
	fi
	echo "$1 $2" >>"$tmp"
	mv -f "$tmp" "$STATE"
}

update_all() {
	[ "$(cfg porkbun_enable)" = "1" ] || return 0

	load_secrets
	domain=$(trim "$(cfg porkbun_domain)")
	hosts=$(cfg porkbun_hosts)
	types=$(cfg porkbun_types)
	interval=$(cfg porkbun_interval)

	[ -n "$types" ] || types=$(cfg porkbun_type)
	types=$(echo "$types" | tr ' ' ',')
	case "$types" in
		A|AAAA|A,AAAA) ;;
		*) types=AAAA ;;
	esac

	case "$interval" in
		''|*[!0-9]*) interval=5 ;;
	esac
	[ "$interval" -ge 1 ] || interval=5
	[ "$interval" -le 1440 ] || interval=1440

	if [ -z "$api_key" ] || [ -z "$secret" ] || [ -z "$domain" ] || [ -z "$hosts" ]; then
		log "missing API key, secret, domain or hosts"
		return 1
	fi

	case "$domain" in
		*[!A-Za-z0-9.-]*) log "invalid domain"; return 1 ;;
	esac

	for type in $(echo "$types" | tr ',' ' '); do
		case "$type" in
			A) ip=$(get_ip4) ;;
			AAAA) ip=$(get_ip6) ;;
			*) continue ;;
		esac
		if [ -z "$ip" ]; then
			log "WAN $type address not ready, skip update"
			continue
		fi

		for host in $(echo "$hosts" | tr ',' ' '); do
			host=$(trim "$host")
			[ -n "$host" ] || continue
			case "$host" in
				*[!A-Za-z0-9@._-]*) log "invalid host: $host"; continue ;;
			esac

			last=$(state_get "$type/$host")
			[ "$last" = "$ip" ] && continue

			if [ "$host" = "@" ]; then
				url="$API/dns/editByNameType/$domain/$type"
			else
				url="$API/dns/editByNameType/$domain/$type/$host"
			fi
			body=$(printf '{"apikey":"%s","secretapikey":"%s","content":"%s","ttl":"600"}' "$api_key" "$secret" "$ip")
			resp=$(printf '%s' "$body" | curl -sS --max-time 20 --cacert "$CA" -X POST --data-binary @- "$url" 2>&1)
			case "$resp" in
				*'"status":"SUCCESS"'*)
					log "updated $host $type $ip"
					state_set "$type/$host" "$ip"
					;;
				*'<!DOCTYPE html'*|*'<html'*)
					log "update failed for $host $type: HTTP error (not JSON); check subdomain and record existence"
					;;
				*)
					log "update failed for $host $type: $resp"
					;;
			esac
		done
	done
	return 0
}

run_loop() {
	trap 'rm -f "$PID"; exit 0' TERM INT
	while :; do
		[ "$(cfg porkbun_enable)" = "1" ] || {
			log "disabled, exiting"
			rm -f "$PID"
			exit 0
		}
		update_all
		interval=$(cfg porkbun_interval)
		case "$interval" in
			''|*[!0-9]*) interval=5 ;;
		esac
		[ "$interval" -ge 1 ] || interval=5
		[ "$interval" -le 1440 ] || interval=1440
		sleep $((interval * 60))
	done
}

start() {
	[ "$(cfg porkbun_enable)" = "1" ] || { log "disabled"; exit 0; }
	save_new_secrets
	load_secrets
	domain=$(trim "$(cfg porkbun_domain)")
	hosts=$(cfg porkbun_hosts)
	if [ -z "$api_key" ] || [ -z "$secret" ] || [ -z "$domain" ] || [ -z "$hosts" ]; then
		log "not started: missing API key, secret, domain or hosts"
		return 1
	fi

	if [ -f "$PID" ]; then
		pid=$(cat "$PID" 2>/dev/null)
		if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
			log "already running (pid $pid)"
			return 0
		fi
	fi

	rm -f "$STATE" "$PID"
	run_loop &
	echo $! >"$PID"
	log "started (pid $(cat "$PID"))"
	return 0
}

stop() {
	if [ -f "$PID" ]; then
		pid=$(cat "$PID" 2>/dev/null)
		[ -n "$pid" ] && kill "$pid" 2>/dev/null
		rm -f "$PID"
		log "stopped"
	else
		log "stopped (not running)"
	fi
}

status() {
	if [ -f "$PID" ]; then
		pid=$(cat "$PID" 2>/dev/null)
		if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
			echo "running (pid $pid)"
			return 0
		fi
	fi
	if [ "$(cfg porkbun_enable)" != "1" ]; then
		echo "stopped (disabled)"
		return 1
	fi
	if [ ! -f "$CONF" ]; then
		echo "stopped (no secrets)"
		return 1
	fi
	echo "stopped"
	return 1
}

case "$1" in
	start) start ;;
	stop) stop ;;
	restart) stop; start ;;
	status) status ;;
	update) save_new_secrets; update_all ;;
	save) save_new_secrets ;;
	*) echo "Usage: $0 {start|stop|restart|status|update|save}"; exit 1 ;;
esac
