#!/bin/sh
# WireGuard server using the userspace wireguard-go implementation.

PATH=/usr/sbin:/usr/bin:/sbin:/bin
export PATH

WG_IF=wg0
WG=/usr/bin/wg
WGGO=/usr/bin/wireguard

CONF_DIR=/etc/storage/wireguard
KEY_FILE=$CONF_DIR/server.key
TMP_DIR=/tmp/wireguard
RUN_CONF=$TMP_DIR/wg0.conf
CLIENT_CONF=$TMP_DIR/client.conf
PID_FILE=$TMP_DIR/wireguard-go.pid
PORT_FILE=$TMP_DIR/wireguard.port
WAN6_STATE=/tmp/wireguard.wan6
LAN_IF=br0
DEFAULT_PORT=51820
DEFAULT_CLIENT_ALLOWED="10.10.0.0/24"

log() {
	logger -st wireguard "$*"
}

cfg() {
	nvram get "$1" 2>/dev/null
}

have_cmd() {
	local cmd="$1" dir

	case "$cmd" in
		*/*)
			[ -x "$cmd" ]
			return $?
			;;
	esac

	for dir in /sbin /usr/sbin /bin /usr/bin; do
		[ -x "$dir/$cmd" ] && return 0
	done
	return 1
}

delete_rule() {
	# Remove duplicates left by previous runs.
	while "$@" 2>/dev/null; do
		:
	done
}

cleanup_firewall() {
	local old_port old_address old_net

	old_port=$(cat "$PORT_FILE" 2>/dev/null)
	[ -n "$old_port" ] || old_port=$(cfg wireguard_port)
	[ -n "$old_port" ] || old_port=$DEFAULT_PORT
	old_address=$(cfg wireguard_address)
	[ -n "$old_address" ] || old_address="10.10.0.1/24"
	old_net=$(wireguard_network "$old_address")

	have_cmd iptables && {
		delete_rule iptables -D INPUT -p udp --dport "$old_port" -j ACCEPT
		delete_rule iptables -D INPUT -i "$WG_IF" -p tcp --dport 80 -j ACCEPT
		delete_rule iptables -D FORWARD -i "$WG_IF" -o "$LAN_IF" -j ACCEPT
		delete_rule iptables -D FORWARD -i "$LAN_IF" -o "$WG_IF" -m state --state RELATED,ESTABLISHED -j ACCEPT
		delete_rule iptables -t nat -D POSTROUTING -s "$old_net" -o "$LAN_IF" -j MASQUERADE
	}

	if have_cmd ip6tables; then
		delete_rule ip6tables -D INPUT -p udp --dport "$old_port" -j ACCEPT
	fi
}

stop_wireguard() {
	local pid was_running

	was_running=0
	if [ -f "$PID_FILE" ]; then
		pid=$(cat "$PID_FILE" 2>/dev/null)
		[ -n "$pid" ] && was_running=1
		[ -n "$pid" ] && kill "$pid" 2>/dev/null
		sleep 1
		[ -n "$pid" ] && kill -9 "$pid" 2>/dev/null
	fi
	if pidof wireguard >/dev/null 2>&1 || ip link show "$WG_IF" >/dev/null 2>&1; then
		was_running=1
	fi

	killall -q wireguard 2>/dev/null
	ip link del "$WG_IF" 2>/dev/null
	cleanup_firewall
	rm -f "$PID_FILE" "$PORT_FILE"

	[ "$was_running" = "1" ] && log "stopped"
}

save_key() {
	local new_key

	new_key=$(cfg wireguard_private_key_new | tr -d ' \r\n\t')
	mkdir -p "$CONF_DIR" || return 1
	umask 077

	if [ -n "$new_key" ]; then
		printf '%s\n' "$new_key" > "$KEY_FILE.tmp" || return 1
		chmod 600 "$KEY_FILE.tmp"
		mv -f "$KEY_FILE.tmp" "$KEY_FILE" || return 1
		nvram set wireguard_private_key_new=""
	fi

	if [ ! -s "$KEY_FILE" ]; then
		have_cmd "$WG" || {
			log "wg is not executable: $WG"
			return 1
		}
		"$WG" genkey > "$KEY_FILE.tmp" || return 1
		chmod 600 "$KEY_FILE.tmp"
		mv -f "$KEY_FILE.tmp" "$KEY_FILE" || return 1
	fi

	chmod 600 "$KEY_FILE"
	nvram set wireguard_has_key=1
	nvram commit
	return 0
}

update_public_key() {
	local pub old

	have_cmd "$WG" || {
		log "wg is not executable: $WG"
		return 1
	}
	pub=$("$WG" pubkey < "$KEY_FILE" 2>/dev/null | head -n1)
	[ -n "$pub" ] || return 1
	old=$(cfg wireguard_server_pubkey)
	if [ "$old" != "$pub" ]; then
		nvram set wireguard_server_pubkey="$pub"
		nvram commit
	fi
	return 0
}

valid_port() {
	case "$1" in
		''|*[!0-9]*) return 1 ;;
	esac
	[ "$1" -ge 1 ] 2>/dev/null && [ "$1" -le 65535 ] 2>/dev/null
}

valid_address() {
	local host prefix

	case "$1" in
		*/*) ;;
		*) return 1 ;;
	esac

	host=${1%/*}
	prefix=${1#*/}
	case "$host" in
		''|*[!0-9.]*) return 1 ;;
	esac
	case "$prefix" in
		''|*[!0-9]*) return 1 ;;
	esac
	[ "$prefix" -le 32 ] 2>/dev/null
}

valid_endpoint() {
	case "$1" in
		''|*[[:space:]]*|*/*) return 1 ;;
		\[*\]:*) return 1 ;;
		*:*:*) return 0 ;;
		*:*) return 1 ;;
		*) return 0 ;;
	esac
}

wireguard_network() {
	local host prefix

	host=${1%/*}
	prefix=${1#*/}
	case "$prefix" in
		24) echo "$(echo "$host" | cut -d. -f1-3).0/24" ;;
		16) echo "$(echo "$host" | cut -d. -f1-2).0.0/16" ;;
		8) echo "$(echo "$host" | cut -d. -f1).0.0.0/8" ;;
		*) echo "$1" ;;
	esac
}

setup_firewall() {
	local net webui

	net=$(wireguard_network "$ADDRESS")
	webui=$(cfg wireguard_webui)
	[ -n "$webui" ] || webui=1

	if have_cmd iptables; then
		iptables -I INPUT 1 -p udp --dport "$PORT" -j ACCEPT
		if [ "$webui" = "1" ]; then
			iptables -I INPUT 1 -i "$WG_IF" -p tcp --dport 80 -j ACCEPT
		fi
		iptables -I FORWARD 1 -i "$WG_IF" -o "$LAN_IF" -j ACCEPT
		iptables -I FORWARD 1 -i "$LAN_IF" -o "$WG_IF" -m state --state RELATED,ESTABLISHED -j ACCEPT
		if [ "$LAN_NAT" = "1" ]; then
			iptables -t nat -A POSTROUTING -s "$net" -o "$LAN_IF" -j MASQUERADE
		fi
	fi

	if have_cmd ip6tables; then
		ip6tables -I INPUT 1 -p udp --dport "$PORT" -j ACCEPT
	fi

	[ -w /proc/sys/net/ipv4/ip_forward ] && echo 1 > /proc/sys/net/ipv4/ip_forward
}

start_wireguard() {
	local enabled port address peer_key peer_allowed private_key nat

	enabled=$(cfg wireguard_enable)
	[ "$enabled" = "1" ] || {
		log "disabled"
		return 0
	}

	port=$(cfg wireguard_port)
	[ -n "$port" ] || port=$DEFAULT_PORT
	address=$(cfg wireguard_address)
	[ -n "$address" ] || address="10.10.0.1/24"
	peer_key=$(cfg wireguard_peer_public_key)
	peer_allowed=$(cfg wireguard_peer_allowed_ips)
	[ -n "$peer_allowed" ] || peer_allowed="10.10.0.2/32"
	nat=$(cfg wireguard_lan_nat)
	[ -n "$nat" ] || nat=1

	valid_port "$port" || {
		log "invalid listen port: $port"
		return 1
	}
	valid_address "$address" || {
		log "invalid interface address: $address"
		return 1
	}
	[ -n "$peer_key" ] || log "no client peer configured"
	if ip link show "$WG_IF" >/dev/null 2>&1 && [ -f "$PID_FILE" ]; then
		log "already running on $WG_IF"
		return 0
	fi
	log "starting on UDP $port, address $address"

	save_key || {
		log "failed to prepare server key"
		return 1
	}
	update_public_key || {
		log "failed to derive server public key"
		return 1
	}

	private_key=$(cat "$KEY_FILE" 2>/dev/null)
	[ -n "$private_key" ] || {
		log "server key is empty"
		return 1
	}

	stop_wireguard
	mkdir -p "$TMP_DIR" || return 1
	umask 077
	{
		echo "[Interface]"
		echo "PrivateKey = $private_key"
		echo "ListenPort = $port"
		if [ -n "$peer_key" ]; then
			echo
			echo "[Peer]"
			echo "PublicKey = $peer_key"
			echo "AllowedIPs = $peer_allowed"
		fi
	} > "$RUN_CONF"

	have_cmd "$WGGO" || {
		log "wireguard-go is not executable: $WGGO"
		return 1
	}

	"$WGGO" "$WG_IF" >/tmp/wireguard-go.log 2>&1 &
	pid=$!
	echo "$pid" > "$PID_FILE"

	i=0
	while [ $i -lt 10 ]; do
		ip link show "$WG_IF" >/dev/null 2>&1 && break
		i=$((i + 1))
		sleep 1
	done
	ip link show "$WG_IF" >/dev/null 2>&1 || {
		log "wg0 interface did not appear"
		stop_wireguard
		return 1
	}

	ip addr add "$address" dev "$WG_IF" 2>/dev/null
	ip link set mtu 1420 dev "$WG_IF"
	ip link set "$WG_IF" up

	"$WG" setconf "$WG_IF" "$RUN_CONF" || {
		log "wg setconf failed"
		stop_wireguard
		return 1
	}
	if [ -n "$peer_key" ]; then
		log "client peer configured on $WG_IF"
	else
		log "waiting for client peer on $WG_IF"
	fi

	PORT=$port
	ADDRESS=$address
	LAN_NAT=$nat
	echo "$PORT" > "$PORT_FILE"
	log "applying firewall rules"
	setup_firewall
	log "started on UDP $PORT"
	return 0
}

export_client() {
	local endpoint client_address client_allowed dns port server_pub
	local old_peer client_private client_public endpoint_host was_enabled

	endpoint=$(cfg wireguard_endpoint | tr -d '[:space:]')
	client_address=$(cfg wireguard_peer_allowed_ips)
	client_allowed=$(cfg wireguard_client_allowed_ips | tr -d '\r\n')
	dns=$(cfg wireguard_client_dns | tr -d '\r\n')
	port=$(cfg wireguard_port)
	was_enabled=$(cfg wireguard_enable)

	[ -n "$client_address" ] || client_address="10.10.0.2/32"
	[ -n "$client_allowed" ] || client_allowed="$DEFAULT_CLIENT_ALLOWED"
	[ -n "$port" ] || port=$DEFAULT_PORT

	valid_endpoint "$endpoint" || {
		log "invalid endpoint: $endpoint"
		return 1
	}
	valid_address "$client_address" || {
		log "invalid client address: $client_address"
		return 1
	}
	valid_port "$port" || {
		log "invalid listen port: $port"
		return 1
	}

	have_cmd "$WG" || {
		log "wg is not executable: $WG"
		return 1
	}

	save_key || {
		log "failed to prepare server key"
		return 1
	}
	update_public_key || {
		log "failed to derive server public key"
		return 1
	}
	server_pub=$(cfg wireguard_server_pubkey)
	[ -n "$server_pub" ] || {
		log "server public key is empty"
		return 1
	}

	client_private=$("$WG" genkey 2>/dev/null) || {
		log "failed to generate client key"
		return 1
	}
	client_public=$(printf '%s\n' "$client_private" | "$WG" pubkey 2>/dev/null) || {
		log "failed to derive client public key"
		return 1
	}
	[ -n "$client_private" ] && [ -n "$client_public" ] || {
		log "generated client key is empty"
		return 1
	}

	mkdir -p "$TMP_DIR" || return 1
	umask 077
	case "$endpoint" in
		\[*\]) endpoint_host="$endpoint" ;;
		*:*) endpoint_host="[$endpoint]" ;;
		*) endpoint_host="$endpoint" ;;
	esac

	{
		echo "[Interface]"
		echo "PrivateKey = $client_private"
		echo "Address = $client_address"
		[ -n "$dns" ] && echo "DNS = $dns"
		echo
		echo "[Peer]"
		echo "PublicKey = $server_pub"
		echo "Endpoint = $endpoint_host:$port"
		echo "AllowedIPs = $client_allowed"
		echo "PersistentKeepalive = 25"
	} > "$CLIENT_CONF" || {
		log "failed to write client config"
		return 1
	}
	chmod 600 "$CLIENT_CONF"

	old_peer=$(cfg wireguard_peer_public_key)
	nvram set wireguard_peer_public_key="$client_public"
	nvram commit

	if [ "$was_enabled" = "1" ]; then
		stop_wireguard
		if ! start_wireguard; then
			rm -f "$CLIENT_CONF"
			nvram set wireguard_peer_public_key="$old_peer"
			nvram commit
			start_wireguard
			log "failed to apply generated client"
			return 1
		fi
	fi

	log "client config generated"
	return 0
}

ensure_wireguard() {
	[ "$(cfg wireguard_enable)" = "1" ] || return 0

	current=$(wan_ipv6)
	last=$(cat "$WAN6_STATE" 2>/dev/null)

	if [ -z "$current" ] && [ "$(cfg ip6_lan_auto)" = "1" ] &&
		! ip -6 addr show dev "$LAN_IF" scope global 2>/dev/null | grep -q 'inet6 '; then
		log "waiting for LAN IPv6 address on $LAN_IF"
		return 0
	fi

	if ip link show "$WG_IF" >/dev/null 2>&1; then
		if [ -n "$current" ] && { [ -z "$last" ] || [ "$current" != "$last" ]; }; then
			if [ -z "$last" ]; then
				log "WAN IPv6 ready, restarting on $WG_IF"
			else
				log "WAN IPv6 changed, restarting on $WG_IF"
			fi
			stop_wireguard
			if start_wireguard; then
				echo "$current" >"$WAN6_STATE"
			fi
			return 0
		fi

		[ -n "$current" ] && echo "$current" >"$WAN6_STATE"
		refresh_firewall
		return 0
	fi

	if start_wireguard; then
		[ -n "$current" ] && echo "$current" >"$WAN6_STATE"
	fi
}

wan_ipv6() {
	local iface ip
	for iface in $(nvram get wan_ifname_t) $(nvram get wan_ifname) ppp0; do
		[ -n "$iface" ] || continue
		[ "$iface" = "br0" ] && continue
		# 跳过临时地址和已废弃地址，避免隐私地址轮换时误判为地址变化
		ip=$(ip -6 addr show dev "$iface" scope global 2>/dev/null | grep -v -e 'temporary' -e 'deprecated' | sed -n 's/.*inet6 \([^/]*\)\/.*/\1/p' | grep -v '^fe80' | head -n 1)
		[ -n "$ip" ] && {
			echo "$ip"
			return 0
		}
	done

	return 1
}

refresh_firewall() {
	[ "$(cfg wireguard_enable)" = "1" ] || return 0

	if ip link show "$WG_IF" >/dev/null 2>&1; then
		# PORT/ADDRESS/LAN_NAT 只在 start_wireguard 里赋值，独立进程调用时需要重新读取
		PORT=$(cat "$PORT_FILE" 2>/dev/null)
		[ -n "$PORT" ] || PORT=$(cfg wireguard_port)
		[ -n "$PORT" ] || PORT=$DEFAULT_PORT
		ADDRESS=$(cfg wireguard_address)
		[ -n "$ADDRESS" ] || ADDRESS="10.10.0.1/24"
		LAN_NAT=$(cfg wireguard_lan_nat)
		[ -n "$LAN_NAT" ] || LAN_NAT=1
		log "refreshing firewall rules"
		cleanup_firewall
		setup_firewall
	else
		log "interface not running, firewall refresh skipped"
	fi
}

case "$1" in
	start)
		start_wireguard
		;;
	stop)
		stop_wireguard
		;;
	restart)
		stop_wireguard
		start_wireguard
		;;
	firewall)
		refresh_firewall
		;;
	ensure)
		ensure_wireguard
		;;
	export-client)
		export_client
		;;
	status)
		"$WG" show "$WG_IF" 2>/dev/null
		;;
	*)
		echo "Usage: $0 {start|stop|restart|firewall|ensure|export-client|status}" >&2
		exit 1
		;;
esac
