#!/bin/sh
# =====================================================================
#  Game Mode per Asuswrt-Merlin 3006.102.x
#  Priorita' del traffico di gioco sulle altre connessioni, come la
#  "Traffic Prioritisation" del NetDuma: il router limita la linea poco
#  sotto la sua velocita' (cosi' la coda resta nel router e non nel
#  modem) e fa passare sempre per primi i pacchetti della partita.
#
#  Modi: off    = spento
#        auto   = si attiva da solo quando inizi a giocare e si spegne
#                 dopo GM_HOLD secondi senza traffico di gioco
#        always = sempre attivo
#
#  Classi (download su br0, upload sull'interfaccia WAN), HTB:
#    1:10 Gioco    prio 0  (partite rilevate, porte dei giochi scelti)
#    1:20 Alta     prio 1  (dispositivi ad alta priorita', DNS)
#    1:30 Normale  prio 2  (tutto il resto, classe predefinita)
#    1:40 Bassa    prio 3  (dispositivi a bassa priorita', con un tetto)
#
#  Uso:  gamemode.sh install | uninstall | start | stop | restart
#                    status | check | remount | on | auto | off
# =====================================================================

VERSION="1.0.12"
# GM_*: percorsi alternativi, usati solo dai test in locale
ADDON_DIR="${GM_ADDON:-/jffs/addons/gamemode}"
SCRIPT_PATH="$ADDON_DIR/gamemode.sh"
PAGE_SRC="$ADDON_DIR/gamemode.asp"
WEB_DIR="${GM_WEB:-/www/user/gamemode}"   # servito come /user/gamemode/
TMP_DIR="${GM_TMP:-/tmp/gamemode}"
CT_FILE="${GM_CT:-/proc/net/nf_conntrack}"
LEASES="${GM_LEASES:-/var/lib/misc/dnsmasq.leases}"
UPTIME="${GM_UPTIME:-/proc/uptime}"
CT_UDP_TO="${GM_UDPTO:-/proc/sys/net/netfilter/nf_conntrack_udp_timeout_stream}"
NM_STATUS="${GM_NMSTATUS:-/www/user/netmon/status.js}"   # Monitor Linea, se installato
GF_HOSTS="/tmp/geofilter/hosts"                            # Geo-Filter, se installato
PID_FILE="$TMP_DIR/daemon.pid"
RELOAD_FLAG="$TMP_DIR/reload"
FLOWS="$TMP_DIR/flows"       # dev peer rport lport up_Bps down_Bps why

# Marchio dei pacchetti: bit 0-2 (gli stessi della QoS tradizionale ASUS,
# che deve essere spenta). 1 = gioco, 2 = alta, 3 = bassa, 0 = normale.
MASK=0x7
M_GAME=0x1; M_HI=0x2; M_LO=0x3
CHAIN=GAMEMODE

GM_HOLD=90              # s senza traffico di gioco prima di spegnersi (modo auto)
MIN_RATE=1500           # B/s: sotto questa velocita' un flusso UDP non e' una partita
MAX_RATE=150000         # B/s: sopra e' uno streaming o un download, non una partita
MIN_DIR=200             # B/s minimi in ciascuna direzione (le partite parlano in tutte e due)
FLOW_TIMEOUT=600        # s di vita di un server di gioco nella lista dopo l'ultimo pacchetto visto
# Porte remote mai considerate partite dal rilevamento automatico:
# VPN (OpenVPN, L2TP, IPsec, WireGuard), STUN/TURN, Zoom, Google Meet.
AUTO_EXCLUDE="1194 1701 3478-3481 4500 5349 8801-8810 19302-19309 51820"
PROFILE_KEYS="cod fortnite valorant apex eafc rocket overwatch steam psn xbox"

[ -f /usr/sbin/helper.sh ] && . /usr/sbin/helper.sh

log() {
	logger -t "GameMode" "$*" 2>/dev/null
	[ -t 1 ] && echo "GameMode: $*"
	return 0    # chi chiama (es. activate) restituisce il valore di log
}

setting() {
	_v="$(am_settings_get "gamemode_$1" 2>/dev/null)"
	[ -z "$_v" ] && _v="$2"
	printf '%s' "$_v"
}

# controlli senza processi esterni (girano anche nel ciclo del daemon)
is_int() { case "$1" in ''|*[!0-9]*) return 1 ;; esac; return 0; }
is_ip() {
	case "$1" in ''|*[!0-9.]*|.*|*.|*..*) return 1 ;; esac
	_o="$IFS"; IFS=.; set -- $1; IFS="$_o"
	[ $# -eq 4 ] || return 1
	for _x; do [ "${#_x}" -le 3 ] && [ "$_x" -le 255 ] || return 1; done
	return 0
}
# Percorso di un programma (nelle cartelle del PATH e in quelle di sistema).
# Non si usa "command -v": la busybox del firmware puo' non averlo, e "fc"
# e' anche un comando interno della shell (serve il programma vero).
find_bin() {
	_o="$IFS"; IFS=:
	for _b in ${GM_HWBIN:-$PATH:/bin:/sbin:/usr/bin:/usr/sbin}; do
		[ -n "$_b" ] && [ -x "$_b/$1" ] && [ ! -d "$_b/$1" ] && { IFS="$_o"; echo "$_b/$1"; return 0; }
	done
	IFS="$_o"
	return 1
}
have() { find_bin "$1" >/dev/null; }
qos_on() { [ "$(nvram get qos_enable 2>/dev/null)" = "1" ]; }

# "a,b,c" -> solo gli IP validi, separati da spazio
ip_list() {
	_out=""
	for _i in $(echo "$1" | tr ',' ' '); do is_ip "$_i" && _out="$_out $_i"; done
	echo "${_out# }"
}

# ---------------------------------------------------------------------
#  Profili dei giochi: porte UDP. r: = porta del server, l: = porta locale
#  (del dispositivo). Valgono solo per i dispositivi da gioco, se scelti.
#  La pagina mostra le porte da qui (campo "profiles" di status.js).
# ---------------------------------------------------------------------
profile_ports() {
	case "$1" in
		cod)       echo "l:3074-3079 r:3074-3079 r:44998" ;;   # Call of Duty / Warzone
		fortnite)  echo "r:9000-9100" ;;
		valorant)  echo "r:7000-8000 r:8180-8181" ;;
		apex)      echo "r:37000-40000" ;;
		eafc)      echo "r:3659 r:9000-9999" ;;               # EA Sports FC / Battlefield
		rocket)    echo "r:7000-9000" ;;
		overwatch) echo "r:26400-27000" ;;
		steam)     echo "r:27015-27200" ;;                     # CS2, Dota 2, Steam Datagram Relay
		psn)       echo "l:3478-3479 r:3478-3479 r:3658" ;;    # PlayStation Network
		xbox)      echo "l:3074 r:3074 r:3544" ;;              # Xbox Live
	esac
}

profiles_js() {
	_s=""
	for _k in $PROFILE_KEYS; do _s="$_s${_s:+,}\"$_k\":\"$(profile_ports "$_k")\""; done
	echo "$_s"
}

# Tutte le regole di porta attive (profili scelti + porte personalizzate),
# separate da uno spazio
port_rules() {
	_r=""
	for _p in $(echo "$CFG_PROFILES" | tr ',' ' '); do _r="$_r $(profile_ports "$_p")"; done
	for _p in $(echo "$CFG_PORTS" | tr ',' ' '); do
		case "$_p" in [lr]:*) ;; *) continue ;; esac
		_v="${_p#?:}"; _a="${_v%-*}"; _b="${_v#*-}"
		echo "$_v" | grep -qE '^[0-9]{1,5}(-[0-9]{1,5})?$' &&
			[ "$_a" -ge 1 ] && [ "$_b" -le 65535 ] && [ "$_a" -le "$_b" ] && _r="$_r $_p"
	done
	echo "$_r" | tr ' ' '\n' | awk 'NF && !s[$0]++ { printf "%s%s", (n++ ? " " : ""), $0 }'
}

# Impostazioni della pagina: cambiano solo con "Applica" (RELOAD_FLAG)
load_settings() {
	CFG_MODE="$(setting mode auto)"
	case "$CFG_MODE" in off|auto|always) ;; *) CFG_MODE=auto ;; esac
	CFG_DOWN="$(setting down 0)"; is_int "$CFG_DOWN" || CFG_DOWN=0
	CFG_UP="$(setting up 0)"; is_int "$CFG_UP" || CFG_UP=0
	CFG_PCT="$(setting pct 90)"; is_int "$CFG_PCT" || CFG_PCT=90
	[ "$CFG_PCT" -lt 50 ] && CFG_PCT=50; [ "$CFG_PCT" -gt 100 ] && CFG_PCT=100
	CFG_LOMAX="$(setting lomax 50)"; is_int "$CFG_LOMAX" || CFG_LOMAX=50
	[ "$CFG_LOMAX" -lt 5 ] && CFG_LOMAX=5; [ "$CFG_LOMAX" -gt 100 ] && CFG_LOMAX=100
	CFG_DEVS="$(ip_list "$(setting devs '')")"
	CFG_HI="$(ip_list "$(setting hi '')")"
	CFG_LO="$(ip_list "$(setting lo '')")"
	CFG_PROFILES="$(setting profiles cod | tr -cd 'a-z,')"
	CFG_PORTS="$(setting ports '' | tr -cd 'lr0-9:,-')"
	CFG_AUTODET="$(setting autodet 1)"
	RULES="$(port_rules)"
}

# Stato del router che puo' cambiare da solo (interfacce, velocita' dal
# Monitor Linea): il controllo ogni 30 s rilegge solo questo.
load_env() {
	LAN_IF="$(nvram get lan_ifname 2>/dev/null)"; [ -n "$LAN_IF" ] || LAN_IF="br0"
	LAN_IP="$(nvram get lan_ipaddr 2>/dev/null)"; [ -n "$LAN_IP" ] || LAN_IP="192.168.50.1"
	LAN_MASK="$(nvram get lan_netmask 2>/dev/null)"; [ -n "$LAN_MASK" ] || LAN_MASK="255.255.255.0"
	# con PPPoE l'upload esce da ppp0, non dalla porta fisica
	case "$(nvram get wan0_proto 2>/dev/null)" in
		pppoe|pptp|l2tp) WAN_IF="$(nvram get wan0_pppoe_ifname 2>/dev/null)" ;;
		*) WAN_IF="$(nvram get wan0_ifname 2>/dev/null)" ;;
	esac
	[ -n "$WAN_IF" ] || WAN_IF="eth0"
	read -r UDP_TO 2>/dev/null < "$CT_UDP_TO"; is_int "$UDP_TO" || UDP_TO=180
	find_speed
}

load_config() { load_settings; load_env; }

# Velocita' della linea in kbps: impostata qui, altrimenti quella impostata
# nel Monitor Linea. La sua stima (massimo visto in 24 ore) puo' essere molto
# sotto la linea vera: resta in EST_D/EST_U solo come suggerimento per la pagina.
find_speed() {
	SPEED_SRC="gamemode"; EST_D=0; EST_U=0
	DOWN_K=$((CFG_DOWN * 1000)); UP_K=$((CFG_UP * 1000))
	if [ "$DOWN_K" -eq 0 ] || [ "$UP_K" -eq 0 ]; then
		DOWN_K=0; UP_K=0; SPEED_SRC="none"
		_d="$(am_settings_get netmon_down 2>/dev/null)"; _u="$(am_settings_get netmon_up 2>/dev/null)"
		if is_int "$_d" && is_int "$_u" && [ "$_d" -gt 0 ] && [ "$_u" -gt 0 ]; then
			DOWN_K=$((_d * 1000)); UP_K=$((_u * 1000)); SPEED_SRC="netmon"
		elif [ -s "$NM_STATUS" ]; then
			# shellcheck disable=SC2046
			set -- $(sed -n 's/.*"cap":{"down":\([0-9]*\),"up":\([0-9]*\).*/\1 \2/p' "$NM_STATUS")
			if [ -n "$1" ] && [ "$1" -gt 1000 ] && [ "$2" -gt 1000 ]; then EST_D="$1"; EST_U="$2"; fi
		fi
	fi
	LIM_D=$((DOWN_K * CFG_PCT / 100)); LIM_U=$((UP_K * CFG_PCT / 100))
}

# Avvisi per la pagina (separati da spazio)
check_warnings() {
	WARN=""
	qos_on && WARN="$WARN qos"
	if [ "$SPEED_SRC" = "none" ]; then
		if [ "$EST_D" -gt 0 ]; then WARN="$WARN autospeed"; else WARN="$WARN nospeed"; fi
	fi
	[ "${FW_ERR:-0}" -gt 0 ] && WARN="$WARN fwerr"
	[ "${TC_ERR:-0}" -gt 0 ] && WARN="$WARN tcerr"
	[ "${CT_STALL:-0}" -gt 0 ] && WARN="$WARN ctstall"
	have ipset || WARN="$WARN noipset"
	have tc || WARN="$WARN notc"
	WARN="${WARN# }"
}

# Comandi che devono riuscire. $1 = FW o TC: l'errore viene contato in
# FW_ERR / TC_ERR e il primo comando fallito (ripulito per il JSON) resta in
# FW_CMD / TC_CMD e finisce nel log. fw_apply e shape_on li azzerano.
must() {
	_k="$1"; shift
	"$@" 2>/dev/null && return 0
	eval "${_k}_ERR=\$((${_k}_ERR + 1)); _c=\"\$${_k}_CMD\""
	if [ -z "$_c" ]; then
		_c="$(printf '%s' "$*" | tr -d '"\\' | cut -c1-200)"
		eval "${_k}_CMD=\"\$_c\""
		log "Errore: $*"
	fi
	return 1
}

# ---------------------------------------------------------------------
#  Firewall: marca i pacchetti (iptables mangle) e liste di indirizzi (ipset)
# ---------------------------------------------------------------------
ipt() { iptables -t mangle "$@" 2>/dev/null; }    # puo' fallire (-C, -D, -N, -F, -X)
ipta() { must FW iptables -t mangle "$@"; }       # deve riuscire

set_fill() {   # $1 nome, $2 lista di IP
	must FW ipset -exist create "$1" hash:ip
	ipset flush "$1" 2>/dev/null
	for _i in $2; do ipset -exist add "$1" "$_i" 2>/dev/null; done
}

fw_apply() {
	FW_ERR=0; FW_CMD=""
	must FW ipset -exist create gm_flow hash:ip,port timeout "$FLOW_TIMEOUT"
	set_fill gm_dev "$CFG_DEVS"
	set_fill gm_hi "$CFG_HI"
	set_fill gm_lo "$CFG_LO"
	ipt -N "$CHAIN"; ipt -F "$CHAIN"
	ipt -N GM_GAME; ipt -F GM_GAME
	ipta -A GM_GAME -j MARK --set-mark "$M_GAME/$MASK"
	ipta -A GM_GAME -j CONNMARK --set-mark "$M_GAME/$MASK"

	# i bit 0-2 del pacchetto sono solo nostri: si azzerano, poi una connessione
	# gia' riconosciuta come gioco resta gioco fino alla fine. Si guarda solo il
	# valore 1 del connmark: altri valori lasciati da altre funzioni non contano.
	ipta -A "$CHAIN" -j MARK --set-mark "0x0/$MASK"
	ipta -A "$CHAIN" -m connmark --mark "$M_GAME/$MASK" -j MARK --set-mark "$M_GAME/$MASK"
	ipta -A "$CHAIN" -m mark --mark "$M_GAME/$MASK" -j RETURN
	# server di gioco rilevati (andata e ritorno)
	ipta -A "$CHAIN" -m set --match-set gm_flow dst,dst -j GM_GAME
	ipta -A "$CHAIN" -m set --match-set gm_flow src,src -j GM_GAME
	# porte dei giochi: solo per i dispositivi da gioco, se ne sono stati scelti
	if [ -n "$CFG_DEVS" ]; then
		_out="-m set --match-set gm_dev src"; _in="-m set --match-set gm_dev dst"
	else
		_out="-s $LAN_IP/$LAN_MASK"; _in="-d $LAN_IP/$LAN_MASK"
	fi
	for _r in $RULES; do
		_p="$(echo "${_r#?:}" | tr '-' ':')"
		case "$_r" in
			r:*) # shellcheck disable=SC2086
			     ipta -A "$CHAIN" -p udp $_out --dport "$_p" -j GM_GAME
			     # shellcheck disable=SC2086
			     ipta -A "$CHAIN" -p udp $_in --sport "$_p" -j GM_GAME ;;
			l:*) # shellcheck disable=SC2086
			     ipta -A "$CHAIN" -p udp $_out --sport "$_p" -j GM_GAME
			     # shellcheck disable=SC2086
			     ipta -A "$CHAIN" -p udp $_in --dport "$_p" -j GM_GAME ;;
		esac
	done
	ipta -A "$CHAIN" -m mark --mark "$M_GAME/$MASK" -j RETURN
	# priorita' per dispositivo (scelte a mano), poi le risposte DNS
	ipta -A "$CHAIN" -m set --match-set gm_hi src -j MARK --set-mark "$M_HI/$MASK"
	ipta -A "$CHAIN" -m set --match-set gm_hi dst -j MARK --set-mark "$M_HI/$MASK"
	ipta -A "$CHAIN" -m set --match-set gm_lo src -j MARK --set-mark "$M_LO/$MASK"
	ipta -A "$CHAIN" -m set --match-set gm_lo dst -j MARK --set-mark "$M_LO/$MASK"
	ipta -A "$CHAIN" -p udp --dport 53 -j MARK --set-mark "$M_HI/$MASK"
	ipta -A "$CHAIN" -p udp --sport 53 -j MARK --set-mark "$M_HI/$MASK"
	ipt -C FORWARD -j "$CHAIN" || ipta -I FORWARD 1 -j "$CHAIN"
	[ "$FW_ERR" -gt 0 ] && log "Regole del firewall: $FW_ERR comandi falliti, le partite potrebbero non avere priorita'"
	return 0
}

fw_present() { ipt -C FORWARD -j "$CHAIN"; }

fw_remove() {
	while ipt -D FORWARD -j "$CHAIN"; do :; done
	ipt -F "$CHAIN"; ipt -X "$CHAIN"
	ipt -F GM_GAME; ipt -X GM_GAME
	for _s in gm_flow gm_dev gm_hi gm_lo; do ipset destroy "$_s" 2>/dev/null; done
}

# ---------------------------------------------------------------------
#  Accelerazione hardware: i flussi accelerati (Flow Cache / Runner) non
#  passano dalle code di Linux, quindi va spenta finche' il Game Mode lavora.
#  Si riaccende solo se non era spenta nelle impostazioni del router.
# ---------------------------------------------------------------------

# Cerca i programmi una volta sola; HW = na (non c'e') / on / off
hw_detect() {
	[ -n "$HW_DONE" ] && return 0
	HW_DONE=1
	FC_BIN="$(find_bin fc)"; RN_BIN="$(find_bin runner)"
	HW="na"; [ -n "$FC_BIN$RN_BIN" ] && HW="on"
	return 0
}

hw_off() {
	hw_detect
	[ -n "$FC_BIN" ] && { "$FC_BIN" disable >/dev/null 2>&1; "$FC_BIN" flush >/dev/null 2>&1; }
	[ -n "$RN_BIN" ] && "$RN_BIN" disable >/dev/null 2>&1
	[ -n "$FC_BIN$RN_BIN" ] && HW="off"
	return 0
}

hw_on() {
	hw_detect
	[ -n "$FC_BIN$RN_BIN" ] && HW="on"
	qos_on && return 0
	[ -n "$FC_BIN" ] && [ "$(nvram get fc_disable 2>/dev/null)" != "1" ] && "$FC_BIN" enable >/dev/null 2>&1
	[ -n "$RN_BIN" ] && [ "$(nvram get runner_disable 2>/dev/null)" != "1" ] && "$RN_BIN" enable >/dev/null 2>&1
	return 0
}

# ---------------------------------------------------------------------
#  Code (tc / HTB). $1 interfaccia, $2 limite in kbps, $3 = 1 per la LAN.
#  Lascia in SD_RATES le velocita' delle classi [garantita,massimo] in kbps
#  per la pagina.
# ---------------------------------------------------------------------
tcq() { tc "$@" 2>/dev/null; }    # puo' fallire (del)
tca() { must TC tc "$@"; }        # deve riuscire

leaf() {   # fq_codel se c'e', altrimenti sfq
	tcq qdisc add dev "$1" parent "$2" handle "$3" fq_codel || tca qdisc add dev "$1" parent "$2" handle "$3" sfq perturb 10
}

shape_dev() {
	_d="$1"; _l="$2"
	_g=$((_l * 15 / 100)); [ "$_g" -lt 300 ] && _g=300; [ "$_g" -gt "$_l" ] && _g="$_l"
	_h=$((_l * 25 / 100)); [ "$_h" -lt 8 ] && _h=8
	_n=$((_l * 50 / 100)); [ "$_n" -lt 8 ] && _n=8
	_wc=$((_l * CFG_LOMAX / 100)); [ "$_wc" -lt 8 ] && _wc=8
	_w=$((_l * 10 / 100)); [ "$_w" -lt 8 ] && _w=8; [ "$_w" -gt "$_wc" ] && _w="$_wc"
	tcq qdisc del dev "$_d" root
	tca qdisc add dev "$_d" root handle 1: htb default 30 || return 1
	tca class add dev "$_d" parent 1: classid 1:1 htb rate "${_l}kbit" ceil "${_l}kbit" || return 1
	tca class add dev "$_d" parent 1:1 classid 1:10 htb rate "${_g}kbit" ceil "${_l}kbit" prio 0 quantum 1514 || return 1
	tca class add dev "$_d" parent 1:1 classid 1:20 htb rate "${_h}kbit" ceil "${_l}kbit" prio 1 quantum 1514 || return 1
	tca class add dev "$_d" parent 1:1 classid 1:30 htb rate "${_n}kbit" ceil "${_l}kbit" prio 2 quantum 1514 || return 1
	tca class add dev "$_d" parent 1:1 classid 1:40 htb rate "${_w}kbit" ceil "${_wc}kbit" prio 3 quantum 1514 || return 1
	leaf "$_d" 1:10 110:; leaf "$_d" 1:20 120:; leaf "$_d" 1:30 130:; leaf "$_d" 1:40 140:
	if [ "$3" = "1" ]; then
		# traffico del router verso la LAN (pagina web, USB): non e' Internet, non si limita
		tca class add dev "$_d" parent 1: classid 1:2 htb rate 4000mbit ceil 4000mbit
		tca qdisc add dev "$_d" parent 1:2 handle 102: pfifo limit 1000
		tca filter add dev "$_d" parent 1: protocol ip prio 1 u32 match ip src "$LAN_IP/32" flowid 1:2
	fi
	tca filter add dev "$_d" parent 1: protocol all prio 2 handle "$M_GAME/$MASK" fw flowid 1:10
	tca filter add dev "$_d" parent 1: protocol all prio 3 handle "$M_HI/$MASK" fw flowid 1:20
	tca filter add dev "$_d" parent 1: protocol all prio 4 handle "$M_LO/$MASK" fw flowid 1:40
	SD_RATES="[$_g,$_l],[$_h,$_l],[$_n,$_l],[$_w,$_wc]"
	return 0
}

tc_present() { tc qdisc show dev "$1" 2>/dev/null | grep -q '^qdisc htb 1:'; }

# Firma di cio' che e' applicato: "wan lan limite_down limite_up" ("" = niente).
# shape_off la usa per togliere le code dalle interfacce giuste anche se nel
# frattempo sono cambiate; il controllo la confronta con quella attuale.
shape_sig() { echo "$WAN_IF $LAN_IF $LIM_D $LIM_U"; }

shape_on() {
	if [ "$LIM_D" -le 0 ] || [ "$LIM_U" -le 0 ]; then
		log "Velocita' della linea sconosciuta: impostala nella pagina Game Mode"
		return 1
	fi
	if qos_on; then
		log "La QoS del router e' attiva: spegnila per usare il Game Mode"
		return 1
	fi
	TC_ERR=0; TC_CMD=""
	hw_off
	if shape_dev "$WAN_IF" "$LIM_U" 0 && RATES_UP="$SD_RATES" && shape_dev "$LAN_IF" "$LIM_D" 1; then
		RATES_DOWN="$SD_RATES"
	else
		log "Errore nel creare le code su $WAN_IF / $LAN_IF"
		shape_off; return 1
	fi
	SHAPED="$(shape_sig)"
	[ "$TC_ERR" -gt 0 ] && log "Code: $TC_ERR comandi falliti, le classi potrebbero non funzionare"
	return 0
}

shape_off() {
	_devs="$WAN_IF $LAN_IF"
	# shellcheck disable=SC2086
	[ -n "$SHAPED" ] && { set -- $SHAPED; _devs="$1 $2"; }
	for _d in $_devs; do
		tc_present "$_d" && tcq qdisc del dev "$_d" root
	done
	SHAPED=""; RATES_UP=""; RATES_DOWN=""
	hw_on
}

activate() {   # $1 motivo
	[ "$ACTIVE" = "1" ] && return 0
	shape_on || return 1
	ACTIVE=1; ACT_SINCE="$NOW"; ACT_WHY="$1"
	log "Attivo ($1): limite ${LIM_D}/${LIM_U} kbps su $LAN_IF/$WAN_IF"
}

deactivate() {
	[ "$ACTIVE" = "1" ] || return 0
	shape_off
	ACTIVE=0; ACT_WHY=""
	log "Disattivato"
}

# Rifa' le code (interfacce o limiti cambiati, code sparite) tenendo l'ora di
# attivazione. Se non riesce resta spento e il ciclo riprova tra un minuto.
reshape() {
	_why="$ACT_WHY"; _since="$ACT_SINCE"
	deactivate
	if activate "$_why"; then
		ACT_SINCE="$_since"
	else
		LAST_TRY="$NOW"
		log "Code non ripristinate: Game Mode in pausa"
	fi
}

# ---------------------------------------------------------------------
#  Rilevamento delle partite (conntrack, ogni 4 s)
#  Un flusso UDP di un dispositivo LAN verso Internet e' una partita se:
#  - corrisponde alle porte dei giochi scelti, oppure
#  - e' il server marcato dal Geo-Filter, oppure
#  - (rilevamento automatico) porta remota >= 1024 non esclusa, traffico
#    in tutte e due le direzioni e velocita' tra MIN_RATE e MAX_RATE.
#  Scrive FLOWS, aggiunge i server alla lista gm_flow e prepara FLOWS_JS.
# ---------------------------------------------------------------------
scan_flows() {
	[ -r "$CT_FILE" ] || return 0
	read -r _upc _ < "$UPTIME"
	[ -e "$TMP_DIR/ct_prev" ] || : > "$TMP_DIR/ct_prev"
	_gf=""
	[ -s "$GF_HOSTS" ] && _gf="$(awk -v now="$NOW" '$11 == "match" && now - $10 <= 15 { printf "%s%s:%s", (n++ ? " " : ""), $1, $12 }' "$GF_HOSTS")"
	awk -v lanip="$LAN_IP" -v mask="$LAN_MASK" -v devs="$CFG_DEVS" -v rules="$RULES" -v auto="$CFG_AUTODET" \
	    -v excl="$AUTO_EXCLUDE" -v gf="$_gf" -v up="$_upc" -v pt="${CT_PREV_UP:-0}" -v newf="$TMP_DIR/ct_prev.new" \
	    -v minr="$MIN_RATE" -v maxr="$MAX_RATE" -v mind="$MIN_DIR" -v uto="$UDP_TO" -v stallf="$TMP_DIR/stall" '
	function ip2n(ip,  o) { split(ip, o, "."); return ((o[1] * 256 + o[2]) * 256 + o[3]) * 256 + o[4] }
	function islan(ip,  n) { if (ip !~ /^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$/) return 0; n = ip2n(ip); return n >= lbase && n < lbase + lsize }
	function priv(ip,  o) {
		split(ip, o, ".")
		if (o[1]==10 || o[1]==127 || o[1]==0 || o[1]>=224) return 1
		if (o[1]==192 && o[2]==168) return 1
		if (o[1]==172 && o[2]>=16 && o[2]<=31) return 1
		if (o[1]==169 && o[2]==254) return 1
		if (o[1]==100 && o[2]>=64 && o[2]<=127) return 1
		return 0
	}
	function inr(p, lo, hi, n,  k) { for (k = 1; k <= n; k++) if (p >= lo[k] && p <= hi[k]) return 1; return 0 }
	function addr(spec, lo, hi, n,  a) { n++; split(spec, a, "-"); lo[n] = a[1] + 0; hi[n] = (a[2] == "" ? a[1] : a[2]) + 0; return n }
	BEGIN {
		split(mask, m, "."); lsize = (256 - m[1]) * (256 - m[2]) * (256 - m[3]) * (256 - m[4])
		if (lsize < 1) lsize = 256
		lbase = ip2n(lanip); lbase -= lbase % lsize
		nd = split(devs, dl, " "); for (i = 1; i <= nd; i++) isdev[dl[i]] = 1
		nr = split(rules, rl, " ")
		for (i = 1; i <= nr; i++) {
			if (substr(rl[i], 1, 2) == "r:") nrr = addr(substr(rl[i], 3), rlo, rhi, nrr)
			else if (substr(rl[i], 1, 2) == "l:") nlr = addr(substr(rl[i], 3), llo, lhi, nlr)
		}
		ne = split(excl, el, " "); for (i = 1; i <= ne; i++) nex = addr(el[i], elo, ehi, nex)
		ng = split(gf, gl, " "); for (i = 1; i <= ng; i++) isgf[gl[i]] = 1
		printf "" > newf
		stall = 0
	}
	FILENAME == ARGV[1] { pu[$1] = $2; pd[$1] = $3; havep = 1; next }
	$1 == "ipv4" && $3 == "udp" {
		s1 = d1 = sp1 = dp1 = s2 = ""; b1 = b2 = 0; nb = 0
		for (i = 4; i <= NF; i++) {
			p = index($i, "="); if (!p) continue
			k = substr($i, 1, p - 1); val = substr($i, p + 1)
			if (k == "src")        { if (s1 == "") s1 = val; else if (s2 == "") s2 = val }
			else if (k == "dst")   { if (d1 == "") d1 = val }
			else if (k == "sport") { if (sp1 == "") sp1 = val }
			else if (k == "dport") { if (dp1 == "") dp1 = val }
			else if (k == "bytes") { nb++; if (nb == 1) b1 = val + 0; else if (nb == 2) b2 = val + 0 }
		}
		if (nb == 0) next
		if (islan(s1) && s1 != lanip)      { d = s1; peer = d1; rp = dp1; lp = sp1; ub = b1; db = b2 }
		else if (islan(s2) && s2 != lanip) { d = s2; peer = s1; rp = sp1; lp = dp1; ub = b2; db = b1 }
		else next
		if (priv(peer)) next
		if (nd && !(d in isdev)) next
		key = d "|" peer "|" rp "|" lp
		print key, ub, db > newf
		if (!havep || !(key in pu)) next
		du = ub - pu[key]; dd = db - pd[key]; if (du < 0) du = 0; if (dd < 0) dd = 0
		# byte fermi ma timeout appena rinnovato: flusso vivo ma accelerato
		# in hardware, che non aggiorna i contatori di conntrack
		fresh = (du + dd == 0 && $5 + 0 >= uto - 10 && $0 ~ /ASSURED/)
		why = ""
		if ((peer ":" rp) in isgf) why = "geofilter"
		else if (inr(rp + 0, rlo, rhi, nrr) || inr(lp + 0, llo, lhi, nlr)) why = "porta"
		else if (auto == "1" && rp + 0 >= 1024 && !inr(rp + 0, elo, ehi, nex)) why = "auto"
		if (why == "") next
		if (fresh) stall++
		F[key] = why; FU[key] = du; FD[key] = dd; FR[key] = fresh
	}
	END {
		dt = (up - pt); if (!havep || pt <= 0 || dt <= 0) exit
		print stall > stallf
		for (key in F) {
			u = FU[key] / dt; w = FD[key] / dt; r = u + w
			# Geo-Filter, e porte dei giochi per i dispositivi scelti: basta che il
			# flusso sia vivo. Il resto deve sembrare una partita: traffico nei due
			# sensi e velocita minima (STUN 3478 e intervalli larghi li usano anche
			# le videochiamate), e per il rilevamento automatico anche massima.
			trusted = (F[key] == "geofilter" || (F[key] == "porta" && nd))
			if (trusted) { if (r < 300 && !FR[key]) continue }
			else if (r < minr || u < mind || w < mind || (F[key] == "auto" && r > maxr)) continue
			split(key, a, "|")
			printf "%s %s %s %s %d %d %s\n", a[1], a[2], a[3], a[4], u, w, F[key]
		}
	}' "$TMP_DIR/ct_prev" "$CT_FILE" > "$FLOWS" 2>/dev/null
	mv -f "$TMP_DIR/ct_prev.new" "$TMP_DIR/ct_prev" 2>/dev/null
	CT_PREV_UP="$_upc"
	read -r CT_STALL 2>/dev/null < "$TMP_DIR/stall"; is_int "$CT_STALL" || CT_STALL=0
	# Un solo awk prepara: i comandi per ipset (un solo "ipset restore" invece
	# di un comando per server), il JSON per la pagina e i server nuovi da
	# scrivere nel log (seen: quelli gia' scritti). first: quando e' comparsa
	# ogni partita ("chiave inizio ultima"), per ordinarle nella pagina; una
	# partita sparita da meno di 120 s mantiene la sua ora di inizio.
	[ -e "$TMP_DIR/first" ] || : > "$TMP_DIR/first"
	awk -v t="$FLOW_TIMEOUT" -v rst="$TMP_DIR/ipset.rst" -v jsf="$TMP_DIR/flows.js" -v newf="$TMP_DIR/new" \
	    -v now="$NOW" -v firstf="$TMP_DIR/first.new" '
	BEGIN { printf "" > rst; printf "" > newf }
	FILENAME == ARGV[1] { s[$0] = 1; next }
	FILENAME == ARGV[2] { if (now - $3 <= 120) { fs[$1] = $2; ls[$1] = $3 } next }
	{
		k = $1 "|" $2 "|" $3 "|" $4
		if (!(k in fs)) fs[k] = now
		ls[k] = now
		print "add gm_flow " $2 ",udp:" $3 " timeout " t > rst
		printf "%s[\"%s\",\"%s\",%d,%d,%d,%d,\"%s\",%d]", (n++ ? "," : ""), $1, $2, $3, $4, $5, $6, $7, fs[k] > jsf
		if (($7 == "auto" || $7 == "geofilter") && !(($2 " " $3) in s)) { s[$2 " " $3] = 1; print $1, $2, $3, $7 > newf }
	}
	END {
		print "" > jsf
		printf "" > firstf
		for (k in fs) print k, fs[k], ls[k] > firstf
	}' "$TMP_DIR/seen" "$TMP_DIR/first" "$FLOWS"
	mv -f "$TMP_DIR/first.new" "$TMP_DIR/first" 2>/dev/null
	read -r FLOWS_JS < "$TMP_DIR/flows.js"
	if [ -s "$TMP_DIR/ipset.rst" ]; then
		ipset -exist restore < "$TMP_DIR/ipset.rst" 2>/dev/null
		LAST_GAME="$NOW"
	fi
	if [ -s "$TMP_DIR/new" ]; then
		while read -r _d _p _rp _why; do
			echo "$_p $_rp" >> "$TMP_DIR/seen"
			log "Partita: $_d -> $_p:$_rp ($_why)"
		done < "$TMP_DIR/new"
	fi
}

# ---------------------------------------------------------------------
#  File letto dalla pagina web
# ---------------------------------------------------------------------
# Statistiche delle classi di download e upload, con un solo awk:
# "down":[[classe,byte inviati,pacchetti scartati,in coda],...],"up":[...]
class_stats() {
	{ tc -s class show dev "$LAN_IF" 2>/dev/null; echo "--"; tc -s class show dev "$WAN_IF" 2>/dev/null; } | awk '
	function flush(  i, k, n) {
		printf "\"%s\":[", dir; n = 0
		for (i = 1; i <= 4; i++) { k = "1:" i "0"; if (k in b) printf "%s[%d,%s,%s,%s]", (n++ ? "," : ""), i, b[k], (d[k] == "" ? 0 : d[k]), (bl[k] == "" ? 0 : bl[k]) }
		printf "]"; delete b; delete d; delete bl
	}
	BEGIN { dir = "down" }
	$1 == "--" { flush(); printf ","; dir = "up"; id = ""; next }
	$1 == "class" && $2 == "htb" { id = ($3 ~ /^1:[1-4]0$/) ? $3 : ""; next }
	id == "" { next }
	$1 == "Sent" { b[id] = $2; dr = $7; gsub(/[^0-9]/, "", dr); d[id] = dr }
	/backlog/ { for (i = 1; i < NF; i++) if ($i == "backlog") { q = $(i + 2); gsub(/[^0-9]/, "", q); bl[id] = q } }
	END { flush() }'
}

device_names_js() {
	awk '$3 ~ /^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$/ { n = $4; gsub(/[^A-Za-z0-9._-]/, "", n); printf "%s[\"%s\",\"%s\"]", (c++ ? "," : ""), $3, n }' "$LEASES" 2>/dev/null
}

write_status() {
	_out="$WEB_DIR/status.js"
	_w=""; for _x in $WARN; do _w="$_w${_w:+,}\"$_x\""; done
	{
		printf 'var gm_status={"ver":"%s","time":%s,"mode":"%s","active":%s,"since":%s,"why":"%s","lastgame":%s,"hold":%s,' \
			"$VERSION" "$NOW" "$CFG_MODE" "$ACTIVE" "$ACT_SINCE" "$ACT_WHY" "$LAST_GAME" "$GM_HOLD"
		printf '"hw":"%s","speed":{"down":%s,"up":%s,"src":"%s","est":{"down":%s,"up":%s}},"lim":{"down":%s,"up":%s},"pct":%s,"lomax":%s,"warn":[%s],' \
			"$HW" "$DOWN_K" "$UP_K" "$SPEED_SRC" "$EST_D" "$EST_U" "$LIM_D" "$LIM_U" "$CFG_PCT" "$CFG_LOMAX" "$_w"
		printf '"flows":[%s],"cls":{' "$FLOWS_JS"
		if [ "$ACTIVE" = "1" ]; then class_stats; else printf '"down":[],"up":[]'; fi
		printf '},"rates":{"down":[%s],"up":[%s]},"err":{"fw":"%s","tc":"%s"},"profiles":{%s},"devices":[%s]};\n' \
			"$RATES_DOWN" "$RATES_UP" "$FW_CMD" "$TC_CMD" "$JS_PROFILES" "$JS_DEVICES"
	} > "$_out.tmp"
	mv -f "$_out.tmp" "$_out"
}

# ---------------------------------------------------------------------
#  Daemon
# ---------------------------------------------------------------------
# L'ora si calcola dall'uptime (nessun processo a ogni giro): CLK_OFF e'
# l'ora del boot, ricalcolata ogni 30 s per seguire le correzioni dell'NTP.
clock_sync() {
	read -r _u _ < "$UPTIME"
	_off=$(( $(date +%s) - ${_u%.*} ))
	# l'orologio e' saltato (NTP): gli orari gia' salvati si spostano con lui,
	# altrimenti NOW - LAST_GAME diventa negativo e il Game Mode resta acceso
	if [ -n "$CLK_OFF" ] && [ "$_off" -ne "$CLK_OFF" ]; then
		_j=$((_off - CLK_OFF))
		[ "${LAST_GAME:-0}" -gt 0 ] && LAST_GAME=$((LAST_GAME + _j))
		[ "${LAST_TRY:-0}" -gt 0 ] && LAST_TRY=$((LAST_TRY + _j))
		[ "${ACT_SINCE:-0}" -gt 0 ] && ACT_SINCE=$((ACT_SINCE + _j))
	fi
	CLK_OFF="$_off"
}
tick_now() { read -r _u _ < "$UPTIME"; NOW=$((CLK_OFF + ${_u%.*})); }

# Nuove impostazioni: si riparte da spenti, il ciclo riattiva subito se serve
reconfigure() {
	deactivate
	load_config
	check_warnings
	LAST_TRY=0; WRITE_NOW=1
	if [ "$CFG_MODE" = "off" ]; then fw_remove; else fw_apply; fi
}

cycle() {
	tick_now
	if [ "$CFG_MODE" != "off" ]; then
		[ $((TICK % 2)) -eq 0 ] && scan_flows
		_want=""
		[ "$CFG_MODE" = "always" ] && _want="always"
		[ "$CFG_MODE" = "auto" ] && [ $((NOW - LAST_GAME)) -le "$GM_HOLD" ] && _want="game"
		if [ -z "$_want" ]; then
			deactivate
		elif [ "$ACTIVE" != "1" ] && [ $((NOW - LAST_TRY)) -ge 60 ]; then
			# se l'attivazione fallisce (QoS accesa, velocita' mancante) riprova tra un minuto
			LAST_TRY="$NOW"; activate "$_want"
		fi
		# controllo: un riavvio del firewall o della WAN cancella regole e code
		if [ $((TICK % 15)) -eq 0 ]; then
			clock_sync
			fw_present || { fw_apply; log "Regole del firewall ripristinate"; }
			load_env
			if [ "$ACTIVE" = "1" ] && { [ "$SHAPED" != "$(shape_sig)" ] || ! tc_present "$WAN_IF" || ! tc_present "$LAN_IF"; }; then
				reshape
			fi
			check_warnings
			JS_DEVICES="$(device_names_js)"
		fi
	elif [ $((TICK % 15)) -eq 0 ]; then
		clock_sync
	fi
	# la pagina legge ogni 2-4 s: a riposo basta scrivere quando cambia qualcosa
	if [ "$ACTIVE" = "1" ] || [ -n "$WRITE_NOW" ] ||
	   { [ "$CFG_MODE" != "off" ] && [ $((TICK % 2)) -eq 0 ]; } || [ $((TICK % 5)) -eq 0 ]; then
		write_status; WRITE_NOW=""
	fi
	[ $((TICK % 900)) -eq 0 ] && : > "$TMP_DIR/seen"
}

run_daemon() {
	mkdir -p "$TMP_DIR" "$WEB_DIR"
	: > "$FLOWS"; : > "$TMP_DIR/seen"; : > "$TMP_DIR/ct_prev"; : > "$TMP_DIR/first"
	echo $$ > "$PID_FILE"
	trap 'deactivate; fw_remove; [ "$(cat "$PID_FILE" 2>/dev/null)" = "$$" ] && rm -f "$PID_FILE"; exit 0' TERM INT
	[ -w /proc/sys/net/netfilter/nf_conntrack_acct ] && echo 1 > /proc/sys/net/netfilter/nf_conntrack_acct
	clock_sync; tick_now
	ACTIVE=0; ACT_SINCE=0; ACT_WHY=""; LAST_GAME=0; LAST_TRY=0; TICK=0; CT_PREV_UP=0
	FW_ERR=0; FW_CMD=""; TC_ERR=0; TC_CMD=""; CT_STALL=0; SHAPED=""; RATES_UP=""; RATES_DOWN=""; FLOWS_JS=""
	hw_detect
	JS_PROFILES="$(profiles_js)"
	JS_DEVICES="$(device_names_js)"
	reconfigure
	log "Daemon avviato (v$VERSION): modo $CFG_MODE, linea ${DOWN_K}/${UP_K} kbps ($SPEED_SRC), WAN $WAN_IF"
	while true; do
		if [ -f "$RELOAD_FLAG" ]; then
			rm -f "$RELOAD_FLAG"
			reconfigure
			log "Impostazioni ricaricate: modo $CFG_MODE"
		fi
		cycle
		TICK=$((TICK + 1))
		sleep 2
	done
}

daemon_running() {
	[ -f "$PID_FILE" ] && kill -0 "$(cat "$PID_FILE")" 2>/dev/null
}

start_daemon() {
	mkdir -p "$TMP_DIR"
	# (date -r: il find del router non ha -mmin ne' -maxdepth)
	_m="$(date -r "$TMP_DIR/start.lock" +%s 2>/dev/null)" &&
		[ $(($(date +%s) - _m)) -gt 60 ] && rmdir "$TMP_DIR/start.lock" 2>/dev/null
	mkdir "$TMP_DIR/start.lock" 2>/dev/null || return 0
	if ! daemon_running; then
		nohup sh "$SCRIPT_PATH" daemon >/dev/null 2>&1 &
		echo $! > "$PID_FILE"
	fi
	rmdir "$TMP_DIR/start.lock"
}

# Il daemon all'uscita toglie code e regole e riaccende l'accelerazione hardware
stop_daemon() {
	daemon_running || return 0
	_pid="$(cat "$PID_FILE")"
	kill "$_pid" 2>/dev/null
	_w=0
	while kill -0 "$_pid" 2>/dev/null && [ "$_w" -lt 10 ]; do sleep 1; _w=$((_w + 1)); done
	if kill -0 "$_pid" 2>/dev/null; then
		kill -9 "$_pid" 2>/dev/null
		load_config; shape_off; fw_remove
	fi
	rm -f "$PID_FILE"
}

# ---------------------------------------------------------------------
#  Interfaccia web (Merlin Addon API)
# ---------------------------------------------------------------------
MENU_TAG='tabName: "Game Mode"'

# modifica /tmp/menuTree.js riscrivendo lo stesso file: sed -i lo rinomina e,
# se il file e' occupato da un bind mount, fallisce con "Device or resource busy"
menutree_sed() {
	sed "$1" /tmp/menuTree.js > /tmp/menuTree.js.gm && cat /tmp/menuTree.js.gm > /tmp/menuTree.js
	rm -f /tmp/menuTree.js.gm
}

remount_menutree() {
	umount /www/require/modules/menuTree.js 2>/dev/null
	mount -o bind /tmp/menuTree.js /www/require/modules/menuTree.js
}

# Le pagine utente (/www/user/userN.asp) e /tmp/menuTree.js sono condivisi
# fra gli addon e all avvio partono insieme: un lock evita che due addon
# prendano lo stesso slot o si cancellino a vicenda la voce di menu.
# Due lock: la cartella /tmp/addons_webui.lock (fra i nostri addon) e il
# flock su /tmp/addonwebui.lock, lo standard della Addons API di Merlin
# usato da Arteria e dagli altri addon di terzi. Il file si apre in append
# (mai troncato) sul descrittore 9. BusyBox flock non ha -w: si riprova
# con -n per al massimo 30 s, poi si va avanti comunque come prima.
ui_lock() {
	_uil=0; UI_LOCKED=0
	while ! mkdir /tmp/addons_webui.lock 2>/dev/null; do
		_uil=$((_uil + 1))
		[ $_uil -ge 30 ] && break
		sleep 1
	done
	# dopo 30 s si va avanti senza: il lock resta di chi lo ha preso
	[ $_uil -lt 30 ] && UI_LOCKED=1
	_uil=0
	# un exec fallito chiuderebbe la shell: niente lock se non e un file
	if [ ! -d /tmp/addonwebui.lock ] && [ ! -L /tmp/addonwebui.lock ]; then
		exec 9>>/tmp/addonwebui.lock
		while ! flock -n -x 9 2>/dev/null; do
			_uil=$((_uil + 1))
			[ $_uil -ge 30 ] && break
			sleep 1
		done
	fi
}
ui_unlock() {
	flock -u 9 2>/dev/null
	exec 9>&-
	[ "$UI_LOCKED" = 1 ] && rmdir /tmp/addons_webui.lock 2>/dev/null
	UI_LOCKED=0
}
mount_ui() {
	ui_lock
	# lo slot gia' usato, se contiene ancora questa pagina: am_get_webui_page la riconosce solo
	# se il contenuto e' identico, e dopo un aggiornamento la vecchia copia restava in un altro slot
	_old="$(cat "$TMP_DIR/page" 2>/dev/null)"
	if [ -n "$_old" ] && grep -qF "<title>Game Mode</title>" "/www/user/$_old" 2>/dev/null; then
		am_webui_page="$_old"
	else
		am_get_webui_page "$PAGE_SRC"
	fi
	if [ "$am_webui_page" = "none" ]; then
		log "Nessuno slot libero per la pagina web (max 20 addon)"
		ui_unlock
		return 1
	fi
	cp -f "$PAGE_SRC" "/www/user/$am_webui_page"
	mkdir -p "$TMP_DIR" "$WEB_DIR"
	echo "$am_webui_page" > "$TMP_DIR/page"
	if [ ! -f /tmp/menuTree.js ]; then
		cp /www/require/modules/menuTree.js /tmp/
		remount_menutree
	fi
	if ! grep -qF "url: \"$am_webui_page\", $MENU_TAG" /tmp/menuTree.js; then
		menutree_sed "/$MENU_TAG/d"
		_anchor=""
		# accanto al Geo-Filter se c'e', altrimenti nel menu Game / System Info
		_gf="$(sed -n 's/.*url: "\([^"]*\)", tabName: "Geo-Filter".*/\1/p' /tmp/menuTree.js | head -n 1)"
		for a in $_gf Advanced_GameBoost_Content.asp Tools_Sysinfo.asp Tools_OtherSettings.asp; do
			if grep -q "url: \"$a\", tabName:" /tmp/menuTree.js; then _anchor="$a"; break; fi
		done
		if [ -n "$_anchor" ]; then
			menutree_sed "/url: \"$_anchor\", tabName:/a {url: \"$am_webui_page\", $MENU_TAG},"
			remount_menutree
		else
			log "Voce di menu non aggiunta: apri direttamente http://router/$am_webui_page"
		fi
	fi
	ui_unlock
	log "Pagina web montata come $am_webui_page"
}

unmount_ui() {
	ui_lock
	_page="$(cat "$TMP_DIR/page" 2>/dev/null)"
	if [ -z "$_page" ]; then
		am_get_webui_page "$PAGE_SRC"
		_page="$am_webui_page"
	fi
	if [ -n "$_page" ] && [ "$_page" != "none" ]; then
		if [ -f /tmp/menuTree.js ]; then
			menutree_sed "/$MENU_TAG/d"
			remount_menutree
		fi
		rm -f "/www/user/$_page"
	fi
	ui_unlock
}

# ---------------------------------------------------------------------
#  Installazione
# ---------------------------------------------------------------------
add_hook() {
	_f="/jffs/scripts/$1"
	[ -f "$_f" ] || printf '#!/bin/sh\n\n' > "$_f"
	grep -q "# GameMode" "$_f" || echo "$2 # GameMode" >> "$_f"
	chmod 755 "$_f"
}

remove_hook() {
	[ -f "/jffs/scripts/$1" ] && sed -i '/# GameMode/d' "/jffs/scripts/$1"
}

do_install() {
	if [ ! -f /usr/sbin/helper.sh ]; then
		echo "Errore: serve Asuswrt-Merlin con supporto Addon API."
		exit 1
	fi
	if [ ! -f "$PAGE_SRC" ]; then
		echo "Errore: manca $PAGE_SRC. Copia tutta la cartella gamemode in /jffs/addons/."
		exit 1
	fi
	if [ "$(nvram get jffs2_scripts)" != "1" ]; then
		echo "Attivo 'Enable JFFS custom scripts and configs'..."
		nvram set jffs2_scripts=1
		nvram commit
	fi
	chmod 755 "$SCRIPT_PATH"
	# dispositivi da gioco: quelli del Geo-Filter o del Monitor Linea, se configurati
	if [ -z "$(am_settings_get gamemode_devs)" ]; then
		_d="$(am_settings_get geofilter_devices)"
		[ -n "$_d" ] || _d="$(am_settings_get netmon_dev)"
		[ -n "$(ip_list "$_d")" ] && am_settings_set gamemode_devs "$(ip_list "$_d" | tr ' ' ',')"
	fi
	add_hook services-start "sh $SCRIPT_PATH startup &"
	add_hook service-event "case \"\$2\" in gamemode*) sh $SCRIPT_PATH service_event \"\$1\" \"\$2\" & ;; esac"
	do_startup
	echo ""
	echo "Game Mode $VERSION installato."
	echo "Apri l'interfaccia web del router: la pagina 'Game Mode' e' in $(cat "$TMP_DIR/page" 2>/dev/null)"
	echo "(nel menu Game o System Info). Ricarica la pagina con Ctrl+F5."
	[ "$(nvram get qos_enable)" = "1" ] && echo "ATTENZIONE: la QoS del router e' attiva. Spegnila (QoS > Off), altrimenti il Game Mode non parte."
}

do_uninstall() {
	stop_daemon
	load_config; shape_off; fw_remove
	unmount_ui
	remove_hook services-start
	remove_hook service-event
	rm -rf "$TMP_DIR" "$WEB_DIR"
	sed -i '/^gamemode_/d' /jffs/addons/custom_settings.txt 2>/dev/null
	echo "Game Mode rimosso. Per cancellare i file: rm -rf $ADDON_DIR"
}

do_startup() {
	mkdir -p "$TMP_DIR"
	mount_ui
	start_daemon
}

do_status() {
	load_config
	check_warnings
	echo "Game Mode $VERSION"
	if daemon_running; then echo "  Daemon:      attivo (PID $(cat "$PID_FILE"))"; else echo "  Daemon:      fermo"; fi
	echo "  Modo:        $CFG_MODE"
	if tc_present "$WAN_IF"; then echo "  Code:        attive su $LAN_IF (download) e $WAN_IF (upload)"; else echo "  Code:        non attive"; fi
	echo "  Linea:       ${DOWN_K}/${UP_K} kbps ($SPEED_SRC), limite $CFG_PCT% = ${LIM_D}/${LIM_U} kbps"
	echo "  Da gioco:    ${CFG_DEVS:-tutti}   Alta: ${CFG_HI:--}   Bassa: ${CFG_LO:--} (max $CFG_LOMAX%)"
	echo "  Porte:       ${RULES:--}"
	echo "  Avvisi:      ${WARN:-nessuno}"
	[ -s "$FLOWS" ] && { echo "  Partite ora (dev server porta locale su giu motivo):"; sed 's/^/    /' "$FLOWS"; }
	tc_present "$WAN_IF" && { echo "  Upload:"; tc -s class show dev "$WAN_IF" | grep -A1 'htb 1:[1-4]0 ' | sed 's/^/    /'; }
}

# Cambia il modo da riga di comando (on = sempre attivo, off = spento)
set_mode() {
	am_settings_set gamemode_mode "$1"
	touch "$RELOAD_FLAG"; start_daemon
	echo "Game Mode: modo $1"
}

# ---------------------------------------------------------------------
#  check: dice se questo router ha cio' che serve all'addon, anche prima
#  di installarlo (sh <addon>.sh check). Non cambia le impostazioni.
#  Questo blocco (ck_*) e' identico in geofilter.sh, netmon.sh e
#  gamemode.sh: se lo cambi, cambialo in tutti e tre.
# ---------------------------------------------------------------------
CK_ISSUES="https://github.com/Uncle-Disturbo/router-geofilter/issues"

# Testo in italiano ($1) o in inglese ($2), come le pagine
ck_t() { if [ "$CK_EN" = 1 ]; then echo "$2"; else echo "$1"; fi; }

# Una riga del risultato: $1 OK|WARN|FAIL|INFO, $2 voce, $3 italiano, $4 inglese
ck() {
	case "$1" in
		OK)   _s="ok" ;;
		WARN) _s="!!"; CK_WARN=$((CK_WARN + 1)) ;;
		FAIL) _s="NO"; CK_FAIL=$((CK_FAIL + 1)) ;;
		*)    _s="--" ;;
	esac
	printf '  %s  %-13s %s\n' "$_s" "$2" "$(ck_t "$3" "${4:-$3}")"
}

# Programma che deve esserci ($3 = FAIL) o che serve a una sola funzione ($3 = WARN)
ck_bin() {   # $1 nome, $2 voce, $3 FAIL|WARN, $4 italiano, $5 inglese (cosa manca senza)
	if _p="$(find_bin "$1")"; then ck OK "$2" "$_p"; else ck "$3" "$2" "$1 non trovato: $4" "$1 not found: $5"; fi
}

# Estensione di iptables (match -m o target -j): $1 m|j, $2 nome
ck_ipt() {
	if iptables -"$1" "$2" --help >/dev/null 2>&1; then ck OK "iptables" "-$1 $2"
	else ck FAIL "iptables" "-$1 $2 non disponibile" "-$1 $2 not available"; fi
}

ck_common() {
	CK_WARN=0; CK_FAIL=0
	CK_EN=1; case "$(nvram get preferred_lang 2>/dev/null)" in IT|it) CK_EN=0 ;; esac
	_m="$(nvram get odmpid 2>/dev/null)"; [ -n "$_m" ] || _m="$(nvram get productid 2>/dev/null)"
	CK_MODEL="$_m"
	_b="$(nvram get buildno 2>/dev/null)"; _x="$(nvram get extendno 2>/dev/null)"
	# 3006: firmver 3.0.0.6 e buildno 102.x = 3006.102.x; prima: buildno 388.x, 386.x
	[ "$(nvram get firmver 2>/dev/null)" = "3.0.0.6" ] && _b="3006.$_b"
	ck INFO "Model" "${_m:-?}"
	ck INFO "Firmware" "${_b:-?}${_x:+_$_x}"
	ck INFO "Kernel" "$(uname -r 2>/dev/null) $(uname -m 2>/dev/null)"

	if [ -f /usr/sbin/helper.sh ] && type am_get_webui_page >/dev/null 2>&1; then
		ck OK "Merlin API" "addon API presente (helper.sh)" "addon API present (helper.sh)"
	else
		ck FAIL "Merlin API" "manca: serve Asuswrt-Merlin 384.15 o successivo (il firmware ASUS originale non va)" \
			"missing: needs Asuswrt-Merlin 384.15 or later (stock ASUS firmware will not work)"
	fi
	case "$_b" in
		3006.*) ck OK "Version" "famiglia 3006, quella provata" "3006 family, the tested one" ;;
		388.*|386.*) ck WARN "Version" "$_b: dovrebbe funzionare, ma non e' stato provato" "$_b: should work, but it has not been tested" ;;
		*) ck WARN "Version" "${_b:-?}: non provato" "${_b:-?}: not tested" ;;
	esac

	if [ -d /jffs ] && [ -w /jffs ]; then
		if [ "$(nvram get jffs2_scripts 2>/dev/null)" = "1" ]; then ck OK "JFFS" "/jffs scrivibile, script personalizzati attivi" "/jffs writable, custom scripts enabled"
		else ck WARN "JFFS" "script personalizzati spenti: install li accende" "custom scripts disabled: install turns them on"; fi
	else
		ck FAIL "JFFS" "/jffs mancante o non scrivibile" "/jffs missing or not writable"
	fi
	if [ -r /proc/net/nf_conntrack ]; then ck OK "conntrack" "/proc/net/nf_conntrack"
	else ck FAIL "conntrack" "/proc/net/nf_conntrack non leggibile" "/proc/net/nf_conntrack not readable"; fi
	ck_bin awk "awk" FAIL "gli script non funzionano" "the scripts will not run"

	_p="$(nvram get wan0_proto 2>/dev/null)"
	case "$_p" in pppoe|pptp|l2tp) _w="$(nvram get wan0_pppoe_ifname 2>/dev/null)" ;; *) _w="$(nvram get wan0_ifname 2>/dev/null)" ;; esac
	if [ -n "$_w" ] && [ -d "/sys/class/net/$_w" ]; then ck OK "WAN" "$_w (${_p:-?})"
	else ck WARN "WAN" "interfaccia di wan0 non trovata (${_w:-vuota}, ${_p:-?})" "wan0 interface not found (${_w:-empty}, ${_p:-?})"; fi
	set -- $(nvram get wans_dualwan 2>/dev/null)
	if [ -n "$2" ] && [ "$2" != "none" ]; then
		ck WARN "Dual WAN" "attiva ($1 + $2): gli addon usano solo la prima WAN (wan0)" "enabled ($1 + $2): the add-ons use the first WAN only (wan0)"
	fi
}

# Avviso IPv6 attivo: $1 italiano, $2 inglese (cosa non funziona su IPv6)
ck_v6() {
	case "$(nvram get ipv6_service 2>/dev/null)" in ''|disabled) ;; *) ck WARN "IPv6" "$1" "$2" ;; esac
}

ck_end() {
	echo
	if [ "$CK_FAIL" -gt 0 ]; then
		ck_t "Risultato: NON compatibile (problemi bloccanti: $CK_FAIL, avvisi: $CK_WARN)" "Result: NOT compatible (blocking problems: $CK_FAIL, warnings: $CK_WARN)"
	elif [ "$CK_WARN" -gt 0 ]; then
		ck_t "Risultato: compatibile, avvisi: $CK_WARN (righe con !!)" "Result: compatible, warnings: $CK_WARN (lines marked !!)"
	else
		ck_t "Risultato: compatibile" "Result: compatible"
	fi
	# il router provato, senza problemi: niente invito ad aprire una issue
	case "$CK_FAIL$CK_WARN:$CK_MODEL" in
		00:GT-AX11000_[Pp][Rr][Oo]) ;;
		*) ck_t "Router diverso dal GT-AX11000 Pro o qualcosa non va? Incolla questo risultato in una issue: $CK_ISSUES" \
			"Router other than the GT-AX11000 Pro, or something wrong? Paste this output in an issue: $CK_ISSUES" ;;
	esac
	[ "$CK_FAIL" -eq 0 ]
}

# Prova una qdisc per un istante su lo (che di solito non ne ha): argomenti = la qdisc
ck_qdisc() {
	tc qdisc add dev lo root handle 1: "$@" 2>/dev/null || return 1
	tc qdisc del dev lo root 2>/dev/null
	return 0
}

do_check() {
	echo "Game Mode $VERSION check"
	ck_common
	load_env
	ck_bin iptables "iptables" FAIL "niente marchi sul traffico" "no traffic marks"
	ck_ipt m set
	ck_ipt m connmark
	ck_ipt j CONNMARK
	ck_ipt j MARK
	ck_bin ipset "ipset" FAIL "niente liste dei server di gioco" "no game server lists"
	ck_bin tc "tc" FAIL "niente code" "no queues"
	# la prova su lo si fa solo se lo non ha gia' una sua coda
	if ! have tc; then :
	elif tc qdisc show dev lo 2>/dev/null | grep -qv 'noqueue'; then
		ck INFO "HTB" "lo ha gia' una coda: prova saltata" "lo already has a queue: test skipped"
	else
		if ck_qdisc htb; then ck OK "HTB" "ok"
		else ck FAIL "HTB" "il kernel non ha HTB: niente code" "the kernel has no HTB: no queues"; fi
		# stesso ordine di leaf(): fq_codel, altrimenti sfq
		if ck_qdisc fq_codel; then ck OK "fq_codel" "ok"
		elif ck_qdisc sfq; then ck WARN "fq_codel" "assente: si usa sfq, meno efficace" "missing: sfq is used instead, less effective"
		else ck FAIL "fq_codel" "ne' fq_codel ne' sfq" "neither fq_codel nor sfq"; fi
	fi
	if [ -d "/sys/class/net/$LAN_IF" ]; then ck OK "LAN" "$LAN_IF"
	else ck FAIL "LAN" "interfaccia $LAN_IF non trovata" "interface $LAN_IF not found"; fi

	hw_detect
	_ctf="$(nvram get ctf_disable 2>/dev/null)"
	if [ -n "$FC_BIN$RN_BIN" ]; then
		ck OK "HW accel" "Broadcom HND (${FC_BIN:+fc }${RN_BIN:+runner}): Game Mode la spegne e la riaccende" \
			"Broadcom HND (${FC_BIN:+fc }${RN_BIN:+runner}): Game Mode turns it off and on"
	elif have archer; then
		ck WARN "HW accel" "Archer: Game Mode non sa spegnerla, il traffico accelerato salta le code" \
			"Archer: Game Mode cannot turn it off, accelerated traffic skips the queues"
	elif [ -n "$_ctf" ] && [ "$_ctf" != "1" ]; then
		ck WARN "HW accel" "CTF (router non HND): Game Mode non sa spegnerla; spegni NAT Acceleration (LAN > Switch Control)" \
			"CTF (non-HND router): Game Mode cannot turn it off; disable NAT Acceleration (LAN > Switch Control)"
	else
		ck OK "HW accel" "nessuna accelerazione attiva trovata" "no active acceleration found"
	fi
	if qos_on; then
		ck WARN "QoS" "la QoS del router e' accesa: Game Mode non parte finche' non la spegni" \
			"the router QoS is on: Game Mode will not start until you turn it off"
	else
		ck OK "QoS" "spenta" "off"
	fi
	ck_v6 "attivo: il traffico IPv6 resta nella classe Normale" "enabled: IPv6 traffic stays in the Normal class"
	ck_end
}

# per i test: caricare le funzioni senza eseguire nulla
[ -n "$GM_SOURCE" ] && return 0

case "$1" in
	install)    do_install ;;
	uninstall)  do_uninstall ;;
	startup)    do_startup ;;
	remount)    unmount_ui; rm -f "$TMP_DIR/page"; mount_ui; echo "Pagina aggiornata: ricarica il browser con Ctrl+F5" ;;
	start)      start_daemon ;;
	stop)       stop_daemon ;;
	restart)    stop_daemon; start_daemon ;;
	daemon)     run_daemon ;;
	status)     do_status ;;
	check)      do_check ;;
	on)         set_mode always ;;
	auto)       set_mode auto ;;
	off)        set_mode off ;;
	service_event)
		case "$3" in
			gamemode) touch "$RELOAD_FLAG"; start_daemon ;;
		esac
		;;
	*)
		echo "Uso: $0 {install|uninstall|start|stop|restart|status|check|remount|on|auto|off}"
		exit 1
		;;
esac
