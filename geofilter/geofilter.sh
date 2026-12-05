#!/bin/sh
# =====================================================================
#  Geo-Filter per Asuswrt-Merlin 3006.102.x
#  Filtro connessioni basato sulla distanza (stile NetDuma) per console
#  e PC da gioco.
#
#  Uso:  geofilter.sh install | uninstall | start | stop | restart
#                     status | check | flush
# =====================================================================

VERSION="1.6.9"
# Formato dei file di cache qui sotto (geo_cache ... decisions): va aumentato SOLO
# quando cambia il formato di uno di questi file. A ogni cambio il daemon li
# cancella e li ricostruisce (nuove richieste a ip-api).
CACHE_FORMAT=2
ADDON_DIR="/jffs/addons/geofilter"
SCRIPT_PATH="$ADDON_DIR/geofilter.sh"
PAGE_SRC="$ADDON_DIR/geofilter.asp"
WEB_DIR="/www/user/geofilter"          # servito come /user/geofilter/
TMP_DIR="/tmp/geofilter"
GEO_CACHE="$TMP_DIR/geo_cache"         # ip lat lon cc city
PING_CACHE="$TMP_DIR/ping_cache"       # ip rtt epoch          (Ping Assist, ICMP)
LAT_CACHE="$TMP_DIR/lat_cache"         # ip rtt epoch  rtt: "85", "~85" (traceroute) o "-"
# hosts (e decisions, che il daemon copia in hosts), 15 colonne:
#   ip state dist dev cc city lat lon rtt lastseen kind rport bytes act lrtt
# Monitor Linea e Game Mode le leggono per posizione ($1 ip, $4 dev, $10 lastseen,
# $11 kind, $12 rport): se cambiano, aumenta CACHE_FORMAT e aggiorna anche
# update_match() in netmon/netmon.sh e scan_flows() in gamemode/gamemode.sh.
HOSTS_DB="$TMP_DIR/hosts"
ACTIVE="$TMP_DIR/active"
WAN_GEO="$TMP_DIR/wan_geo"            # lat lon cc city della connessione Internet
PID_FILE="$TMP_DIR/daemon.pid"
RELOAD_FLAG="$TMP_DIR/reload"
IPSET_NAME="GeoFilterBlock"
CHAIN="GEOFILTER"
BLOCK_TIMEOUT=3600      # secondi di blocco per un host fuori raggio
PINGLIMIT_TIMEOUT=900   # secondi di blocco per un server con ping sopra il Ping Limit
LAT_TTL=$PINGLIMIT_TIMEOUT  # una misura di latenza vale quanto il blocco che puo' causare
LOOP_SECS=2             # intervallo di controllo connessioni
LOOKUP_MIN_INTERVAL=5   # ip-api.com: max 15 richieste batch al minuto
HOST_TTL=600            # per quanto tempo un host resta visibile sulla mappa
MAX_PINGS_PER_CYCLE=5
GEO_API="http://ip-api.com/batch?fields=status,query,lat,lon,countryCode,city"

[ -f /usr/sbin/helper.sh ] && . /usr/sbin/helper.sh

log() {
	logger -t "GeoFilter" "$*"
	[ -t 1 ] && echo "GeoFilter: $*"
	return 0    # senza terminale il test qui sopra vale 1: chi finisce con log restituirebbe errore
}

setting() {
	_v="$(am_settings_get "geofilter_$1" 2>/dev/null)"
	[ -z "$_v" ] && _v="$2"
	printf '%s' "$_v"
}

# Tiene solo indirizzi IPv4 validi da una lista separata da virgole/spazi
clean_ip_list() {
	echo "$1" | tr ',;' '  ' | tr -s ' ' '\n' |
		grep -E '^([0-9]{1,3}\.){3}[0-9]{1,3}$' | sort -u | tr '\n' ' '
}

# ---------------------------------------------------------------------
#  Profili gioco: stessi giochi del Game Mode, ma senza le porte dei servizi
#  di piattaforma (qui verrebbero bloccate). Porte UDP in formato iptables
#  multiport (max 15 porte, un intervallo conta 2). Due elenchi:
#   game_ports   porte "di entrambi i lati": la connessione e' di gioco se
#                la porta locale o quella remota e' nell'elenco; se anche la
#                porta remota lo e', l'altro capo e' un giocatore (peer, P2P)
#   game_rports  porte dei server: conta solo la porta remota, l'altro capo
#                e' sempre un server
#  Entrambi vuoti (profilo "all") = tutto il traffico UDP del dispositivo.
# ---------------------------------------------------------------------
GAME_KEYS="cod fortnite valorant apex eafc rocket overwatch steam psn xbox all custom"

game_ports() {
	case "$CFG_GAME" in
		cod)    echo "3074:3079" ;;      # Call of Duty / Warzone (console e PC)
		xbox)   echo "3074" ;;
		# porte 1-65535, intervalli crescenti, max 15 slot (limite di multiport)
		custom) setting ports '' | tr -d ' ' | tr '-' ':' | awk -F, '
			/^[0-9]+(:[0-9]+)?(,[0-9]+(:[0-9]+)?)*$/ {
				s = 0
				for (i = 1; i <= NF; i++) {
					n = split($i, a, ":")
					for (j = 1; j <= n; j++) if (a[j] + 0 < 1 || a[j] + 0 > 65535) exit
					if (n == 2 && a[1] + 0 >= a[2] + 0) exit
					s += n
				}
				if (s <= 15) print
			}' ;;
	esac
}

game_rports() {
	case "$CFG_GAME" in
		fortnite)  echo "9000:9100" ;;
		valorant)  echo "7000:8000,8180:8181" ;;
		apex)      echo "37000:40000" ;;
		eafc)      echo "3659,9000:9999" ;;        # EA Sports FC / Battlefield
		rocket)    echo "7000:9000" ;;
		overwatch) echo "26400:27000" ;;
		# esclusi i servizi di piattaforma, che il filtro bloccherebbe come server lontani:
		# client Steam 27015-27030, STUN Sony 3478-3479, Teredo Xbox 3544
		steam)     echo "27031:27200" ;;           # CS2, Dota 2, Steam Datagram Relay
		psn)       echo "3658" ;;                  # PlayStation Network
	esac
}

# Reti dei servizi online (matchmaking, login, relay): mai bloccate,
# ovunque si trovino, con qualsiasi profilo (anche "Tutti i giochi" e
# "Personalizzato" possono essere usati per giocare a Call of Duty).
#   Call of Duty: Demonware (Activision), AS60229 -> 185.34.106.0/23
SERVICE_NETS="185.34.106.0/23"

is_number() {
	echo "$1" | grep -qE '^-?[0-9]+(\.[0-9]+)?$'
}

# Percorso di un programma (nelle cartelle del PATH e in quelle di sistema).
# Non si usa "command -v": la busybox del firmware puo' non averlo, e "fc"
# e' anche un comando interno della shell (serve il programma vero).
find_bin() {
	_o="$IFS"; IFS=:
	for _b in $PATH:/bin:/sbin:/usr/bin:/usr/sbin; do
		[ -n "$_b" ] && [ -x "$_b/$1" ] && [ ! -d "$_b/$1" ] && { IFS="$_o"; echo "$_b/$1"; return 0; }
	done
	IFS="$_o"
	return 1
}

# Impostazione numerica intera (parte decimale tolta, default se non valida)
int_setting() {
	_v="$(setting "$1" "$2")"
	is_number "$_v" || _v="$2"
	printf '%s' "${_v%%.*}"
}

load_config() {
	CFG_ENABLED="$(setting enabled 0)"
	CFG_MODE="$(setting mode filter)"
	CFG_LAT="$(setting lat 45.4642)"
	CFG_LON="$(setting lon 9.1900)"
	CFG_RADIUS="$(setting radius 1500)"
	CFG_DEVICES="$(clean_ip_list "$(setting devices '')")"
	CFG_PING="$(int_setting ping 0)"
	CFG_PINGLIMIT="$(int_setting pinglimit 0)"
	CFG_TCP="$(setting tcp 0)"
	CFG_ALLOW="$(clean_ip_list "$(setting allow '')")"
	CFG_DENY="$(clean_ip_list "$(setting deny '')")"
	is_number "$CFG_LAT" || CFG_LAT=45.4642
	is_number "$CFG_LON" || CFG_LON=9.1900
	is_number "$CFG_RADIUS" || CFG_RADIUS=1500
	[ "$CFG_MODE" = "spectate" ] || CFG_MODE="filter"
	CFG_GAME="$(setting game cod)"
	case " $GAME_KEYS " in *" $CFG_GAME "*) ;; *) CFG_GAME="cod" ;; esac
	CFG_PORTS="$(game_ports)"
	CFG_RPORTS="$(game_rports)"
	# con un profilo di gioco si filtra solo UDP: TCP e' login/store/download
	[ "$CFG_GAME" = "all" ] || CFG_TCP=0
	# profilo personalizzato senza porte valide: non filtrare nulla
	GAME_OK=1
	[ "$CFG_GAME" = "custom" ] && [ -z "$CFG_PORTS" ] && GAME_OK=0
	# filtro che blocca davvero (non disattivato, non spettatore)
	CFG_FILTER=0
	[ "$CFG_ENABLED" = "1" ] && [ "$CFG_MODE" = "filter" ] && CFG_FILTER=1
}

# ---------------------------------------------------------------------
#  Firewall
# ---------------------------------------------------------------------
fw_apply() {
	load_config
	# contatori di byte per connessione (servono a riconoscere il server della partita)
	[ -w /proc/sys/net/netfilter/nf_conntrack_acct ] && echo 1 > /proc/sys/net/netfilter/nf_conntrack_acct
	ipset create "$IPSET_NAME" hash:ip timeout "$BLOCK_TIMEOUT" -exist 2>/dev/null
	iptables -N "$CHAIN" 2>/dev/null
	iptables -F "$CHAIN"
	while iptables -D FORWARD -j "$CHAIN" 2>/dev/null; do :; done
	iptables -I FORWARD 1 -j "$CHAIN"

	[ "$CFG_FILTER" = "1" ] && [ "$GAME_OK" = "1" ] || return 0

	_protos="udp"
	[ "$CFG_TCP" = "1" ] && _protos="udp tcp"
	# i servizi online del gioco passano sempre, anche se finiti nella lista negati
	for net in $SERVICE_NETS; do
		iptables -A "$CHAIN" -s "$net" -j RETURN
		iptables -A "$CHAIN" -d "$net" -j RETURN
	done
	_fail=0
	for dev in $CFG_DEVICES; do
		for proto in $_protos; do
			if [ -z "$CFG_PORTS" ] && [ -z "$CFG_RPORTS" ]; then
				fw_pair "" ""                            # profilo "all": tutte le porte
			fi
			[ -n "$CFG_PORTS" ] && fw_pair "--ports $CFG_PORTS" "--ports $CFG_PORTS"
			[ -n "$CFG_RPORTS" ] && fw_pair "--dports $CFG_RPORTS" "--sports $CFG_RPORTS"
		done
	done
	[ "$_fail" = "1" ] && log "ERRORE: regole di blocco non applicate (porte: ${CFG_PORTS:-} ${CFG_RPORTS:-}). Il filtro NON blocca."
	for ip in $CFG_DENY; do
		ipset add "$IPSET_NAME" "$ip" timeout 0 -exist 2>/dev/null
	done
	for ip in $CFG_ALLOW; do
		ipset del "$IPSET_NAME" "$ip" 2>/dev/null
	done
}

# Coppia di regole DROP per $dev/$proto (variabili di fw_apply):
# $1 = filtro porte verso il server (andata), $2 = filtro porte dal server (ritorno)
fw_pair() {
	# shellcheck disable=SC2086
	iptables -A "$CHAIN" -p "$proto" -s "$dev" ${1:+-m multiport $1} -m set --match-set "$IPSET_NAME" dst -j DROP || _fail=1
	# shellcheck disable=SC2086
	iptables -A "$CHAIN" -p "$proto" -d "$dev" ${2:+-m multiport $2} -m set --match-set "$IPSET_NAME" src -j DROP || _fail=1
}

fw_remove() {
	while iptables -D FORWARD -j "$CHAIN" 2>/dev/null; do :; done
	iptables -F "$CHAIN" 2>/dev/null
	iptables -X "$CHAIN" 2>/dev/null
	ipset destroy "$IPSET_NAME" 2>/dev/null
}

# Le connessioni gia' accelerate in hardware (Broadcom flow cache)
# saltano iptables: dopo un nuovo blocco vanno svuotate.
flush_flows() {
	_fc="$(find_bin fc)" && "$_fc" flush >/dev/null 2>&1
	return 0
}

block_count() {
	ipset list "$IPSET_NAME" 2>/dev/null | grep -cE '^([0-9]{1,3}\.){3}[0-9]{1,3}'
}

# Solo i blocchi temporanei: le voci della lista Negati (timeout 0) vengono
# rimesse subito da fw_apply, quindi non contano come "sbloccate"
temp_block_count() {
	ipset list "$IPSET_NAME" 2>/dev/null | grep -E '^([0-9]{1,3}\.){3}[0-9]{1,3}' | grep -vc ' timeout 0$'
}

# ---------------------------------------------------------------------
#  Raccolta connessioni, geolocalizzazione, decisione
# ---------------------------------------------------------------------

# Output: dev ip proto  (solo IP pubblici remoti dei dispositivi filtrati)
collect_active() {
	: > "$ACTIVE"
	[ -n "$CFG_DEVICES" ] && [ "$GAME_OK" = "1" ] || return 0
	_wan="$(nvram get wan0_ipaddr)"
	_tmax=180; read -r _tmax 2>/dev/null < /proc/sys/net/netfilter/nf_conntrack_udp_timeout_stream
	awk -v devs=" $CFG_DEVICES " -v wan="$_wan" -v tcp="$CFG_TCP" -v ports="$CFG_PORTS" -v rports="$CFG_RPORTS" -v svc="$SERVICE_NETS" '
	BEGIN {
		np = ranges(ports, lo, hi); nr = ranges(rports, rlo, rhi)
		all = (np == 0 && nr == 0)
		nd = split(devs, dv, " ")
		ns = (svc == "") ? 0 : split(svc, sv, " ")
		for (k = 1; k <= ns; k++) { split(sv[k], c, "/"); sbase[k] = ip2n(c[1]); ssize[k] = 2 ^ (32 - c[2]) }
	}
	# "3074:3079,9000" -> L[k] e H[k], restituisce il numero di intervalli
	function ranges(str, L, H,  n, k, pr, ab) {
		n = (str == "") ? 0 : split(str, pr, ",")
		for (k = 1; k <= n; k++) { L[k] = pr[k] + 0; H[k] = (split(pr[k], ab, ":") == 2) ? ab[2] + 0 : L[k] }
		return n
	}
	# la porta v sta in uno degli n intervalli?
	function inr(v, n, L, H,  k) {
		for (k = 1; k <= n; k++) if (v + 0 >= L[k] && v + 0 <= H[k]) return 1
		return 0
	}
	function ip2n(ip,  o) { split(ip, o, "."); return ((o[1] * 256 + o[2]) * 256 + o[3]) * 256 + o[4] }
	# IP dei servizi online del gioco (mai bloccati)
	function service(ip,  n, k) {
		n = ip2n(ip)
		for (k = 1; k <= ns; k++) if (n >= sbase[k] && n < sbase[k] + ssize[k]) return 1
		return 0
	}
	# la connessione usa una porta del profilo gioco? (elenco "entrambi i lati"
	# su una porta qualsiasi, elenco dei server sulla porta remota rp)
	function portok(rp,  i) {
		if (all || inr(rp, nr, rlo, rhi)) return 1
		for (i = 4; i <= NF; i++)
			if ($i ~ /^(sport|dport)=/ && inr(substr($i, index($i, "=") + 1), np, lo, hi)) return 1
		return 0
	}
	# la riga contiene un dispositivo filtrato? Controllo veloce e piu largo di
	# quello vero (che segue): serve solo a scartare subito le righe estranee
	function hasdev(  k) {
		for (k = 1; k <= nd; k++) if (index($0, "src=" dv[k] " ")) return 1
		return 0
	}
	function priv(ip,  o) {
		split(ip, o, ".")
		if (o[1]==10 || o[1]==127 || o[1]==0 || o[1]>=224) return 1
		if (o[1]==192 && o[2]==168) return 1
		if (o[1]==172 && o[2]>=16 && o[2]<=31) return 1
		if (o[1]==169 && o[2]==254) return 1
		if (o[1]==100 && o[2]>=64 && o[2]<=127) return 1
		return 0
	}
	$1=="ipv4" {
		p=$3
		if (p!="udp" && !(p=="tcp" && tcp=="1")) next
		if (!hasdev()) next
		# tupla originale (s1 d1 sp1 dp1) e sorgente della risposta (s2)
		s1=d1=sp1=dp1=s2=""; b = 0
		for (i=4; i<=NF; i++) {
			if ($i ~ /^bytes=/)      b += substr($i, 7) + 0   # byte (se il kernel ha l accounting)
			else if ($i ~ /^src=/)        { if (s1 == "") s1 = substr($i, 5); else if (s2 == "") s2 = substr($i, 5) }
			else if ($i ~ /^dst=/)   { if (d1 == "") d1 = substr($i, 5) }
			else if ($i ~ /^sport=/) { if (sp1 == "") sp1 = substr($i, 7) }
			else if ($i ~ /^dport=/) { if (dp1 == "") dp1 = substr($i, 7) }
		}
		if (index(devs, " " s1 " "))      { dev = s1; peer = d1; rp = dp1 }   # partita dal dispositivo
		else if (index(devs, " " s2 " ")) { dev = s2; peer = s1; rp = sp1 }   # partita dall esterno
		else next
		if (peer == wan || priv(peer)) next
		if (!portok(rp)) next
		# server dedicato: porta remota fuori dall elenco "entrambi i lati" (o nell elenco
		# dei server); peer: giocatore che usa le stesse porte del dispositivo
		kind = all ? "host" : (inr(rp, np, lo, hi) ? "peer" : "server")
		if (service(peer)) kind = "service"
		# traffico negli ultimi ~10 s: il timer della connessione e vicino al massimo
		act = ($5 + 0 >= tmax - 10) ? 1 : 0
		key = dev " " peer
		if (!(key in info)) { info[key] = dev " " peer " " p " " rp " " kind; order[++nk] = key }
		bytes[key] += b
		if (act) active[key] = 1
	}
	END {
		for (j = 1; j <= nk; j++) { key = order[j]; print info[key], bytes[key] + 0, (key in active) ? 1 : 0 }
	}' tmax="$_tmax" \
		/proc/net/nf_conntrack 2>/dev/null > "$ACTIVE"
}

# Il server della partita e' quello con la velocita' di traffico piu' alta
# (byte/s tra due controlli), sopra MATCH_MIN_RATE. Lo marca con kind "match".
# Warzone dal menu sonda decine di data center con pochi pacchetti: quelle
# connessioni sono "attive" ma quasi senza traffico, quindi restano "server".
# Aggiunge a ogni riga il campo 15 = velocita' in byte/s (0 se non nota).
# Candidati: "server" (profilo gioco), "host" (profilo Tutti i giochi) e,
# nel profilo personalizzato, anche "peer" (il server puo' usare le stesse porte).
# Il traffico e' contato per coppia dispositivo+IP (campo 4 + campo 1).
# Il campo 15 in ingresso e' la latenza da evaluate ("?" = mai misurata): se
# il server della partita non e' ancora stato misurato avvia latency_probe in
# background (poi il campo 15 diventa la velocita'): il risultato arriva in pochi secondi e serve sia
# al riquadro sulla mappa sia al Ping Limit. Usa _now di process_cycle.
MATCH_MIN_RATE=2000
mark_match_server() {
	touch "$TMP_DIR/bytes_prev"
	# con impostazioni appena cambiate process_cycle non blocca (RELOAD_FLAG):
	# allora nemmeno qui un server "pinglimit" va escluso dalla partita
	_blk="$CFG_FILTER"
	[ -f "$RELOAD_FLAG" ] && _blk=0
	_need="$(awk -v now="$_now" -v minrate="$MATCH_MIN_RATE" -v game="$CFG_GAME" \
		-v filter="$_blk" -v dec="$TMP_DIR/decisions.new" -v prev="$TMP_DIR/bytes_prev.new" '
	function cand(k) { return k == "server" || k == "host" || (k == "peer" && game == "custom") }
	# esclusi: bloccati, negati, in analisi; scartati per ping alto solo se il
	# filtro li blocca davvero (in modalita spettatore restano il server partita)
	function excl(s) { return s == "blocked" || s == "denylist" || s == "pending" || (s == "pinglimit" && filter == 1) }
	BEGIN { printf "" > dec; printf "" > prev }
	FILENAME == ARGV[1] { pb[$1, $2] = $3; pt[$1, $2] = $4; next }
	{
		row[++n] = $0; unk[n] = ($15 == "?"); key = $1 SUBSEP $4; r = 0
		if ((key in pb) && now > pt[key] && $13 + 0 >= pb[key] + 0) r = int(($13 - pb[key]) / (now - pt[key]))
		rate[n] = r
		if (cand($11) && $14 == 1 && r >= minrate && !excl($2))
			if (!best || r > br) { best = n; br = r }
	}
	END {
		for (i = 1; i <= n; i++) {
			$0 = row[i]
			if (i == best) { $11 = "match"; if (unk[i]) need = $1 }
			$15 = rate[i]
			print > dec
			print $1, $4, $13 + 0, now > prev
		}
		if (need != "") print need
	}' "$TMP_DIR/bytes_prev" "$TMP_DIR/decisions")"
	mv -f "$TMP_DIR/decisions.new" "$TMP_DIR/decisions"
	mv -f "$TMP_DIR/bytes_prev.new" "$TMP_DIR/bytes_prev"
	[ -n "$_need" ] && latency_probe "$_need"
}

# Misura la latenza di un server in background (una misura alla volta).
#  1) ping ICMP x3, si tiene il minimo (metodo "icmp");
#  2) se il server non risponde al ping (tipico dei server Azure di Call of
#     Duty) si usa traceroute e si prende l'ultimo router che risponde lungo il
#     percorso (metodo "hop"): sta nel data center del server, quindi la stima
#     e' di poco inferiore al ping reale.
# Scrive in LAT_CACHE: ip rtt epoch  (rtt "~N" se da traceroute, "-" se nessuna misura)
latency_probe() {
	mkdir "$TMP_DIR/probe.lock" 2>/dev/null || return 0
	(
		_r="$(ping -c 3 -W 1 "$1" 2>/dev/null | sed -n 's#.*= \([0-9]*\)[.0-9]*/.*#\1#p')"
		if [ -z "$_r" ] && _tr="$(find_bin traceroute)"; then
			# si ferma dopo 6 salti consecutivi senza risposta (traceroute riceve SIGPIPE).
			# Se rispondono solo i primi 2 salti (modem, primo router del provider) la
			# stima sarebbe falsamente bassa: in quel caso la misura resta "-"
			_r="$("$_tr" -n -q 2 -w 1 -m 30 "$1" 2>/dev/null | awk '
				!/^ *[0-9]+ / { next }
				{
					b = ""
					for (i = 2; i < NF; i++) if ($(i + 1) == "ms" && (b == "" || $i + 0 < b + 0)) b = $i
					if (b != "") { last = b; hop = $1 + 0; miss = 0 } else if (++miss >= 6) exit
				}
				END { if (last != "" && hop >= 3) print "~" int(last + 0.5) }')"
		fi
		# ora di fine misura: la validita' (LAT_TTL) copre tutto il blocco che ne segue
		echo "$1 ${_r:--} $(date +%s)" >> "$LAT_CACHE"
		rmdir "$TMP_DIR/probe.lock"
	) </dev/null >/dev/null 2>&1 &
}

geo_lookup() {
	_now=$(date +%s)
	[ $((_now - LAST_LOOKUP)) -lt $LOOKUP_MIN_INTERVAL ] && return 0
	awk 'FILENAME==ARGV[1] { known[$1]=1; next } !($2 in known) { print $2 }' \
		"$GEO_CACHE" "$ACTIVE" | sort -u | head -n 100 > "$TMP_DIR/lookup"
	[ -s "$TMP_DIR/lookup" ] || return 0
	LAST_LOOKUP=$_now
	_json="[$(awk '{ printf "%s\"%s\"", (NR>1 ? "," : ""), $1 }' "$TMP_DIR/lookup")]"
	curl -s -m 8 -X POST -H "Content-Type: application/json" --data "$_json" "$GEO_API" 2>/dev/null |
	awk '
	function gs(r, k,  m) {
		if (match(r, "\"" k "\":\"[^\"]*\"")) {
			m = substr(r, RSTART + length(k) + 4, RLENGTH - length(k) - 5)
			# conserva le lettere accentate (UTF-8); toglie spazi e caratteri pericolosi per JSON/HTML/CSV
			gsub(/[[:space:][:cntrl:]"\\<>&;]/, "_", m)
			return (m == "" ? "?" : m)
		}
		return "?"
	}
	function gn(r, k) {
		if (match(r, "\"" k "\":-?[0-9.]+")) return substr(r, RSTART + length(k) + 3, RLENGTH - length(k) - 3)
		return "x"
	}
	BEGIN { RS = "}" }
	{
		q = gs($0, "query"); if (q == "?") next
		if (gs($0, "status") != "success") { print q, "x", "x", "--", "?"; next }
		print q, gn($0, "lat"), gn($0, "lon"), gs($0, "countryCode"), gs($0, "city")
	}' >> "$GEO_CACHE"
}

# Output: dev ip state dist cc city lat lon kind rport bytes act lrtt
# lrtt = latenza da latency_probe: "N", "~N" (traceroute), "-" (nessuna risposta), "?" (mai misurata).
# Ping Limit: un host nel raggio (o non localizzato) con latenza misurata sopra
# la soglia diventa "pinglimit" e viene bloccato come quelli fuori raggio.
evaluate() {
	awk -v hlat="$CFG_LAT" -v hlon="$CFG_LON" -v R="$CFG_RADIUS" \
	    -v allow=" $CFG_ALLOW " -v deny=" $CFG_DENY " \
	    -v now="$_now" -v ttl="$LAT_TTL" -v plim="$CFG_PINGLIMIT" '
	function rad(d) { return d * 3.14159265358979 / 180 }
	function dist(a1, o1, a2, o2,  dl, dn, h) {
		dl = rad(a2 - a1); dn = rad(o2 - o1)
		h = sin(dl/2)^2 + cos(rad(a1)) * cos(rad(a2)) * sin(dn/2)^2
		return 2 * 6371 * atan2(sqrt(h), sqrt(1 - h))
	}
	FILENAME == ARGV[1] { lat[$1]=$2; lon[$1]=$3; cc[$1]=$4; city[$1]=$5; next }
	FILENAME == ARGV[2] { if (now - $3 < ttl) lr[$1] = $2; next }
	{
		ip = $2
		if ($5 == "service") st = "service"
		else if (index(allow, " " ip " ")) st = "allowlist"
		else if (index(deny, " " ip " ")) st = "denylist"
		else if (!(ip in lat)) st = "pending"
		else if (lat[ip] == "x") st = "unknown"
		else st = ""
		d = -1
		if ((ip in lat) && lat[ip] != "x") {
			d = int(dist(hlat, hlon, lat[ip], lon[ip]))
			if (st == "") st = (d <= R) ? "inside" : "outside"
		}
		la = (ip in lat) ? lat[ip] : "x"; lo = (ip in lon) ? lon[ip] : "x"
		c = (ip in cc) ? cc[ip] : "--"; ci = (ip in city) ? city[ip] : "?"
		lt = (ip in lr) ? lr[ip] : "?"
		v = lt; sub(/^~/, "", v)
		if (plim > 0 && (st == "inside" || st == "unknown") && v ~ /^[0-9]+$/ && v + 0 > plim) st = "pinglimit"
		print $1, ip, st, d, c, ci, la, lo, $5, $4, $6, $7, lt
	}' "$GEO_CACHE" "$LAT_CACHE" "$ACTIVE"
}

# Imposta RTT (ms interi, "-" se nessuna risposta, "wait" se rimandato).
# Usa _now di process_cycle.
ping_rtt() {
	# prima la misura ICMP di latency_probe, poi il ping ICMP di Ping Assist. Le stime
	# "~N" da traceroute non valgono: sono piu basse del ping reale e farebbero
	# passare server lontani
	RTT="$(awk -v ip="$1" -v now="$_now" -v lt="$LAT_TTL" '
		$1 != ip { next }
		FILENAME == ARGV[1] { if (now - $3 < lt && $2 ~ /^[0-9]+$/) l = $2; next }
		now - $3 < 300 { r = $2 }
		END { print (l != "" ? l : r) }' "$LAT_CACHE" "$PING_CACHE")"
	[ -n "$RTT" ] && return
	if [ "$PINGS_DONE" -ge "$MAX_PINGS_PER_CYCLE" ]; then RTT="wait"; return; fi
	PINGS_DONE=$((PINGS_DONE + 1))
	RTT="$(ping -c 1 -W 1 "$1" 2>/dev/null | sed -n 's/.*time=\([0-9.]*\).*/\1/p' | cut -d. -f1)"
	[ -z "$RTT" ] && RTT="-"
	echo "$1 $RTT $_now" >> "$PING_CACHE"
}

process_cycle() {
	collect_active
	[ -s "$ACTIVE" ] || return 0
	geo_lookup
	_now=$(date +%s)
	PINGS_DONE=0
	: > "$TMP_DIR/decisions"
	evaluate | while read -r dev ip st d cc city lat lon kind rport bytes act lrtt; do
		rtt="-"
		if [ "$st" = "outside" ] && [ "$CFG_PING" -gt 0 ] 2>/dev/null; then
			ping_rtt "$ip"
			rtt="$RTT"
			if [ "$rtt" = "wait" ]; then
				st="pending"; rtt="-"
			elif [ "$rtt" != "-" ] && [ "$rtt" -le "$CFG_PING" ] 2>/dev/null &&
			     { [ "$CFG_PINGLIMIT" -le 0 ] || [ "$rtt" -le "$CFG_PINGLIMIT" ]; } 2>/dev/null; then
				# Ping Assist non fa passare chi supera il Ping Limit
				st="assist"
			fi
		fi
		# ping mostrato: quello di Ping Assist, altrimenti la latenza misurata
		[ "$rtt" = "-" ] && [ "$lrtt" != "?" ] && rtt="${lrtt:--}"
		# durata del blocco secondo il motivo (vuota = non si blocca)
		case "$st" in
			outside|denylist) _to="$BLOCK_TIMEOUT" ;;
			pinglimit)        _to="$PINGLIMIT_TIMEOUT" ;;
			*)                _to="" ;;
		esac
		# niente nuovi blocchi con impostazioni appena cambiate (es. filtro
		# disattivato): il prossimo giro ricarica la configurazione
		if [ -n "$_to" ] && [ "$CFG_FILTER" = "1" ] && [ ! -f "$RELOAD_FLAG" ]; then
			[ "$st" = "outside" ] && st="blocked"
			# la regola DROP agisce su ogni pacchetto (anche connessioni gia'
			# aperte) e solo sulle porte del gioco: le altre connessioni restano
			if ! ipset test "$IPSET_NAME" "$ip" >/dev/null 2>&1; then
				ipset add "$IPSET_NAME" "$ip" timeout "$_to" -exist 2>/dev/null
				touch "$TMP_DIR/newblocks"
			fi
		fi
		# campo 15 = lrtt, usato e poi sostituito da mark_match_server
		echo "$ip $st $d $dev $cc $city $lat $lon $rtt $_now ${kind:-host} ${rport:-0} ${bytes:-0} ${act:-0} ${lrtt:-?}" >> "$TMP_DIR/decisions"
	done
	mark_match_server
	if [ -f "$TMP_DIR/newblocks" ]; then
		rm -f "$TMP_DIR/newblocks"
		flush_flows
	fi
}

# Geolocalizza l'IP pubblico del router (richiesta senza IP = chi chiama)
geo_wan() {
	curl -s -m 8 "http://ip-api.com/json/?fields=status,lat,lon,countryCode,city" 2>/dev/null |
	awk '
	function gs(r, k,  m) {
		if (match(r, "\"" k "\":\"[^\"]*\"")) {
			m = substr(r, RSTART + length(k) + 4, RLENGTH - length(k) - 5)
			gsub(/[[:space:][:cntrl:]"\\<>&;]/, "_", m); return m
		}
		return ""
	}
	function gn(r, k) {
		if (match(r, "\"" k "\":-?[0-9.]+")) return substr(r, RSTART + length(k) + 3, RLENGTH - length(k) - 3)
		return ""
	}
	{
		if (gs($0, "status") != "success") exit
		la = gn($0, "lat"); lo = gn($0, "lon")
		if (la != "" && lo != "") print la, lo, gs($0, "countryCode"), gs($0, "city")
	}' > "$WAN_GEO.new"
	if [ -s "$WAN_GEO.new" ]; then mv -f "$WAN_GEO.new" "$WAN_GEO"; else rm -f "$WAN_GEO.new"; fi
}

merge_hosts() {
	_now=$(date +%s)
	touch "$TMP_DIR/decisions"
	awk -v now="$_now" -v ttl="$HOST_TTL" '
		FILENAME == ARGV[1] { seen[$1] = 1; print; next }
		!($1 in seen) && (now - $10) < ttl { print }
	' "$TMP_DIR/decisions" "$HOSTS_DB" > "$HOSTS_DB.new"
	mv -f "$HOSTS_DB.new" "$HOSTS_DB"
	: > "$TMP_DIR/decisions"
}

write_status() {
	_now=$(date +%s)
	_out="$WEB_DIR/status.js"
	mkdir -p "$WEB_DIR"
	{
		printf 'var gf_status={"ver":"%s","time":%s,"enabled":%s,"mode":"%s","blocked":%s,"wan":' \
			"$VERSION" "$_now" "${CFG_ENABLED:-0}" "$CFG_MODE" "$(block_count)"
		# posizione approssimativa della connessione Internet (per "Autolocalizza")
		if [ -s "$WAN_GEO" ]; then
			awk '{ printf "{\"lat\":%s,\"lon\":%s,\"cc\":\"%s\",\"city\":\"%s\"}", $1, $2, $3, $4 }' "$WAN_GEO"
		else
			printf 'null'
		fi
		printf ',"hosts":['
		awk -v now="$_now" '
		function num(v) { return (v ~ /^-?[0-9.]+$/) ? v : "null" }
		{
			k = ($11 == "") ? "host" : $11; rp = ($12 == "") ? 0 : $12
			printf "%s[\"%s\",\"%s\",%s,\"%s\",\"%s\",\"%s\",%s,%s,\"%s\",%d,\"%s\",%d,%d]", (NR>1 ? "," : ""),
				$1, $2, num($3), $4, $5, $6, num($7), num($8), $9, now - $10, k, rp, $15 + 0
		}' "$HOSTS_DB"
		printf '],"devices":['
		awk '
		{
			n = $4; gsub(/[^A-Za-z0-9._-]/, "", n); if (n == "") n = "*"
			printf "%s[\"%s\",\"%s\",\"%s\"]", (NR>1 ? "," : ""), $3, $2, n
		}' /var/lib/misc/dnsmasq.leases 2>/dev/null
		printf ']};\n'
	} > "$_out.tmp"
	mv -f "$_out.tmp" "$_out"
}

run_daemon() {
	mkdir -p "$TMP_DIR" "$WEB_DIR"
	# un solo daemon: un secondo daemon con la configurazione vecchia continuerebbe
	# a bloccare anche dopo aver disattivato il filtro
	kill_daemons
	echo $$ > "$PID_FILE"
	# cache con un formato diverso (non una versione qualsiasi): si ricostruisce.
	# Solo dopo kill_daemons: il daemon vecchio riscriverebbe i file nel formato vecchio
	_cv=""; read -r _cv 2>/dev/null < "$TMP_DIR/cache_ver"
	if [ "$_cv" != "$CACHE_FORMAT" ]; then
		rm -f "$GEO_CACHE" "$PING_CACHE" "$HOSTS_DB" "$TMP_DIR/decisions" "$WAN_GEO" "$LAT_CACHE" "$TMP_DIR/bytes_prev"
		echo "$CACHE_FORMAT" > "$TMP_DIR/cache_ver"
	fi
	touch "$GEO_CACHE" "$PING_CACHE" "$LAT_CACHE" "$HOSTS_DB"
	rmdir "$TMP_DIR/probe.lock" 2>/dev/null   # misura interrotta da un daemon precedente
	# alla chiusura toglie il file PID solo se e' ancora il suo (non quello di un
	# daemon nuovo, avviato mentre questo finiva il suo "sleep")
	trap '[ "$(cat "$PID_FILE" 2>/dev/null)" = "$$" ] && rm -f "$PID_FILE"; exit 0' TERM INT
	load_config
	LAST_LOOKUP=0
	_tick=0
	log "Daemon avviato (v$VERSION)"
	while true; do
		if [ -f "$RELOAD_FLAG" ]; then
			rm -f "$RELOAD_FLAG"
			load_config
			# le decisioni dell'ultimo giro e l'elenco host sono della configurazione
			# vecchia: li svuota il daemon stesso, cosi' merge_hosts non puo' riportarli
			: > "$TMP_DIR/decisions"
			: > "$HOSTS_DB"
		fi
		if [ "$CFG_ENABLED" = "1" ] && [ -n "$CFG_DEVICES" ]; then
			process_cycle
		fi
		# posizione della connessione: subito, poi ogni ~6 ore (o finche' non riesce)
		if [ ! -s "$WAN_GEO" ] && [ $((_tick % 30)) -eq 0 ] || [ $((_tick % 10800)) -eq 1 ]; then
			geo_wan
		fi
		_tick=$((_tick + 1))
		# aggiorna lo stato per la pagina web ogni ~4 secondi
		if [ $((_tick % 2)) -eq 0 ]; then
			merge_hosts
			write_status
		fi
		# evita che le cache crescano senza limite
		if [ $((_tick % 900)) -eq 0 ]; then
			tail -n 5000 "$GEO_CACHE" > "$GEO_CACHE.new" && mv -f "$GEO_CACHE.new" "$GEO_CACHE"
			tail -n 500 "$PING_CACHE" > "$PING_CACHE.new" && mv -f "$PING_CACHE.new" "$PING_CACHE"
			tail -n 500 "$LAT_CACHE" > "$LAT_CACHE.new" && mv -f "$LAT_CACHE.new" "$LAT_CACHE"
		fi
		sleep "$LOOP_SECS"
	done
}

daemon_running() {
	[ -f "$PID_FILE" ] && kill -0 "$(cat "$PID_FILE")" 2>/dev/null
}

start_daemon() {
	mkdir -p "$TMP_DIR"
	# lock atomico: due avvii ravvicinati (Applica premuto due volte, eventi
	# simultanei) non devono lanciare due daemon
	# lock rimasto da un avvio interrotto (piu' vecchio di 1 minuto): si toglie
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

# Ferma ogni processo del daemon, anche quelli rimasti senza file PID, tranne
# chi la chiama. ps scrive su file e non dentro $(...): una subshell avrebbe la
# stessa riga di comando del daemon e verrebbe scambiata per un altro daemon.
kill_daemons() {
	mkdir -p "$TMP_DIR"
	ps w > "$TMP_DIR/ps.$$" 2>/dev/null
	# qui ps ha gia' finito: nella subshell gira solo awk
	_pids=$(awk -v self="$$" '/geofilter\.sh daemon/ && $1 != self { print $1 }' "$TMP_DIR/ps.$$")
	rm -f "$TMP_DIR/ps.$$"
	[ -z "$_pids" ] && return 0
	# shellcheck disable=SC2086
	kill $_pids 2>/dev/null
	# il daemon esce solo quando finisce il comando in corso (curl ha -m 8): aspetta
	# fino a 10 s, poi chiude a forza chi resta (non deve scrivere dopo chi lo sostituisce)
	_w=0
	while [ -n "$_pids" ] && [ "$_w" -lt 10 ]; do
		sleep 1; _w=$((_w + 1))
		_pids=$(for _p in $_pids; do kill -0 "$_p" 2>/dev/null && echo "$_p"; done)
	done
	# shellcheck disable=SC2086
	[ -n "$_pids" ] && kill -9 $_pids 2>/dev/null
	return 0
}

stop_daemon() {
	kill_daemons
	rm -f "$PID_FILE"
}

# ---------------------------------------------------------------------
#  Interfaccia web (Merlin Addon API)
# ---------------------------------------------------------------------
# La nostra voce di menu si riconosce dal nome della scheda: niente regex sul
# nome della pagina (user1.asp non deve toccare user10.asp di un altro addon)
MENU_TAG='tabName: "Geo-Filter"'

# modifica /tmp/menuTree.js riscrivendo lo stesso file: sed -i lo rinomina e,
# se il file e' occupato da un bind mount, fallisce con "Device or resource busy"
menutree_sed() {
	sed "$1" /tmp/menuTree.js > /tmp/menuTree.js.gf && cat /tmp/menuTree.js.gf > /tmp/menuTree.js
	rm -f /tmp/menuTree.js.gf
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
	if [ -n "$_old" ] && grep -qF "<title>Geo-Filter</title>" "/www/user/$_old" 2>/dev/null; then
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
		# eventuale voce rimasta da una pagina precedente
		menutree_sed "/$MENU_TAG/d"
		_anchor=""
		for a in Advanced_GameBoost_Content.asp Tools_Sysinfo.asp Tools_OtherSettings.asp; do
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
	rm -rf "$WEB_DIR"
	ui_unlock
}

# ---------------------------------------------------------------------
#  Installazione
# ---------------------------------------------------------------------
add_hook() {
	_f="/jffs/scripts/$1"
	[ -f "$_f" ] || printf '#!/bin/sh\n\n' > "$_f"
	grep -q "# GeoFilter" "$_f" || echo "$2 # GeoFilter" >> "$_f"
	chmod 755 "$_f"
}

remove_hook() {
	[ -f "/jffs/scripts/$1" ] && sed -i '/# GeoFilter/d' "/jffs/scripts/$1"
}

set_default() {
	[ -z "$(am_settings_get "geofilter_$1")" ] && am_settings_set "geofilter_$1" "$2"
}

do_install() {
	if [ ! -f /usr/sbin/helper.sh ]; then
		echo "Errore: serve Asuswrt-Merlin con supporto Addon API."
		exit 1
	fi
	if [ ! -f "$PAGE_SRC" ]; then
		echo "Errore: manca $PAGE_SRC. Copia entrambi i file in $ADDON_DIR."
		exit 1
	fi
	if [ "$(nvram get jffs2_scripts)" != "1" ]; then
		echo "Attivo 'Enable JFFS custom scripts and configs'..."
		nvram set jffs2_scripts=1
		nvram commit
	fi
	chmod 755 "$SCRIPT_PATH"
	set_default enabled 0
	set_default mode filter
	set_default lat 45.4642
	set_default lon 9.1900
	set_default radius 1500
	set_default ping 0
	set_default pinglimit 0
	set_default tcp 0
	set_default game cod

	add_hook services-start "sh $SCRIPT_PATH startup &"
	add_hook firewall-start "sh $SCRIPT_PATH firewall"
	add_hook service-event "case \"\$2\" in geofilter*) sh $SCRIPT_PATH service_event \"\$1\" \"\$2\" & ;; esac"

	do_startup
	echo ""
	echo "Geo-Filter $VERSION installato."
	echo "Apri l'interfaccia web del router: la pagina 'Geo-Filter' e' in $(cat "$TMP_DIR/page" 2>/dev/null)"
	echo "(nel menu Game o System Info). Ricarica la pagina con Ctrl+F5."
}

do_uninstall() {
	stop_daemon
	fw_remove
	unmount_ui
	remove_hook services-start
	remove_hook firewall-start
	remove_hook service-event
	rm -rf "$TMP_DIR"
	sed -i '/^geofilter_/d' /jffs/addons/custom_settings.txt 2>/dev/null
	echo "Geo-Filter rimosso. Per cancellare i file: rm -rf $ADDON_DIR"
}

do_startup() {
	mkdir -p "$TMP_DIR"
	mount_ui
	fw_apply
	start_daemon
}

do_restart() {
	load_config
	# Applica (e ogni riavvio) sblocca sempre tutti i server
	if [ "$CFG_FILTER" = "1" ]; then
		log "Impostazioni applicate: sbloccati $(temp_block_count) host (quelli fuori raggio verranno ribloccati se il gioco li ricontatta)"
	else
		log "Filtro non attivo: sbloccati $(temp_block_count) host"
	fi
	# il flag va messo PRIMA di svuotare l'ipset: un giro del daemon gia' in
	# corso (con la vecchia configurazione) lo vede e non aggiunge nuovi blocchi
	touch "$RELOAD_FLAG"
	# tutti i blocchi vengono rimossi; se il filtro e' attivo verranno rivalutati
	# con le nuove impostazioni, se e' disattivato (o spettatore) restano sbloccati
	ipset flush "$IPSET_NAME" 2>/dev/null
	# anche le misure di latenza: un server scartato per ping alto va rimisurato,
	# altrimenti verrebbe ribloccato subito con la misura vecchia
	rm -f "$HOSTS_DB" "$PING_CACHE" "$LAT_CACHE"
	touch "$HOSTS_DB" "$PING_CACHE" "$LAT_CACHE"
	fw_apply
	flush_flows
	start_daemon
}

do_status() {
	load_config
	echo "Geo-Filter $VERSION"
	if daemon_running; then echo "  Daemon:      attivo (PID $(cat "$PID_FILE"))"; else echo "  Daemon:      fermo"; fi
	echo "  Abilitato:   $CFG_ENABLED   Modalita': $CFG_MODE"
	echo "  Gioco:       $CFG_GAME   Porte: ${CFG_PORTS:--}   Porte server: ${CFG_RPORTS:--}"
	echo "  Servizi mai bloccati: $SERVICE_NETS"
	echo "  Casa:        $CFG_LAT, $CFG_LON   Raggio: $CFG_RADIUS km"
	echo "  Dispositivi: ${CFG_DEVICES:-nessuno}"
	echo "  Ping Assist: $CFG_PING ms   Ping Limit: $CFG_PINGLIMIT ms   Anche TCP: $CFG_TCP"
	echo "  Host bloccati ora: $(block_count)"
	echo "  Pagina web:  $(cat "$TMP_DIR/page" 2>/dev/null)"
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
	echo "Geo-Filter $VERSION check"
	ck_common
	ck_bin iptables "iptables" FAIL "il filtro non puo' bloccare" "the filter cannot block"
	ck_ipt m set
	ck_ipt m multiport
	_s="GFcheck$$"
	if ! find_bin ipset >/dev/null; then
		ck_bin ipset "ipset" FAIL "il filtro non puo' bloccare" "the filter cannot block"
	elif ipset create "$_s" hash:ip timeout 60 2>/dev/null; then
		ipset destroy "$_s" 2>/dev/null
		ck OK "ipset" "hash:ip timeout"
	else
		ck FAIL "ipset" "non crea un set hash:ip con timeout" "cannot create a hash:ip set with timeout"
	fi
	ck_bin curl "curl" FAIL "niente posizione dei server (ip-api.com)" "no server locations (ip-api.com)"
	ck_bin ping "ping" WARN "niente Ping Assist e Ping Limit" "no Ping Assist and Ping Limit"
	ck_bin traceroute "traceroute" WARN "niente ping al salto per i server che non rispondono" "no hop ping for servers that block ping"
	ck_v6 "attivo: il filtro vede e blocca solo le connessioni IPv4" "enabled: the filter sees and blocks IPv4 connections only"
	ck_end
}

case "$1" in
	install)    do_install ;;
	uninstall)  do_uninstall ;;
	startup)    do_startup ;;
	remount)    unmount_ui; rm -f "$TMP_DIR/page"; mount_ui; echo "Pagina aggiornata: ricarica il browser con Ctrl+F5" ;;
	start)      fw_apply; start_daemon ;;
	stop)       stop_daemon; fw_remove ;;
	restart)    do_restart ;;
	firewall)   fw_apply ;;
	# "Sblocca tutti" salva anche le impostazioni: il flag le fa ricaricare al daemon
	# e, messo prima dello svuotamento, evita che un giro in corso riblocchi subito
	flush)      touch "$RELOAD_FLAG"; ipset flush "$IPSET_NAME" 2>/dev/null; fw_apply; flush_flows
	            rm -f "$HOSTS_DB" "$LAT_CACHE"; touch "$HOSTS_DB" "$LAT_CACHE" ;;
	daemon)     run_daemon ;;
	status)     do_status ;;
	check)      do_check ;;
	service_event)
		case "$3" in
			geofilter)      do_restart ;;
			geofilterflush) sh "$SCRIPT_PATH" flush ;;
		esac
		;;
	*)
		echo "Uso: $0 {install|uninstall|start|stop|restart|status|check|flush|remount}"
		exit 1
		;;
esac
