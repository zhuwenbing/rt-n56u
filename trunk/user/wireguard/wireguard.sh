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
PID_FILE=$TMP_DIR/wireguard-go.pid
PORT_FILE=$TMP_DIR/wireguard.port
LAN_IF=br0
DEFAULT_PORT=51820

log() {
	logger -st wireguard "$*"
}

cfg() {
	nvram get "$1" 2>/dev/null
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

	command -v iptables >/dev/null 2>&1 && {
		delete_rule iptables -D INPUT -p udp --dport "$old_port" -j ACCEPT
		delete_rule iptables -D FORWARD -i "$WG_IF" -o "$LAN_IF" -j ACCEPT
		delete_rule iptables -D FORWARD -i "$LAN_IF" -o "$WG_IF" -m state --state RELATED,ESTABLISHED -j ACCEPT
		delete_rule iptables -t nat -D POSTROUTING -s "$old_net" -o "$LAN_IF" -j MASQUERADE
	}

	if command -v ip6tables >/dev/null 2>&1; then
		delete_rule ip6tables -D INPUT -p udp --dport "$old_port" -j ACCEPT
	fi
}

stop_wireguard() {
	local pid

	if [ -f "$PID_FILE" ]; then
		pid=$(cat "$PID_FILE" 2>/dev/null)
		[ -n "$pid" ] && kill "$pid" 2>/dev/null
		sleep 1
		[ -n "$pid" ] && kill -9 "$pid" 2>/dev/null
	fi

	killall -q wireguard 2>/dev/null
	ip link del "$WG_IF" 2>/dev/null
	cleanup_firewall
	rm -f "$PID_FILE" "$PORT_FILE"

	log "stopped"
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
		command -v "$WG" >/dev/null 2>&1 || return 1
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

	command -v "$WG" >/dev/null 2>&1 || return 1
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
	local net

	net=$(wireguard_network "$ADDRESS")

	if command -v iptables >/dev/null 2>&1; then
		iptables -I INPUT 1 -p udp --dport "$PORT" -j ACCEPT
		iptables -I FORWARD 1 -i "$WG_IF" -o "$LAN_IF" -j ACCEPT
		iptables -I FORWARD 1 -i "$LAN_IF" -o "$WG_IF" -m state --state RELATED,ESTABLISHED -j ACCEPT
		if [ "$LAN_NAT" = "1" ]; then
			iptables -t nat -A POSTROUTING -s "$net" -o "$LAN_IF" -j MASQUERADE
		fi
	fi

	if command -v ip6tables >/dev/null 2>&1; then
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
	[ -n "$peer_key" ] || {
		log "peer public key is empty"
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

	private_key=$(cat "$KEY_FILE" 2>/dev/null)
	[ -n "$private_key" ] || {
		log "server key is empty"
		return 1
	}

	stop_wireguard
	mkdir -p "$TMP_DIR" || return 1
	umask 077
	cat > "$RUN_CONF" <<EOF
[Interface]
PrivateKey = $private_key
ListenPort = $port

[Peer]
PublicKey = $peer_key
AllowedIPs = $peer_allowed
EOF

	command -v "$WGGO" >/dev/null 2>&1 || {
		log "wireguard-go is not installed"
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

	PORT=$port
	ADDRESS=$address
	LAN_NAT=$nat
	echo "$PORT" > "$PORT_FILE"
	setup_firewall
	log "started on UDP $PORT"
	return 0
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
	status)
		"$WG" show "$WG_IF" 2>/dev/null
		;;
	*)
		echo "Usage: $0 {start|stop|restart|status}" >&2
		exit 1
		;;
esac
