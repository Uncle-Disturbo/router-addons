#!/bin/sh
# =====================================================================
#  Monitor Linea per Asuswrt-Merlin 3006.102.x
#  Ping e jitter in tempo reale (gateway del provider, Internet, server
#  della partita), banda WAN, eventi di lag/bufferbloat con la causa e
#  il dispositivo che li provoca, storico partite e storico orario.
#
#  Uso:  netmon.sh install | uninstall | start | stop | restart
#                  status | check | remount | clear
# =====================================================================

VERSION="1.4.3"
# NM_*: percorsi alternativi, usati solo dai test in locale
ADDON_DIR="${NM_ADDON:-/jffs/addons/netmon}"
SCRIPT_PATH="$ADDON_DIR/netmon.sh"
PAGE_SRC="$ADDON_DIR/netmon.asp"
DATA_DIR="$ADDON_DIR/data"             # su JFFS: sopravvive al riavvio
WEB_DIR="${NM_WEB:-/www/user/netmon}"  # servito come /user/netmon/
TMP_DIR="${NM_TMP:-/tmp/netmon}"
CT_FILE="${NM_CT:-/proc/net/nf_conntrack}"
LEASES="${NM_LEASES:-/var/lib/misc/dnsmasq.leases}"
UPTIME="${NM_UPTIME:-/proc/uptime}"
SYS_NET="${NM_SYS:-/sys/class/net}"

# Formato dei file: campi separati da spazio. Ping in ms; "-" = perso
# (o nessun dato), "x" = non misurato, "?" = citta' sconosciuta.
SAMPLES="$TMP_DIR/samples"   # t gw inet match rx_kbps tx_kbps
MINUTES="$TMP_DIR/minutes"   # t gwmin gwavg inmin inavg inmax injit inloss mtavg mtjit mtloss rxavg txavg rxmax txmax
TALKERS="$TMP_DIR/talkers"   # ip down_Bps up_Bps (i primi 8)
EVENTS="$DATA_DIR/events"    # start end peak base gwpeak gwbase rxmax txmax cause game talker_ip talker_name
MATCHES="$DATA_DIR/matches"  # start end ip city mtavg mtmin mtmax mtjit mtloss inavg events hop
HOURLY="$DATA_DIR/hourly"    # hour_start inavg inmax injit inloss mtavg mtjit events rxavg txavg
PID_FILE="$TMP_DIR/daemon.pid"
RELOAD_FLAG="$TMP_DIR/reload"
GF_HOSTS="/tmp/geofilter/hosts"        # server della partita rilevato dal Geo-Filter (se installato)
GF_GEO="/tmp/geofilter/geo_cache"

# righe conservate negli storici
KEEP_SAMPLES=7200; KEEP_MINUTES=1440; KEEP_EVENTS=300; KEEP_MATCHES=300; KEEP_HOURLY=2200
# soglie (SAT_PCT viene passata anche alla pagina per colorare la banda)
MATCH_MIN_RATE=2000     # B/s: sotto questa velocita' un flusso UDP non e' una partita
MATCH_HOLD=20           # s senza traffico prima di considerare finita la partita
MATCH_MIN_SECS=60       # partite piu' brevi non finiscono nello storico
SAT_PCT=60              # % della linea oltre cui un lag e' "linea satura" (bufferbloat)
BAD_N=3                 # ping alti consecutivi che aprono un evento di lag
GOOD_N=5                # ping normali consecutivi che lo chiudono
HOP_FAILS=20            # misure di fila senza risposta dal salto prima di cercarne un altro
                        # (i router di dorsale limitano le risposte: ~1 su 2 va a vuoto)
LT_IDLE=30              # s tra i ping all'ultimo server quando non c'e' una partita

[ -f /usr/sbin/helper.sh ] && . /usr/sbin/helper.sh

# --- frammenti awk condivisi ---------------------------------------------
# Statistiche di ping della serie k: media, min, max, jitter (variazione media
# tra ping consecutivi) e % persi. Stessa definizione di stats() nella pagina.
AWK_STATS='
function acc(k, v) {
	if (v == "x" || v == "") return
	sn[k]++
	if (v == "-") { sl[k]++; return }
	v += 0; sc[k]++; ss[k] += v
	if (!(k in smn) || v < smn[k]) smn[k] = v
	if (!(k in smx) || v > smx[k]) smx[k] = v
	if (k in spv) { sj[k] += (v > spv[k]) ? v - spv[k] : spv[k] - v; sjn[k]++ }
	spv[k] = v
}
function f1(x) { return sprintf("%.1f", x) }
function avg(k) { return sc[k] ? f1(ss[k] / sc[k]) : "-" }
function vmin(k) { return sc[k] ? f1(smn[k]) : "-" }
function vmax(k) { return sc[k] ? f1(smx[k]) : "-" }
function jit(k) { return sjn[k] ? f1(sj[k] / sjn[k]) : "-" }
function loss(k) { return sn[k] ? f1(sl[k] * 100 / sn[k]) : "-" }
'
# Valori per JSON: i segnaposto diventano null; rtt(): "-" (perso) diventa -1.
# place(): "Kuala_Lumpur,MY" -> "Kuala Lumpur, MY" (testo pronto per la pagina).
AWK_JSON='
function num(x) { return (x == "-" || x == "x" || x == "?" || x == "") ? "null" : x + 0 }
function rtt(x) { return (x == "-") ? -1 : num(x) }
function str(x) { return (x == "-" || x == "?" || x == "") ? "null" : "\"" x "\"" }
function hop(x) { sub(/@.*/, "", x); return x }
function place(x) { if (x == "?" || x == "-" || x == "") return "null"; gsub(/_/, " ", x); sub(/,/, ", ", x); return "\"" x "\"" }
'
# Tabella DHCP: v4() scarta le righe "duid" e i lease IPv6; lname() tiene solo
# caratteri sicuri nel nome ("" se assente). Finisce con a capo: segue il programma.
AWK_LEASE='
function v4(ip) { return ip ~ /^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$/ }
function lname(n) { gsub(/[^A-Za-z0-9._-]/, "", n); return n }
'

log() {
	logger -t "NetMon" "$*" 2>/dev/null
	[ -t 1 ] && echo "NetMon: $*"
	return 0    # senza terminale il test qui sopra vale 1: chi finisce con log restituirebbe errore
}

setting() {
	_v="$(am_settings_get "netmon_$1" 2>/dev/null)"
	[ -z "$_v" ] && _v="$2"
	printf '%s' "$_v"
}

# IPv4 valido: una sola riga, solo cifre e punti, 4 numeri da 0 a 255
is_ip() {
	case "$1" in ''|*[!0-9.]*) return 1 ;; esac
	echo "$1" | grep -qE '^([0-9]{1,3}\.){3}[0-9]{1,3}$' || return 1
	_ifs="$IFS"; IFS=.
	# shellcheck disable=SC2086
	set -- $1
	IFS="$_ifs"
	[ "$1" -le 255 ] && [ "$2" -le 255 ] && [ "$3" -le 255 ] && [ "$4" -le 255 ]
}

# Programma nel PATH o nelle cartelle di sistema (command -v sul router non e' affidabile)
find_bin() {
	_o="$IFS"; IFS=:
	for _b in $PATH:/bin:/sbin:/usr/bin:/usr/sbin; do
		[ -n "$_b" ] && [ -x "$_b/$1" ] && [ ! -d "$_b/$1" ] && { IFS="$_o"; echo "$_b/$1"; return 0; }
	done
	IFS="$_o"
	return 1
}

is_int() {
	echo "$1" | grep -qE '^[0-9]+$'
}

# IP WAN privato = router dietro un modem. Il CGNAT (100.64/10) non conta:
# con un IP CGNAT il gateway WAN e' gia' il provider.
is_private() {
	case "$1" in
		10.*|192.168.*|172.1[6-9].*|172.2[0-9].*|172.3[01].*) return 0 ;;
	esac
	return 1
}

# Tiene le ultime N righe. Riscrive il file solo quando supera N del 10%:
# meno scritture sulla flash JFFS.
trim_file() {
	[ "$(wc -l < "$1")" -gt $(($2 + $2 / 10)) ] || return 0
	tail -n "$2" "$1" > "$1.new" && mv -f "$1.new" "$1"
}

load_config() {
	CFG_ENABLED="$(setting enabled 1)"
	CFG_DEV="$(setting dev '')"
	is_ip "$CFG_DEV" || CFG_DEV=""
	CFG_TARGET="$(setting target 1.1.1.1)"
	is_ip "$CFG_TARGET" || CFG_TARGET="1.1.1.1"
	CFG_GW="$(setting gw auto)"
	is_ip "$CFG_GW" || CFG_GW="auto"
	CFG_THR="$(setting thr 30)"
	is_int "$CFG_THR" || CFG_THR=30
	[ "$CFG_THR" -lt 5 ] && CFG_THR=5
	CFG_DOWN="$(setting down 0)"
	is_int "$CFG_DOWN" || CFG_DOWN=0
	CFG_UP="$(setting up 0)"
	is_int "$CFG_UP" || CFG_UP=0
	# ogni quanti secondi fare i ping (gateway, Internet, server): vale per tutti
	CFG_IVL="$(setting ivl 1)"
	case "$CFG_IVL" in 1|5|30|60|120) ;; *) CFG_IVL=1 ;; esac
	# tentativi senza risposta dopo cui il server "non risponde al ping"
	# (circa 10 s con un ping al secondo, 3 tentativi con intervalli piu' lunghi)
	NOPING_N=3; [ "$CFG_IVL" = "1" ] && NOPING_N=10
	WAN_IF="$(nvram get wan0_ifname 2>/dev/null)"
	[ -n "$WAN_IF" ] || WAN_IF="eth0"
	WAN_STATS="$SYS_NET/$WAN_IF/statistics"
	LAN_IP="$(nvram get lan_ipaddr 2>/dev/null)"
	[ -n "$LAN_IP" ] || LAN_IP="192.168.50.1"
	LAN_MASK="$(nvram get lan_netmask 2>/dev/null)"
	[ -n "$LAN_MASK" ] || LAN_MASK="255.255.255.0"
}

# Gateway del provider: il primo salto fuori casa. Se il router e' dietro un
# modem (IP WAN privato) il gateway WAN e' il modem, quindi si prende il salto
# successivo del traceroute: e' li' che si vede il bufferbloat della linea.
find_gw() {
	if [ "$CFG_GW" != "auto" ]; then echo "$CFG_GW"; return; fi
	_wanip="$(nvram get wan0_ipaddr 2>/dev/null)"
	_gw="$(nvram get wan0_gateway 2>/dev/null)"
	_hop=""
	if is_private "$_wanip"; then
		_hop="$(traceroute -n -m 4 -w 1 -q 1 "$CFG_TARGET" 2>/dev/null |
			awk -v m="$_gw" '$1 ~ /^[0-9]+$/ && $2 ~ /^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$/ && $2 != m { print $2; exit }')"
	fi
	_hop="${_hop:-$_gw}"
	is_ip "$_hop" && echo "$_hop"
}

# Ogni ora il gateway viene ricalcolato in background (il traceroute puo'
# durare qualche secondo): il risultato si legge al minuto successivo.
refresh_gw_bg() {
	[ "$CFG_GW" = "auto" ] || return 0
	( find_gw > "$TMP_DIR/gw.tmp"; mv -f "$TMP_DIR/gw.tmp" "$TMP_DIR/gw.new" ) &
}

# ---------------------------------------------------------------------
#  Misure (nel giro di ogni secondo: niente processi in piu' del necessario)
# ---------------------------------------------------------------------
# $1 = IP da pingare (uscita in p.$2), oppure "IP@TTL": salto del percorso verso
# $3, misurato con un traceroute di un solo salto (risponde anche chi ignora il
# ping), con 3 sonde: si tiene la piu' bassa. Il salto non si aspetta: i router
# di dorsale lasciano spesso senza risposta tutte le sonde per un po', e ognuna
# fermerebbe il giro per 1 s. La risposta va in h.$2 ("time=N ms") e si legge
# all'intervallo dopo.
ping_bg() {
	[ -n "$1" ] || return 0
	case "$1" in
		*@*)
			(
				_r="$(traceroute -n -f "${1#*@}" -m "${1#*@}" -q 3 -w 1 "$3" 2>/dev/null |
					awk '$1 ~ /^[0-9]+$/ { for (i = 2; i < NF; i++) if ($(i + 1) == "ms" && $i ~ /^[0-9.]+$/ && (m == "" || $i < m + 0)) m = $i }
						END { if (m != "") print "time=" m " ms" }')"
				[ -n "$_r" ] && echo "$_r" > "$TMP_DIR/h.$2.new" && mv -f "$TMP_DIR/h.$2.new" "$TMP_DIR/h.$2"
			) & ;;
		*)
			ping -c 1 -W 1 "$1" > "$TMP_DIR/p.$2" 2>/dev/null &
			PING_PIDS="$PING_PIDS $!" ;;
	esac
}

# RTT con un decimale dall'uscita di ping ($1 = nome, $2 = IP pingato):
# "x" se non c'era nulla da pingare, "-" se non ha risposto. Per un salto
# (IP@TTL) l'ultima risposta arrivata, "x" se nessuna: un salto che tace non
# e' un pacchetto perso (limita le risposte), si conta solo in HOP_FAILS.
ping_result() {
	RTT="x"
	[ -n "$2" ] || return 0
	_pf="$TMP_DIR/p.$1"
	case "$2" in
		*@*) [ -f "$TMP_DIR/h.$1" ] || return 0
			_pf="$TMP_DIR/h.$1.r"; mv -f "$TMP_DIR/h.$1" "$_pf" ;;
	esac
	RTT="-"
	while read -r _l; do
		case "$_l" in
			*time=*)
				_v="${_l#*time=}"; _v="${_v%% *}"
				case "$_v" in
					*.*) _f="${_v#*.}"; RTT="${_v%%.*}.${_f%"${_f#?}"}" ;;
					*)   RTT="$_v" ;;
				esac
				return 0 ;;
		esac
	done < "$_pf"
}

# byte WAN e uptime in centesimi di secondo, senza processi esterni
read_wan_bytes() {
	read -r RX 2>/dev/null < "$WAN_STATS/rx_bytes" || RX=0
	read -r TX 2>/dev/null < "$WAN_STATS/tx_bytes" || TX=0
	read -r _u _ < "$UPTIME"
	UPCS="${_u%.*}${_u#*.}"
}

# kbps dall'ultimo giro. I contatori superano 2^31: con l'aritmetica a 32 bit
# della shell si usa awk.
wan_rates() {
	RXK=0; TXK=0
	if [ "$MATH64" = "1" ]; then
		_dt=$((UPCS - PREV_UPCS))
		if [ "$_dt" -gt 0 ] && [ "$RX" -ge "$PREV_RX" ] && [ "$TX" -ge "$PREV_TX" ]; then
			RXK=$(( (RX - PREV_RX) * 800 / _dt / 1000 ))
			TXK=$(( (TX - PREV_TX) * 800 / _dt / 1000 ))
		fi
	else
		# shellcheck disable=SC2046
		set -- $(awk -v r="$RX" -v pr="$PREV_RX" -v t="$TX" -v pt="$PREV_TX" -v u="$UPCS" -v pu="$PREV_UPCS" 'BEGIN {
			dt = u - pu; if (dt <= 0 || r < pr || t < pt) { print 0, 0; exit }
			printf "%d %d\n", (r - pr) * 800 / dt / 1000, (t - pt) * 800 / dt / 1000 }')
		RXK="${1:-0}"; TXK="${2:-0}"
	fi
	PREV_RX="$RX"; PREV_TX="$TX"; PREV_UPCS="$UPCS"
}

# Legge le connessioni (conntrack): traffico per dispositivo LAN dall'ultimo
# giro (i contatori byte sono per connessione) e, per il dispositivo da gioco,
# il flusso UDP con piu' traffico verso una porta remota >= 1024 (la partita:
# DNS, NTP, QUIC/443 e gli altri servizi standard sono sotto 1024).
# Scrive TALKERS e imposta TOP_TALKER e CT_MATCH.
scan_conntrack() {
	[ -r "$CT_FILE" ] || return 0
	read -r _upc _ < "$UPTIME"
	touch "$TMP_DIR/ct_prev"
	awk -v lanip="$LAN_IP" -v mask="$LAN_MASK" -v dev="$CFG_DEV" -v up="$_upc" -v pt="${CT_PREV_UP:-0}" \
	    -v newf="$TMP_DIR/ct_prev.new" -v talkf="$TALKERS" -v matchf="$TMP_DIR/ct_match" -v minrate="$MATCH_MIN_RATE" '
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
	BEGIN {
		split(mask, m, "."); lsize = (256 - m[1]) * (256 - m[2]) * (256 - m[3]) * (256 - m[4])
		if (lsize < 1) lsize = 256
		lbase = ip2n(lanip); lbase -= lbase % lsize
		printf "" > newf; printf "" > talkf; printf "" > matchf
	}
	FILENAME == ARGV[1] { pu[$1] = $2; pd[$1] = $3; havep = 1; next }
	$1 == "ipv4" {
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
		# dispositivo LAN: chi ha aperto la connessione o, per quelle in ingresso, chi risponde
		if (islan(s1) && s1 != lanip)      { d = s1; peer = d1; rport = dp1; ub = b1; db = b2 }
		else if (islan(s2) && s2 != lanip) { d = s2; peer = s1; rport = sp1; ub = b2; db = b1 }
		else next
		if (islan(peer)) next                 # traffico interno alla casa
		key = $3 "|" s1 "|" sp1 "|" d1 "|" dp1
		print key, ub, db > newf
		if (!havep) next
		if (key in pu) { du = ub - pu[key]; dd = db - pd[key]; if (du < 0) du = 0; if (dd < 0) dd = 0 }
		else { du = ub; dd = db }            # connessione nata dopo il giro precedente
		U[d] += du; D[d] += dd
		if (d == dev && $3 == "udp" && rport + 0 >= 1024 && !priv(peer)) P[peer] += du + dd
	}
	END {
		dt = up - pt
		if (!havep || pt <= 0 || dt <= 0) exit
		# i primi 8 dispositivi per traffico (sono pochi: selezione semplice)
		for (n = 1; n <= 8; n++) {
			b = ""; bv = 0
			for (d in U) if (!(d in done) && U[d] + D[d] > bv) { bv = U[d] + D[d]; b = d }
			if (b == "") break
			done[b] = 1
			printf "%s %d %d\n", b, D[b] / dt, U[b] / dt > talkf
		}
		b = ""; bv = 0
		for (p in P) if (P[p] / dt > bv) { bv = P[p] / dt; b = p }
		if (b != "" && bv >= minrate) print b > matchf
	}' "$TMP_DIR/ct_prev" "$CT_FILE" 2>/dev/null
	mv -f "$TMP_DIR/ct_prev.new" "$TMP_DIR/ct_prev" 2>/dev/null
	CT_PREV_UP="$_upc"
	read -r TOP_TALKER _ < "$TALKERS" || TOP_TALKER=""
	read -r CT_MATCH < "$TMP_DIR/ct_match" || CT_MATCH=""
}

device_name() {
	awk -v ip="$1" "$AWK_LEASE"'$3 == ip { print lname($4); exit }' "$LEASES" 2>/dev/null
}

# "Citta,CC" -> luogo in JSON (null se vuoto)
to_place() { echo "$1" | awk "$AWK_JSON"'{ print place($0) }'; }

# citta' del server: dalla cache del Geo-Filter oppure una richiesta a ip-api.com
# (in background, il risultato arriva a uno dei giri successivi)
match_city() {
	MATCH_CITY=""
	[ -s "$GF_GEO" ] && MATCH_CITY="$(awk -v ip="$1" '$1 == ip && $5 != "?" { print $5 "," $4; exit }' "$GF_GEO")"
	if [ -z "$MATCH_CITY" ] && [ -s "$TMP_DIR/city.$1" ]; then read -r MATCH_CITY < "$TMP_DIR/city.$1"; fi
	if [ -z "$MATCH_CITY" ] && [ ! -f "$TMP_DIR/city.$1" ]; then
		touch "$TMP_DIR/city.$1"
		(
			curl -s -m 5 "http://ip-api.com/line/$1?fields=status,countryCode,city" 2>/dev/null |
				awk 'NR == 1 && $0 != "success" { exit } NR == 2 { cc = $0 } NR == 3 { c = $0 }
				     END { gsub(/[^A-Za-z0-9 ._-]/, "", c); gsub(/ /, "_", c); gsub(/[^A-Z]/, "", cc); if (c != "") print c "," cc }' \
				> "$TMP_DIR/city.$1.new"
			mv -f "$TMP_DIR/city.$1.new" "$TMP_DIR/city.$1"
		) &
	fi
	MATCH_PLACE="null"
	[ -n "$MATCH_CITY" ] && MATCH_PLACE="$(to_place "$MATCH_CITY")"
}

# Server della partita: quello marcato dal Geo-Filter (se attivo), altrimenti
# il flusso UDP con piu' traffico del dispositivo da gioco.
# Geo-Filter, /tmp/geofilter/hosts: $1 ip, $4 dispositivo, $10 ultima volta visto, $11 tipo
update_match() {
	_ip=""; _src=""
	if [ -s "$GF_HOSTS" ]; then
		_ip="$(awk -v now="$NOW" -v dev="$CFG_DEV" '$11 == "match" && now - $10 <= 10 && (dev == "" || $4 == dev) { print $1; exit }' "$GF_HOSTS")"
		[ -n "$_ip" ] && _src="geofilter"
	fi
	if [ -z "$_ip" ] && [ -n "$CT_MATCH" ]; then _ip="$CT_MATCH"; _src="auto"; fi
	if [ -n "$_ip" ]; then
		if [ "$_ip" != "$MATCH_IP" ]; then
			finish_match
			MATCH_IP="$_ip"; MATCH_SINCE="$NOW"; MATCH_PINGOK=0; MATCH_TRIES=0; MATCH_CITY=""; MATCH_HOP=""; MATCH_HFAIL=0
			rm -f "$TMP_DIR/h.mt"      # misura al salto della partita precedente
			log "Partita rilevata: server $_ip ($_src)"
		fi
		MATCH_SRC="$_src"; MATCH_SEEN="$NOW"
		[ -n "$MATCH_CITY" ] || match_city "$_ip"
		# server che blocca il ping: salto da cercare ("") o ricerca fallita da
		# riprovare ("-": il file sparisce dopo 10 minuti)
		if match_noping; then
			case "$MATCH_HOP" in
				''|-)
					hop_read "$_ip"
					if [ "$HOP" = "$_ip" ]; then
						hop_forget "$_ip"; MATCH_HOP=""; MATCH_TRIES=0   # ora risponde: si riprova il server
					else
						MATCH_HOP="$HOP"
						[ -n "$HOP" ] || hop_search "$_ip"
					fi ;;
			esac
		fi
	elif [ -n "$MATCH_IP" ] && [ $((NOW - MATCH_SEEN)) -gt "$MATCH_HOLD" ]; then
		finish_match
	fi
}

# Dopo un riavvio: l'ultimo server dello storico partite (MATCHES: $2 fine,
# $3 ip, $4 citta', $5 ping medio o "-" se mai misurato, $12 salto misurato).
# LAST_HOP: "" = risponde lui al ping, IP@TTL = ultimo salto che risponde,
# "?" = da cercare, "-" = nessun salto risponde
load_last_server() {
	LAST_IP=""; LAST_HOP=""; LAST_PLACE="null"; LAST_END=0
	# shellcheck disable=SC2046
	set -- $(tail -n 1 "$MATCHES" 2>/dev/null | awk '{ print $2, $3, $4, $5, ($12 == "" ? "-" : $12) }')
	is_ip "$2" || return 0
	LAST_END="$1"; LAST_IP="$2"
	LAST_PLACE="$(to_place "$3")"
	if hop_ok "$5"; then
		LAST_HOP="$5"
		[ -s "$TMP_DIR/hop.$2" ] || echo "$5" > "$TMP_DIR/hop.$2"
	elif [ "$4" = "-" ] || is_ip "$5"; then
		LAST_HOP="?"      # mai misurato, o salto del formato vecchio (solo IP): si ricerca
	fi
}

# Server che blocca il ping: si misura l'ultimo salto del percorso che risponde
# al traceroute, con un traceroute di un solo salto (molti router di dorsale
# rispondono al traceroute ma non al ping: misurare il salto piu' vicino che
# risponde al ping darebbe pochi ms anche per un server lontano). Esclusi reti
# private, gateway e primo salto pubblico (il router del provider).
# In background (~20 s): il risultato va in hop.<ip> come IP@TTL; il server
# stesso se ora risponde, "-" se nessun salto risponde (si riprova dopo 10 minuti).
hop_search() {
	_hf="$TMP_DIR/hop.$1"
	[ -f "$_hf" ] && return 0
	: > "$_hf"
	(
		_h="-"
		if ping -c 2 -W 1 "$1" 2>/dev/null | grep -q "time="; then
			_h="$1"
		else
			_c="$(traceroute -n -w 1 -q 1 -m 20 "$1" 2>/dev/null | awk -v gw="$GW_IP" -v srv="$1" '
				$1 ~ /^[0-9]+$/ && $2 ~ /^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$/ && $2 !~ /^(10|127)\./ && $2 !~ /^192\.168\./ &&
				$2 !~ /^172\.(1[6-9]|2[0-9]|3[01])\./ && $2 !~ /^100\.(6[4-9]|[7-9][0-9]|1[01][0-9]|12[0-7])\./ {
					if (++n > 1 && $2 != gw && $2 != srv) l = $2 "@" $1 }
				END { print l }')"
			hop_ok "$_c" && _h="$_c"
		fi
		echo "$_h" > "$_hf.new"; mv -f "$_hf.new" "$_hf"
	) &
}
# il salto non serve piu' (non risponde, percorso cambiato): alla prossima occasione si ricerca
hop_forget() { rm -f "$TMP_DIR/hop.$1"; }

# eta' di un file in secondi (il find del router non ha -mmin ne' -maxdepth)
file_age() {
	_m="$(date -r "$1" +%s 2>/dev/null)" || return 1
	echo $(( ${NOW:-$(date +%s)} - _m ))
}
# toglie $1 se ha piu' di $2 secondi (rmdir per le cartelle di lock)
expire() {
	[ -e "$1" ] || return 0
	_a="$(file_age "$1")" || return 0
	[ "$_a" -gt "$2" ] || return 0
	if [ -d "$1" ]; then rmdir "$1" 2>/dev/null; else rm -f "$1"; fi
}

# salto misurabile: IP@TTL (TTL da 1 a 30)
hop_ok() {
	case "$1" in *@*) ;; *) return 1 ;; esac
	case "${1#*@}" in ''|*[!0-9]*) return 1 ;; esac
	[ "${1#*@}" -ge 1 ] && [ "${1#*@}" -le 30 ] && is_ip "${1%@*}"
}

# Salto gia' trovato per $1: HOP = IP@TTL, $1 se ora risponde lui, "-" se
# nessuno, vuoto se la ricerca e' in corso. Un file del formato vecchio (solo
# l'IP del salto, misurato col ping) si toglie: si ricerca subito.
hop_read() {
	HOP=""
	[ -s "$TMP_DIR/hop.$1" ] || return 0
	read -r HOP < "$TMP_DIR/hop.$1"
	[ "$HOP" = "-" ] || [ "$HOP" = "$1" ] || hop_ok "$HOP" && return 0
	HOP=""; hop_forget "$1"
}

# Traceroute verso un server, chiesto dalla pagina (clic sul riquadro "Server
# partita") con l'evento restart_netmontrace_<ip>: l'IP arriva nel nome
# dell'evento, cosi' la richiesta non riscrive le impostazioni degli addon.
# Scrive trace.js un salto alla volta.
trace_js() {
	printf 'var nm_trace={"ip":"%s","time":%s,"done":%s,"hops":[%s]};\n' "$_ip" "$_t" "$1" "$2" > "$_out.tmp"
	mv -f "$_out.tmp" "$_out"
}
do_trace() {
	_ip="$1"
	is_ip "$_ip" || return 0
	mkdir -p "$TMP_DIR" "$WEB_DIR"
	expire "$TMP_DIR/trace.lock" 120
	# un traceroute alla volta: una richiesta nuova aspetta che finisca quello in corso
	_w=0
	until mkdir "$TMP_DIR/trace.lock" 2>/dev/null; do
		[ "$_w" -ge 30 ] && return 0
		sleep 1; _w=$((_w + 1))
	done
	_t="$(date +%s)"; _out="$WEB_DIR/trace.js"
	trace_js false ""
	# -w 1 -m 20: al massimo ~20 s anche se il server non risponde mai.
	# La scrittura finale sta nella stessa subshell del ciclo, dove c'e' _hops
	traceroute -n -w 1 -q 1 -m 20 "$_ip" 2>/dev/null | {
		_hops=""
		while read -r _n _h _r _rest; do
			case "$_n" in ''|*[!0-9]*) continue ;; esac
			case "$_r" in [0-9]*) ;; *) _r="" ;; esac
			case "$_h" in
				*.*.*.*)
					_c=""
					[ -s "$GF_GEO" ] && _c="$(awk -v ip="$_h" "$AWK_JSON"'$1 == ip && $5 != "?" { print place($5 "," $4); exit }' "$GF_GEO")"
					_hops="$_hops${_hops:+,}[$_n,\"$_h\",${_r:-null},${_c:-null}]" ;;
				*)  _hops="$_hops${_hops:+,}[$_n,null,null,null]" ;;
			esac
			trace_js false "$_hops"
			[ "$_h" = "$_ip" ] && break
		done
		trace_js true "$_hops"
	}
	rmdir "$TMP_DIR/trace.lock"
}

# Chiude la partita in corso e la salva nello storico (se e' durata abbastanza)
finish_match() {
	[ -n "$MATCH_IP" ] || return 0
	_s="$MATCH_SINCE"; _e="$MATCH_SEEN"
	# ultimo server (anche partite brevi): il riquadro lo mostra quando non c'e'
	# una partita o quando il server nuovo non si riesce ancora a misurare
	# (non un flusso finito prima di sapere se il server risponde al ping)
	_hop="-"; _lh="none"
	if [ "$MATCH_PINGOK" = "1" ]; then _lh=""
	elif is_hop "$MATCH_HOP"; then _lh="$MATCH_HOP"; _hop="$MATCH_HOP"
	elif match_noping; then _lh="${MATCH_HOP:-?}"
	fi
	if [ "$_lh" != "none" ]; then
		LAST_IP="$MATCH_IP"; LAST_HOP="$_lh"; LAST_PLACE="$MATCH_PLACE"; LAST_END="$_e"; R_LT="x"; LT_TIME=0; LT_HFAIL=0
	fi
	if [ $((_e - _s)) -ge "$MATCH_MIN_SECS" ]; then
		awk -v s="$_s" -v e="$_e" -v ip="$MATCH_IP" -v city="${MATCH_CITY:-?}" -v hop="$_hop" "$AWK_STATS"'
		FILENAME == ARGV[1] { if ($1 >= s && $1 <= e) ev++; next }
		$1 >= s && $1 <= e { acc(0, $4); acc(1, $3) }
		END { printf "%d %d %s %s %s %s %s %s %s %s %d %s\n", s, e, ip, city, avg(0), vmin(0), vmax(0), jit(0), loss(0), avg(1), ev + 0, hop }
		' "$EVENTS" "$SAMPLES" >> "$MATCHES"
		trim_file "$MATCHES" "$KEEP_MATCHES"
		build_matches_js
		log "Partita finita: server $MATCH_IP, $(((_e - _s) / 60)) min"
	fi
	MATCH_IP=""; MATCH_CITY=""; MATCH_PLACE="null"; MATCH_SRC=""; MATCH_SINCE=0; MATCH_HOP=""
}

# ---------------------------------------------------------------------
#  Eventi di lag (bufferbloat)
# ---------------------------------------------------------------------

# Ping minimo dell'ultima ora (gateway e Internet): e' la latenza "a vuoto"
update_baseline() {
	# shellcheck disable=SC2046
	set -- $(tail -n 330 "$SAMPLES" | awk -v now="$NOW" '
	function low(v, cur) { return (v != "x" && v != "-" && (cur == "" || v + 0 < cur)) ? v + 0 : cur }
	FILENAME == ARGV[1] { if (now - $1 <= 3600) { g = low($2, g); i = low($4, i) } next }
	now - $1 <= 300 { g = low($2, g); i = low($3, i) }
	END { printf "%d %d\n", (g == "" ? 0 : g + 0.5), (i == "" ? 0 : i + 0.5) }' "$MINUTES" -)
	BASE_GW="${1:-0}"; BASE_IN="${2:-0}"
}

# Un evento inizia dopo BAD_N ping Internet consecutivi sopra base+soglia e
# finisce dopo GOOD_N ping normali. La causa si decide alla fine.
bloat_check() {
	case "$R_IN" in x|-|'') return 0 ;; esac
	[ "$BASE_IN" -gt 0 ] || return 0
	_v="${R_IN%.*}"
	if [ "$_v" -gt $((BASE_IN + CFG_THR)) ]; then
		BAD=$((BAD + 1)); GOOD=0
		[ "$BAD" = "1" ] && BAD_T0="$NOW"   # l'evento parte dal primo ping alto
		if [ "$BLOAT" = "0" ] && [ "$BAD" -ge "$BAD_N" ]; then
			BLOAT=1; EV_START="$BAD_T0"; EV_PEAK=0; EV_GWPEAK=0; EV_RX=0; EV_TX=0
			EV_TALK=""; EV_GAME=0; EV_BASE="$BASE_IN"; EV_GWBASE="$BASE_GW"
		fi
	else
		GOOD=$((GOOD + 1)); BAD=0
		[ "$BLOAT" = "1" ] && [ "$GOOD" -ge "$GOOD_N" ] && end_event
	fi
	[ "$BLOAT" = "1" ] || return 0
	if [ "$_v" -gt "$EV_PEAK" ]; then
		EV_PEAK="$_v"
		EV_TALK="$TOP_TALKER"         # il dispositivo piu' attivo nel momento peggiore
	fi
	case "$R_GW" in x|-|'') ;; *) [ "${R_GW%.*}" -gt "$EV_GWPEAK" ] && EV_GWPEAK="${R_GW%.*}" ;; esac
	[ "$RXK" -gt "$EV_RX" ] && EV_RX="$RXK"
	[ "$TXK" -gt "$EV_TX" ] && EV_TX="$TXK"
	[ -n "$MATCH_IP" ] && EV_GAME=1
}

# Causa: linea piena (bufferbloat), altrimenti gateway del provider gia' in
# ritardo (rete del provider), altrimenti il problema e' piu' lontano.
end_event() {
	BLOAT=0
	_dp=$((EV_RX * 100 / CAP_D)); _up=$((EV_TX * 100 / CAP_U))
	if [ "$_dp" -ge "$SAT_PCT" ] || [ "$_up" -ge "$SAT_PCT" ]; then
		if [ "$_up" -gt "$_dp" ]; then _cause="bloat_up"; else _cause="bloat_down"; fi
	elif [ "$EV_GWBASE" -gt 0 ] && [ "$EV_GWPEAK" -gt $((EV_GWBASE + CFG_THR / 2)) ]; then
		_cause="isp"
	else
		_cause="net"
	fi
	_tn=""
	[ -n "$EV_TALK" ] && _tn="$(device_name "$EV_TALK")"
	echo "$EV_START $NOW $EV_PEAK $EV_BASE $EV_GWPEAK $EV_GWBASE $EV_RX $EV_TX $_cause $EV_GAME ${EV_TALK:--} ${_tn:--}" >> "$EVENTS"
	trim_file "$EVENTS" "$KEEP_EVENTS"
	build_events_js
	log "Lag: ping ${EV_BASE}->${EV_PEAK} ms per $((NOW - EV_START)) s, causa $_cause"
}

# ---------------------------------------------------------------------
#  Aggregati per minuto e per ora
# ---------------------------------------------------------------------
aggregate_minute() {
	tail -n 90 "$SAMPLES" | awk -v s="$1" -v e="$(($1 + 60))" "$AWK_STATS"'
	$1 >= s && $1 < e {
		acc(0, $2); acc(1, $3); acc(2, $4)
		ns++; rx += $5; tx += $6
		if ($5 + 0 > rxm) rxm = $5 + 0
		if ($6 + 0 > txm) txm = $6 + 0
	}
	END {
		if (!ns) exit
		printf "%d %s %s %s %s %s %s %s %s %s %s %d %d %d %d\n", s, vmin(0), avg(0), vmin(1), avg(1), vmax(1), jit(1), loss(1),
			avg(2), jit(2), loss(2), rx / ns, tx / ns, rxm, txm
	}' >> "$MINUTES"
	trim_file "$MINUTES" "$KEEP_MINUTES"
	update_capacity
}

aggregate_hour() {
	[ "$1" -gt 1600000000 ] || return 0      # orologio non ancora sincronizzato
	awk -v s="$1" -v e="$(($1 + 3600))" '
	function f(a, c) { return c ? sprintf("%.1f", a / c) : "-" }
	FILENAME == ARGV[1] { if ($1 >= s && $1 < e) ev++; next }
	$1 >= s && $1 < e {
		n++
		if ($5 != "-") { ia += $5; ic++ }
		if ($6 != "-" && (im == "" || $6 + 0 > im)) im = $6 + 0
		if ($7 != "-") { ja += $7; jc++ }
		if ($8 != "-") { la += $8; lc++ }
		if ($9 != "-") { ma += $9; mc++ }
		if ($10 != "-") { mj += $10; mjc++ }
		rx += $12; tx += $13
	}
	END {
		if (!n) exit
		printf "%d %s %s %s %s %s %s %d %d %d\n", s, f(ia, ic), (im == "" ? "-" : im), f(ja, jc), f(la, lc),
			f(ma, mc), f(mj, mjc), ev + 0, rx / n, tx / n
	}' "$EVENTS" "$MINUTES" >> "$HOURLY"
	trim_file "$HOURLY" "$KEEP_HOURLY"
	write_hourly
}

# Capacita' della linea in kbps: quella impostata o il massimo visto in 24 ore
update_capacity() {
	CAP_AUTO=1
	[ "$CFG_DOWN" -gt 0 ] && [ "$CFG_UP" -gt 0 ] && CAP_AUTO=0
	# shellcheck disable=SC2046
	set -- $(awk -v from="$((NOW - 86400))" '$1 >= from { if ($14 + 0 > d) d = $14 + 0; if ($15 + 0 > u) u = $15 + 0 } END { printf "%d %d\n", d, u }' "$MINUTES")
	CAP_D="${1:-0}"; CAP_U="${2:-0}"
	[ "$CFG_DOWN" -gt 0 ] && CAP_D=$((CFG_DOWN * 1000))
	[ "$CFG_UP" -gt 0 ] && CAP_U=$((CFG_UP * 1000))
	[ "$CAP_D" -ge 1000 ] || CAP_D=1000
	[ "$CAP_U" -ge 1000 ] || CAP_U=1000
}

# ---------------------------------------------------------------------
#  File letti dalla pagina web. Eventi, partite e dispositivi cambiano di
#  rado: il loro JSON resta in memoria e si ricostruisce solo quando cambia.
#  Le righe sono in ordine di file (dalla piu' vecchia): la pagina le inverte.
# ---------------------------------------------------------------------
build_events_js() {
	JS_EVENTS="$(tail -n 50 "$EVENTS" | awk "$AWK_JSON"'
	{ printf "%s[%d,%d,%d,%d,%d,%d,%d,%d,\"%s\",%d,%s,%s]", (NR > 1 ? "," : ""), $1, $2, $3, $4, $5, $6, $7, $8, $9, $10, str($11), str($12) }')"
}

build_matches_js() {
	JS_MATCHES="$(tail -n 50 "$MATCHES" | awk "$AWK_JSON"'
	{ printf "%s[%d,%d,\"%s\",%s,%s,%s,%s,%s,%s,%s,%d,%s]", (NR > 1 ? "," : ""), $1, $2, $3, place($4), num($5), num($6), num($7), num($8), num($9), num($10), $11, str(hop($12)) }')"
}

build_devices_js() {
	JS_DEVICES="$(awk "$AWK_LEASE"'v4($3) { printf "%s[\"%s\",\"%s\"]", (n++ ? "," : ""), $3, lname($4) }' "$LEASES" 2>/dev/null)"
}

write_status() {
	_out="$WEB_DIR/status.js"
	_ga=0; [ "$CFG_GW" = "auto" ] && _ga=1
	{
		printf 'var nm_status={"ver":"%s","time":%s,"enabled":%s,"gw":"%s","gwauto":%s,"target":"%s","dev":"%s",' \
			"$VERSION" "$NOW" "${CFG_ENABLED:-0}" "$GW_IP" "$_ga" "$CFG_TARGET" "$CFG_DEV"
		printf '"thr":%s,"sat":%s,"base":{"gw":%s,"inet":%s},"cap":{"down":%s,"up":%s,"auto":%s},' \
			"$CFG_THR" "$SAT_PCT" "${BASE_GW:-0}" "${BASE_IN:-0}" "${CAP_D:-1000}" "${CAP_U:-1000}" "${CAP_AUTO:-1}"
		if [ -n "$MATCH_IP" ]; then
			# nessuna risposta dopo NOPING_N tentativi: il server blocca l'ICMP
			_np=0; match_noping && _np=1
			# hop: IP del salto misurato, "-" se nessun salto risponde, "" se da cercare
			printf '"match":{"ip":"%s","city":%s,"src":"%s","since":%s,"noping":%s,"hop":"%s"},' \
				"$MATCH_IP" "$MATCH_PLACE" "$MATCH_SRC" "$MATCH_SINCE" "$_np" "${MATCH_HOP%@*}"
		else
			printf '"match":null,'
		fi
		if [ -n "$LAST_IP" ]; then
			case "$R_LT" in -) _lr=-1 ;; [0-9]*) _lr="$R_LT" ;; *) _lr=null ;; esac
			printf '"last":{"ip":"%s","city":%s,"end":%s,"rtt":%s,"hop":"%s"},' \
				"$LAST_IP" "${LAST_PLACE:-null}" "${LAST_END:-0}" "$_lr" "${LAST_HOP%@*}"
		else
			printf '"last":null,'
		fi
		printf '"ivl":%s,' "$CFG_IVL"
		if [ "$BLOAT" = "1" ]; then
			printf '"bloat":{"since":%s,"peak":%s,"base":%s},' "$EV_START" "$EV_PEAK" "$EV_BASE"
		else
			printf '"bloat":null,'
		fi
		printf '"samples":['
		tail -n 300 "$SAMPLES" | awk "$AWK_JSON"'{ printf "%s[%d,%s,%s,%s,%d,%d]", (NR > 1 ? "," : ""), $1, rtt($2), rtt($3), rtt($4), $5, $6 }'
		printf '],"talkers":['
		_sep=""
		while read -r _ip _d _u; do printf '%s["%s",%s,%s]' "$_sep" "$_ip" "$_d" "$_u"; _sep=","; done < "$TALKERS"
		printf '],"events":[%s],"matches":[%s],"devices":[%s]};\n' "$JS_EVENTS" "$JS_MATCHES" "$JS_DEVICES"
	} > "$_out.tmp"
	mv -f "$_out.tmp" "$_out"
}

# ultime 24 ore minuto per minuto (ogni minuto)
write_history() {
	{
		printf 'var nm_hist={"time":%s,"minutes":[' "$NOW"
		awk "$AWK_JSON"'{ printf "%s[%d,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%d,%d,%d,%d]", (NR > 1 ? "," : ""), $1, num($2), num($3), num($4), num($5),
			num($6), num($7), num($8), num($9), num($10), num($11), $12, $13, $14, $15 }' "$MINUTES"
		printf ']};\n'
	} > "$WEB_DIR/history.js.tmp"
	mv -f "$WEB_DIR/history.js.tmp" "$WEB_DIR/history.js"
}

# ultima ora secondo per secondo, per il CSV di 1 ora (ogni minuto, in RAM:
# la pagina aggiunge i secondi piu' recenti da status.js)
write_seconds() {
	{
		printf 'var nm_sec={"time":%s,"samples":[' "$NOW"
		tail -n 3700 "$SAMPLES" | awk -v from=$((NOW - 3600)) "$AWK_JSON"'$1 > from { printf "%s[%d,%s,%s,%s,%d,%d]", (n++ ? "," : ""), $1, rtt($2), rtt($3), rtt($4), $5, $6 }'
		printf ']};\n'
	} > "$WEB_DIR/seconds.js.tmp"
	mv -f "$WEB_DIR/seconds.js.tmp" "$WEB_DIR/seconds.js"
}

# aggregati orari (cambiano una volta all'ora)
write_hourly() {
	{
		printf 'var nm_hourly=['
		awk "$AWK_JSON"'{ printf "%s[%d,%s,%s,%s,%s,%s,%s,%d,%d,%d]", (NR > 1 ? "," : ""), $1, num($2), num($3), num($4), num($5), num($6), num($7), $8, $9, $10 }' "$HOURLY"
		printf '];\n'
	} > "$WEB_DIR/hourly.js.tmp"
	mv -f "$WEB_DIR/hourly.js.tmp" "$WEB_DIR/hourly.js"
}

# ---------------------------------------------------------------------
#  Daemon
# ---------------------------------------------------------------------
# server della partita che non ha mai risposto dopo NOPING_N tentativi: blocca il ping
match_noping() {
	[ "$MATCH_PINGOK" = "0" ] && [ "$MATCH_TRIES" -ge "$NOPING_N" ]
}

# vero se $1 e' un salto da pingare (non "", "?" o "-")
is_hop() { case "$1" in ''|'?'|-) return 1 ;; esac; }

# vero se sono passati $2 secondi dall'orario $1, o se l'orologio e' tornato
# indietro (correzione NTP): in quel caso si riparte subito
due() { [ "$NOW" -lt "$1" ] || [ $((NOW - $1)) -ge "$2" ]; }

# I ping partono ogni CFG_IVL secondi; negli altri giri valgono "x" (non misurato).
# Banda, connessioni e partita restano al secondo.
do_pings() {
	R_GW="x"; R_IN="x"; R_MT="x"
	due "$LAST_PING" "$CFG_IVL" || return 0
	LAST_PING="$NOW"
	PING_PIDS=""
	ping_bg "$GW_IP" gw
	ping_bg "$CFG_TARGET" in
	# server che blocca il ping (es. Azure): inutile insistere, si misura
	# l'ultimo salto del percorso che risponde (se trovato)
	_mt="$MATCH_IP"; _hop=0
	if match_noping; then
		_mt=""
		is_hop "$MATCH_HOP" && { _mt="$MATCH_HOP"; _hop=1; }
	fi
	ping_bg "$_mt" mt "$MATCH_IP"
	# ultimo server (o il suo salto): solo se ora non c'e' niente da misurare.
	# Senza partita basta un ping ogni LT_IDLE secondi (niente ping continui per giorni)
	_lt=""
	if [ -z "$_mt" ] && [ -n "$LAST_IP" ] && [ "$LAST_IP" != "$MATCH_IP" ]; then
		if [ -n "$MATCH_IP" ] || due "$LT_TIME" "$LT_IDLE"; then
			if [ -z "$LAST_HOP" ]; then _lt="$LAST_IP"
			elif is_hop "$LAST_HOP"; then _lt="$LAST_HOP"
			fi
		fi
	fi
	ping_bg "$_lt" lt "$LAST_IP"
	# solo i ping: la ricerca della citta' del server (curl) non deve fermare il giro
	# shellcheck disable=SC2086
	[ -n "$PING_PIDS" ] && wait $PING_PIDS
	ping_result gw "$GW_IP"; R_GW="$RTT"
	ping_result in "$CFG_TARGET"; R_IN="$RTT"
	ping_result mt "$_mt"; R_MT="$RTT"
	# finche' il server non ha mai risposto, un ping senza risposta e' "non
	# misurato", non "perso": niente 100% di pacchetti persi per chi blocca l'ICMP.
	# Il salto invece ha gia' risposto: i suoi ping persi sono persi davvero
	if [ "$_hop" = "0" ]; then
		[ -n "$_mt" ] && MATCH_TRIES=$((MATCH_TRIES + 1))
		case "$R_MT" in
			[0-9]*) MATCH_PINGOK=1 ;;
			-) [ "$MATCH_PINGOK" = "0" ] && R_MT="x" ;;
		esac
	else
		# salto che non risponde piu' (percorso cambiato, limite ICMP): se ne cerca un altro
		case "$R_MT" in [0-9]*) MATCH_HFAIL=0 ;; *) MATCH_HFAIL=$((MATCH_HFAIL + 1)) ;; esac
		if [ "$MATCH_HFAIL" -ge "$HOP_FAILS" ]; then
			log "Il salto ${MATCH_HOP%@*} verso $MATCH_IP non risponde piu': ne cerco un altro"
			hop_forget "$MATCH_IP"; MATCH_HOP=""; MATCH_HFAIL=0
		fi
	fi
	if [ -n "$_lt" ]; then
		ping_result lt "$_lt"; LT_TIME="$NOW"
		if is_hop "$LAST_HOP"; then
			# il riquadro tiene l'ultima misura finche' il salto non risponde di nuovo
			case "$RTT" in [0-9]*) R_LT="$RTT"; LT_HFAIL=0 ;; *) LT_HFAIL=$((LT_HFAIL + 1)) ;; esac
			if [ "$LT_HFAIL" -ge "$HOP_FAILS" ]; then
				hop_forget "$LAST_IP"; LAST_HOP="?"; LT_HFAIL=0; R_LT="x"
			fi
		else
			R_LT="$RTT"
		fi
	fi
	return 0
}

cycle() {
	NOW=$(date +%s)
	do_pings
	read_wan_bytes
	wan_rates
	echo "$NOW $R_GW $R_IN $R_MT $RXK $TXK" >> "$SAMPLES"

	if [ $((TICK % 5)) -eq 0 ]; then
		scan_conntrack
		update_match
		case "$LAST_HOP" in
			'?'|-)
				hop_read "$LAST_IP"
				if [ "$HOP" = "$LAST_IP" ]; then LAST_HOP=""          # ora risponde lui
				elif [ -n "$HOP" ]; then LAST_HOP="$HOP"
				else LAST_HOP="?"; hop_search "$LAST_IP"
				fi ;;
		esac
	fi
	bloat_check
	if [ $((TICK % 30)) -eq 0 ]; then
		update_baseline
		build_devices_js       # nuovi dispositivi in rete: nomi entro 30 s
	fi

	_min=$((NOW / 60))
	if [ "$_min" != "$LAST_MIN" ]; then
		[ "$LAST_MIN" -gt 0 ] && aggregate_minute $((LAST_MIN * 60))
		LAST_MIN="$_min"
		if [ -s "$TMP_DIR/gw.new" ]; then read -r GW_IP < "$TMP_DIR/gw.new"; rm -f "$TMP_DIR/gw.new"; fi
		_hour=$((NOW / 3600))
		if [ "$_hour" != "$LAST_HOUR" ]; then
			[ "$LAST_HOUR" -gt 0 ] && aggregate_hour $((LAST_HOUR * 3600))
			LAST_HOUR="$_hour"
			refresh_gw_bg          # dopo una riconnessione il gateway puo' cambiare
		fi
		write_history
		write_seconds
	fi
	[ $((TICK % 2)) -eq 0 ] && write_status
	if [ $((TICK % 300)) -eq 0 ]; then
		trim_file "$SAMPLES" "$KEEP_SAMPLES"
		# citta' e salti: si ricercano dopo un giorno (il percorso puo' cambiare);
		# una ricerca senza esito (salto "-", file vuoto) dopo 10 minuti
		for _f in "$TMP_DIR"/city.* "$TMP_DIR"/hop.*; do
			[ -f "$_f" ] || continue
			_x=""; [ -s "$_f" ] && read -r _x < "$_f"
			case "$_f:$_x" in */hop.*:|*/hop.*:-|*/city.*:) expire "$_f" 600 ;; *) expire "$_f" 86400 ;; esac
		done
	fi
}

reconfigure() {
	load_config
	GW_IP="$(find_gw)"
	update_capacity
}

run_daemon() {
	mkdir -p "$TMP_DIR" "$WEB_DIR" "$DATA_DIR"
	touch "$SAMPLES" "$MINUTES" "$TALKERS" "$EVENTS" "$MATCHES" "$HOURLY"
	echo $$ > "$PID_FILE"
	# all'uscita toglie il PID file solo se e' ancora il suo: durante un riavvio
	# il nuovo daemon puo' averlo gia' riscritto
	trap 'finish_match; [ "$(cat "$PID_FILE" 2>/dev/null)" = "$$" ] && rm -f "$PID_FILE"; exit 0' TERM INT
	# serve l'ora giusta per gli storici: aspetta l'NTP (max 5 minuti)
	_w=0
	while [ "$(nvram get ntp_ready 2>/dev/null)" != "1" ] && [ "$_w" -lt 300 ]; do sleep 5; _w=$((_w + 5)); done
	# contatori di byte per connessione (servono per il traffico dei dispositivi)
	[ -w /proc/sys/net/netfilter/nf_conntrack_acct ] && echo 1 > /proc/sys/net/netfilter/nf_conntrack_acct
	MATH64=0; [ $((2147483647 + 1)) -gt 0 ] 2>/dev/null && MATH64=1
	NOW=$(date +%s)
	reconfigure
	read_wan_bytes; PREV_RX="$RX"; PREV_TX="$TX"; PREV_UPCS="$UPCS"
	TICK=0; BLOAT=0; BAD=0; GOOD=0; BASE_GW=0; BASE_IN=0; TOP_TALKER=""; CT_MATCH=""; CT_PREV_UP=0
	MATCH_IP=""; MATCH_SEEN=0; MATCH_SINCE=0; MATCH_CITY=""; MATCH_PLACE="null"; MATCH_SRC=""; MATCH_PINGOK=0; MATCH_TRIES=0; MATCH_HOP=""; MATCH_HFAIL=0
	LAST_PING=0; R_LT="x"; LT_TIME=0; LT_HFAIL=0
	load_last_server
	NOW=$(date +%s); LAST_MIN=0; LAST_HOUR=$((NOW / 3600))
	update_baseline
	build_events_js; build_matches_js; build_devices_js
	write_history; write_seconds; write_hourly
	log "Daemon avviato (v$VERSION): gateway ${GW_IP:-?}, Internet $CFG_TARGET, WAN $WAN_IF"
	while true; do
		if [ -f "$RELOAD_FLAG" ]; then
			rm -f "$RELOAD_FLAG"
			reconfigure
			log "Impostazioni ricaricate: gateway ${GW_IP:-?}, Internet $CFG_TARGET"
		fi
		if [ "$CFG_ENABLED" = "1" ]; then
			cycle
			TICK=$((TICK + 1))
			sleep 1
		else
			[ "$BLOAT" = "1" ] && end_event
			finish_match
			NOW=$(date +%s)
			write_status
			sleep 5
		fi
	done
}

daemon_running() {
	[ -f "$PID_FILE" ] && kill -0 "$(cat "$PID_FILE")" 2>/dev/null
}

start_daemon() {
	mkdir -p "$TMP_DIR"
	expire "$TMP_DIR/start.lock" 60
	mkdir "$TMP_DIR/start.lock" 2>/dev/null || return 0
	if ! daemon_running; then
		nohup sh "$SCRIPT_PATH" daemon >/dev/null 2>&1 &
		echo $! > "$PID_FILE"
	fi
	rmdir "$TMP_DIR/start.lock"
}

# Aspetta che il daemon sia davvero uscito (finisce il giro in corso e salva
# la partita): cosi' un riavvio non lascia due daemon attivi insieme.
stop_daemon() {
	daemon_running || return 0
	_pid="$(cat "$PID_FILE")"
	kill "$_pid" 2>/dev/null
	_w=0
	while kill -0 "$_pid" 2>/dev/null && [ "$_w" -lt 10 ]; do sleep 1; _w=$((_w + 1)); done
	kill -0 "$_pid" 2>/dev/null && kill -9 "$_pid" 2>/dev/null
	rm -f "$PID_FILE"
}

# ---------------------------------------------------------------------
#  Interfaccia web (Merlin Addon API)
# ---------------------------------------------------------------------
# nome nel menu nella lingua dell'interfaccia del router; si cancellano entrambe le versioni
MENU_DEL='/tabName: "Monitor Linea"/d;/tabName: "Line Monitor"/d'
menu_tag() {
	case "$(nvram get preferred_lang)" in
		IT|it) MENU_TAG='tabName: "Monitor Linea"' ;;
		*)     MENU_TAG='tabName: "Line Monitor"' ;;
	esac
}

# modifica /tmp/menuTree.js riscrivendo lo stesso file: sed -i lo rinomina e,
# se il file e' occupato da un bind mount, fallisce con "Device or resource busy"
menutree_sed() {
	sed "$1" /tmp/menuTree.js > /tmp/menuTree.js.nm && cat /tmp/menuTree.js.nm > /tmp/menuTree.js
	rm -f /tmp/menuTree.js.nm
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
	menu_tag
	# lo slot gia' usato, se contiene ancora questa pagina: am_get_webui_page la riconosce solo
	# se il contenuto e' identico, e dopo un aggiornamento la vecchia copia restava in un altro slot
	_old="$(cat "$TMP_DIR/page" 2>/dev/null)"
	if [ -n "$_old" ] && grep -qF "<title>Monitor Linea</title>" "/www/user/$_old" 2>/dev/null; then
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
		menutree_sed "$MENU_DEL"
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
			menutree_sed "$MENU_DEL"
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
	grep -q "# NetMon" "$_f" || echo "$2 # NetMon" >> "$_f"
	chmod 755 "$_f"
}

remove_hook() {
	[ -f "/jffs/scripts/$1" ] && sed -i '/# NetMon/d' "/jffs/scripts/$1"
}

do_install() {
	if [ ! -f /usr/sbin/helper.sh ]; then
		echo "Errore: serve Asuswrt-Merlin con supporto Addon API."
		exit 1
	fi
	if [ ! -f "$PAGE_SRC" ]; then
		echo "Errore: manca $PAGE_SRC. Copia tutta la cartella netmon in /jffs/addons/."
		exit 1
	fi
	if [ "$(nvram get jffs2_scripts)" != "1" ]; then
		echo "Attivo 'Enable JFFS custom scripts and configs'..."
		nvram set jffs2_scripts=1
		nvram commit
	fi
	chmod 755 "$SCRIPT_PATH"
	# le impostazioni mancanti usano i valori predefiniti di setting();
	# il dispositivo da gioco si prende dal Geo-Filter, se configurato
	if [ -z "$(am_settings_get netmon_dev)" ]; then
		_gfd="$(am_settings_get geofilter_devices | tr ',' ' ' | awk '{ print $1 }')"
		is_ip "$_gfd" && am_settings_set netmon_dev "$_gfd"
	fi
	add_hook services-start "sh $SCRIPT_PATH startup &"
	add_hook service-event "case \"\$2\" in netmon*) sh $SCRIPT_PATH service_event \"\$1\" \"\$2\" & ;; esac"
	do_startup
	echo ""
	echo "Monitor Linea $VERSION installato."
	echo "Apri l'interfaccia web del router: la pagina 'Monitor Linea' e' in $(cat "$TMP_DIR/page" 2>/dev/null)"
	echo "(nel menu Game o System Info). Ricarica la pagina con Ctrl+F5."
}

do_uninstall() {
	stop_daemon
	unmount_ui
	remove_hook services-start
	remove_hook service-event
	rm -rf "$TMP_DIR" "$WEB_DIR"
	sed -i '/^netmon_/d' /jffs/addons/custom_settings.txt 2>/dev/null
	echo "Monitor Linea rimosso. Per cancellare file e storico: rm -rf $ADDON_DIR"
}

do_startup() {
	mkdir -p "$TMP_DIR" "$DATA_DIR"
	mount_ui
	start_daemon
}

do_clear() {
	stop_daemon
	: > "$EVENTS"; : > "$MATCHES"; : > "$HOURLY"
	rm -f "$MINUTES" "$SAMPLES" "$TALKERS" "$TMP_DIR/ct_prev"
	start_daemon
	log "Storico azzerato"
}

do_status() {
	load_config
	echo "Monitor Linea $VERSION"
	if daemon_running; then echo "  Daemon:       attivo (PID $(cat "$PID_FILE"))"; else echo "  Daemon:       fermo"; fi
	echo "  Abilitato:    $CFG_ENABLED"
	echo "  Interfaccia:  $WAN_IF"
	echo "  Gateway:      $CFG_GW   Internet: $CFG_TARGET"
	echo "  Dispositivo:  ${CFG_DEV:-nessuno}"
	echo "  Soglia lag:   +$CFG_THR ms   Linea: ${CFG_DOWN}/${CFG_UP} Mbps (0 = automatica)"
	echo "  Eventi lag:   $(wc -l < "$EVENTS" 2>/dev/null || echo 0)   Partite: $(wc -l < "$MATCHES" 2>/dev/null || echo 0)"
	echo "  Pagina web:   $(cat "$TMP_DIR/page" 2>/dev/null)"
	[ -s "$SAMPLES" ] && echo "  Ultimo campione (t gw inet partita rx tx): $(tail -n 1 "$SAMPLES")"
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

do_check() {
	echo "Monitor Linea $VERSION check"
	ck_common
	ck_bin ping "ping" FAIL "niente misure" "no measurements"
	if ping -c 1 -W 1 127.0.0.1 2>/dev/null | grep -q "time="; then ck OK "ping -W" "ok"
	else ck FAIL "ping -W" "ping -c 1 -W 1 non da' il tempo di risposta" "ping -c 1 -W 1 gives no round-trip time"; fi
	ck_bin traceroute "traceroute" WARN "niente gateway del provider, ping al salto e tracciato" "no ISP gateway, hop ping or traceroute"
	ck_bin curl "curl" WARN "niente citta' dei server" "no server cities"
	load_config
	if [ -r "$WAN_STATS/rx_bytes" ]; then ck OK "WAN bytes" "$WAN_IF"
	else ck WARN "WAN bytes" "contatori di $WAN_IF non leggibili: niente grafico della banda" "$WAN_IF counters not readable: no bandwidth chart"; fi
	ck_v6 "attivo: le partite su IPv6 non vengono riconosciute" "enabled: matches over IPv6 are not detected"
	ck_end
}

# per i test: caricare le funzioni senza eseguire nulla
[ -n "$NM_SOURCE" ] && return 0

case "$1" in
	install)    do_install ;;
	uninstall)  do_uninstall ;;
	startup)    do_startup ;;
	remount)    unmount_ui; rm -f "$TMP_DIR/page"; mount_ui; echo "Pagina aggiornata: ricarica il browser con Ctrl+F5" ;;
	start)      start_daemon ;;
	stop)       stop_daemon ;;
	restart)    stop_daemon; start_daemon ;;
	clear)      do_clear ;;
	daemon)     run_daemon ;;
	status)     do_status ;;
	check)      do_check ;;
	service_event)
		case "$3" in
			netmon)      touch "$RELOAD_FLAG"; start_daemon ;;
			netmonclear) do_clear ;;
			netmontrace_*) do_trace "${3#netmontrace_}" ;;
		esac
		;;
	*)
		echo "Uso: $0 {install|uninstall|start|stop|restart|status|check|clear|remount}"
		exit 1
		;;
esac
