<!DOCTYPE html PUBLIC "-//W3C//DTD XHTML 1.0 Transitional//EN" "http://www.w3.org/TR/xhtml1/DTD/xhtml1-transitional.dtd">
<html xmlns="http://www.w3.org/1999/xhtml">
<head>
<meta http-equiv="X-UA-Compatible" content="IE=Edge"/>
<meta http-equiv="Content-Type" content="text/html; charset=utf-8" />
<meta http-equiv="Pragma" content="no-cache">
<meta http-equiv="Expires" content="-1">
<link rel="shortcut icon" href="images/favicon.png">
<link rel="icon" href="images/favicon.png">
<title>Geo-Filter</title>
<link rel="stylesheet" type="text/css" href="index_style.css">
<link rel="stylesheet" type="text/css" href="form_style.css">
<link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/leaflet/1.9.4/leaflet.min.css">
<!-- Leaflet va caricato PRIMA di state.js: state.js porta RequireJS, che altrimenti intercetta Leaflet -->
<script src="https://cdnjs.cloudflare.com/ajax/libs/leaflet/1.9.4/leaflet.min.js"></script>
<script language="JavaScript" type="text/javascript" src="/js/jquery.js"></script>
<script language="JavaScript" type="text/javascript" src="/js/httpApi.js"></script>
<script language="JavaScript" type="text/javascript" src="/state.js"></script>
<script language="JavaScript" type="text/javascript" src="/general.js"></script>
<script language="JavaScript" type="text/javascript" src="/popup.js"></script>
<script language="JavaScript" type="text/javascript" src="/help.js"></script>
<script language="JavaScript" type="text/javascript" src="/validator.js"></script>
<style>
#gf_map { width: 100%; height: 430px; border-radius: 12px; border: 1px solid var(--line); background: var(--tile); }
.gf-tiles { filter: invert(1) hue-rotate(180deg) brightness(0.85) contrast(0.9) saturate(0.6); }
.gf-bar { display: flex; align-items: center; gap: 10px; margin: 8px 0; flex-wrap: wrap; color: #FFF; }
.gf-bar input[type=range] { flex: 1; min-width: 220px; }
.gf-stat { display: inline-block; padding: 3px 9px; border-radius: 10px; font-weight: bold; background: #2b373b; color: #FFF; }
.gf-on { background: #1f7a3d; } .gf-off { background: #7a1f1f; } .gf-spec { background: #6b5a14; }
.gf-home { font-size: 22px; line-height: 30px; text-align: center; color: #001018; background: #00e1ff;
  border: 2px solid #FFF; border-radius: 50%; box-shadow: 0 0 10px #00e1ff; cursor: move; }
.gf-handle { background: #FFF; border: 3px solid #00e1ff; border-radius: 50%; cursor: ew-resize; box-shadow: 0 0 6px #00e1ff; }
.gf-legend span { display: inline-block; margin-right: 12px; color: var(--ink-2); font-size: 11px; }
.gf-dot { display: inline-block; width: 10px; height: 10px; border-radius: 50%; margin-right: 4px; vertical-align: middle; }
#gf_hosts td, #gf_hosts th { text-align: center; padding: 4px; }
.gf-btn { height: 22px; padding: 0 9px; font: 600 11px inherit; font-family: inherit; cursor: pointer; border-radius: 11px; border: 1px solid var(--ctl); background: var(--surface); color: var(--ink-2); }
.gf-btn:hover { background: var(--ctl-on); color: #fff; }
.gf-btn-allow { border-color: var(--ok); color: var(--ok); } .gf-btn-deny { border-color: var(--bad); color: var(--bad); }
.gf-devices label { display: inline-block; min-width: 220px; margin: 2px 6px 2px 0; color: #FFF; }
.gf-note { color: #FFCC00; font-size: 12px; }
.leaflet-popup-content { font-size: 12px; color: #222; }
.gf-server { font-size: 18px; line-height: 30px; text-align: center; background: #00e1ff; border: 2px solid #FFF;
  border-radius: 6px; box-shadow: 0 0 0 0 rgba(0,225,255,.7); animation: gfPulse 1.6s infinite; }
@keyframes gfPulse { 0% { box-shadow: 0 0 0 0 rgba(0,225,255,.7); } 70% { box-shadow: 0 0 0 14px rgba(0,225,255,0); } 100% { box-shadow: 0 0 0 0 rgba(0,225,255,0); } }
.gf-server-tip { background: #00303a; color: #FFF; border: 1px solid #00e1ff; font-weight: bold; }
.gf-server-tip:before { border-top-color: #00e1ff !important; }
.gf-server-panel { margin: 0 0 8px 0; padding: 7px 10px; background: #2b373b; border-left: 3px solid #00e1ff; border-radius: 4px; color: #FFF; }
textarea.gf-list { width: 98%; height: 46px; font-family: monospace; }
</style>
<style id="ax-skin">
/* Arteria skin: the look of Arteria (https://github.com/IfSugar/arteria), so these pages and Arteria's
   read as one set. Its colours, sizes and control styles come from Arteria's arteria.asp, used under the
   MIT License below. The same block is in geofilter.asp, netmon.asp and gamemode.asp: change all three together.
   On ROG and TUF routers the firmware is black with red or amber, and axTheme() adds th-rog / th-tuf, as Arteria does.

   Arteria - MIT License

   Copyright (c) 2026 Iva Antonova

   Permission is hereby granted, free of charge, to any person obtaining a copy
   of this software and associated documentation files (the "Software"), to deal
   in the Software without restriction, including without limitation the rights
   to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
   copies of the Software, and to permit persons to whom the Software is
   furnished to do so, subject to the following conditions:

   The above copyright notice and this permission notice shall be included in all
   copies or substantial portions of the Software.

   THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
   IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
   FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
   AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
   LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
   OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
   SOFTWARE.
*/
.ax { --surface: #2b3539; --line: #3d4a4f; --axis: #4a585d; --ink: #f0efec; --ink-2: #c3c2b7; --muted: #93a9b1; --accent: #ffcc00;
	--dn: #59c3ff; --up: #ff8a3d; --dnt: #9bdcff; --upt: #ffb27a; --ok: #3ddc97; --bad: #ff9c8a; --warn: #ffcc00;
	--ctl: #6b7b80; --ctl-on: #3a4549; --field: #1f272a; --track: #1a2225; --tile: #1c2427; --bar-line: #7d8c90;
	font-family: system-ui, -apple-system, "Segoe UI", Arial, sans-serif; color: var(--ink); font-size: 12px; }
.ax.th-rog, .ax.th-tuf { --surface: #17181a; --line: #2d2f32; --axis: #3d4043; --muted: #a2a6a9; --ctl: #4c5054; --ctl-on: #2b2d30;
	--field: #101112; --track: #0e0f10; --tile: #101112; --bar-line: #5c6064; }
.ax.th-rog { --accent: #ff3349; }
.ax.th-tuf { --accent: #ffbb28; }
/* title: Arteria's selected tab, on the line under it */
.ax .formfonttitle { display: inline-block; margin: 0; padding: 0 6px 6px; font-size: 15px; font-weight: 600; color: #fff; border-bottom: 2px solid var(--accent); }
.ax .splitLine { margin: -1px 0 12px 0 !important; width: auto !important; height: 1px !important; background: var(--bar-line) !important; border: 0 !important; }
.ax .formfontdesc { color: var(--ink-2); font-size: 12px; line-height: 1.55; margin: 0 0 12px 0; }
/* status: Arteria's pill with a dot */
.ax .gm-bar, .ax .nm-bar, .ax .gf-bar { gap: 8px; margin: 10px 0; color: var(--ink); }
.ax .gm-stat, .ax .nm-stat, .ax .gf-stat { display: inline-flex; align-items: center; gap: 8px; height: 30px; padding: 0 13px; border-radius: 15px;
	border: 1px solid var(--ctl); background: var(--surface); color: var(--ink); font-size: 12px; font-weight: 600; white-space: nowrap; vertical-align: middle; }
.ax .gm-stat:before, .ax .nm-stat:before, .ax .gf-stat:before { content: ""; width: 8px; height: 8px; border-radius: 4px; background: var(--muted); flex: none; }
.ax .gm-ok:before, .ax .nm-ok:before, .ax .gf-on:before { background: var(--ok); animation: axblink 1.6s ease-in-out infinite; }
.ax .gm-bad, .ax .nm-bad, .ax .gf-off { border-color: var(--bad); }
.ax .gm-bad:before, .ax .nm-bad:before, .ax .gf-off:before { background: var(--bad); }
.ax .gm-warn:before, .ax .gf-spec:before { background: var(--warn); }
.ax .gm-idle:before, .ax .nm-game:before { background: var(--dn); }
.ax .nm-game:before { animation: axblink 1.6s ease-in-out infinite; }
@keyframes axblink { 0%, 100% { opacity: 1; } 50% { opacity: .25; } }
@media (prefers-reduced-motion: reduce) { .ax .gm-stat:before, .ax .nm-stat:before, .ax .gf-stat:before { animation: none !important; } }
/* tiles: Arteria's cards, the colour on the number */
.ax .gm-tiles, .ax .nm-tiles { gap: 12px; margin: 12px 0; }
.ax .gm-tile, .ax .nm-tile { background: var(--surface); border: 1px solid var(--line) !important; border-radius: 12px; padding: 12px 14px; min-height: 0; color: var(--ink); }
.ax .gm-tile .l, .ax .nm-tile .l { font-size: 10.5px; line-height: 13px; font-weight: 600; letter-spacing: .08em; text-transform: uppercase; color: var(--muted); }
.ax .gm-tile .v, .ax .nm-tile .v { font-size: 24px; line-height: 28px; font-weight: 700; margin: 6px 0 2px 0; }
.ax .gm-tile .v small, .ax .nm-tile .v small { font-size: 12px; font-weight: 400; color: var(--muted); }
.ax .gm-tile .s, .ax .nm-tile .s { font-size: 10.5px; line-height: 14px; color: var(--muted); }
.ax .gm-g .v, .ax .nm-g .v { color: var(--ok); }
.ax .nm-y .v { color: var(--warn); }
.ax .nm-r .v { color: var(--bad); }
.ax .ax-track { height: 4px; border-radius: 2px; background: var(--track); overflow: hidden; margin: 6px 0 5px 0; }
.ax .ax-track > div { height: 4px; border-radius: 2px; }
.ax .ax-dn { color: var(--dnt); } .ax .ax-up { color: var(--upt); }
.ax table.FormTable_table td.ax-dn { color: var(--dnt) !important; } .ax table.FormTable_table td.ax-up { color: var(--upt) !important; }
.ax .ax-chip { display: inline-flex; align-items: center; gap: 6px; font-weight: 600; white-space: nowrap; }
.ax .ax-chip i { display: inline-block; width: 8px; height: 8px; border-radius: 4px; flex: none; }
/* section titles: Arteria's eyebrow */
.ax .gm-h, .ax .nm-h { margin: 18px 2px 7px 2px; font-size: 10.5px; line-height: 13px; font-weight: 600; letter-spacing: .08em; text-transform: uppercase; color: var(--muted); }
.ax .gm-h .gm-legend, .ax .gm-h .gm-note, .ax .nm-h .nm-note, .ax .nm-h .r { text-transform: none; letter-spacing: 0; }
.ax .gm-legend, .ax .nm-legend { color: var(--muted); font-size: 11px; line-height: 1.5; }
.ax .gm-note, .ax .nm-note, .ax .gf-note { color: var(--warn); font-size: 11.5px; }
.ax .gm-empty, .ax .nm-empty { color: var(--muted); }
/* tables: one card, rows on hairlines */
.ax table.FormTable, .ax table.FormTable_table { border-collapse: separate !important; border-spacing: 0; border: 1px solid var(--line) !important;
	border-radius: 12px; background: var(--surface) !important; overflow: hidden; }
.ax table.FormTable > * > tr > th, .ax table.FormTable > * > tr > td,
.ax table.FormTable_table > * > tr > th, .ax table.FormTable_table > * > tr > td { border: 0 !important; border-top: 1px solid var(--line) !important;
	background: transparent !important; color: var(--ink) !important; font-size: 12px; padding: 8px 10px !important; }
.ax table.FormTable > :first-child > tr:first-child > *, .ax table.FormTable_table > :first-child > tr:first-child > * { border-top: 0 !important; }
.ax table.FormTable_table > * > tr > th, .ax table.FormTable > thead > tr > td, .ax table.FormTable_table > thead > tr > td {
	background: var(--tile) !important; color: var(--muted) !important; font-size: 10.5px; font-weight: 600; letter-spacing: .08em; text-transform: uppercase; }
.ax table.FormTable > tbody > tr > th { color: var(--ink-2) !important; font-weight: 600; text-align: left; vertical-align: top; padding-top: 12px !important; }
.ax table.FormTable_table > tbody > tr:hover > td { background: rgba(255,255,255,.035) !important; }
.ax .gm-scroll { border-radius: 12px; }
.ax .gm-scroll thead th { background: var(--tile) !important; }
.ax .gm-modes label, .ax .gm-prof, .ax .gf-devices label { color: var(--ink); }
/* the firmware paints every span in a FormTable cell yellow on grey (form_style.css): not here */
.ax table.FormTable td span, .ax table.FormTable_table td span:not(.gm-meter):not(.nm-meter):not(.gm-meter > span) { background-color: transparent !important; }
.ax table.FormTable td span:not([class]), .ax table.FormTable_table td span:not([class]), .ax table.FormTable_table td .ax-chip { color: inherit; }
.ax .gm-modes label small, .ax .gm-prof small { color: var(--muted); }
/* fields and buttons: Arteria's controls */
.ax input[type=text], .ax textarea, .ax select.input_option { background: var(--field) !important; background-image: none !important; border: 1px solid var(--ctl) !important;
	border-radius: 6px !important; color: var(--ink) !important; font-family: inherit; font-size: 12px; height: 28px; padding: 0 8px; box-shadow: none !important; }
.ax textarea { height: 52px; padding: 6px 8px; font-family: ui-monospace, Consolas, monospace; font-size: 11px; }
.ax select.input_option { padding: 0 4px; }
.ax option { background: var(--field); color: var(--ink); }
.ax input[type=text]:focus, .ax textarea:focus, .ax select.input_option:focus { outline: none; border-color: var(--dn) !important; box-shadow: 0 0 0 2px rgba(89,195,255,.25) !important; }
.ax input[type=checkbox], .ax input[type=radio], .ax input[type=range] { accent-color: var(--accent); }
.ax .button_gen { height: 34px; min-width: 0; margin: 0; padding: 0 16px; border-radius: 17px !important; border: 1px solid var(--ctl) !important;
	background: var(--surface) !important; color: var(--ink) !important; font: 600 12px system-ui, -apple-system, "Segoe UI", Arial, sans-serif;
	box-shadow: none !important; text-shadow: none !important; cursor: pointer; vertical-align: middle; }
.ax .button_gen:hover { background: var(--ctl-on) !important; color: #fff !important; }
.ax .button_gen:focus-visible { outline: 2px solid var(--accent); outline-offset: 2px; }
.ax .apply_gen { display: flex; justify-content: center; gap: 10px; margin: 14px 0 8px 0; background: transparent !important; border: 0 !important; height: auto; }
.ax .apply_gen .button_gen:first-child { border-color: var(--accent) !important; color: #fff !important; }
/* boxes with advice or a warning */
.ax .gm-advice, .ax .nm-advice, .ax .gf-server-panel { background: var(--surface); border: 1px solid var(--line) !important; border-radius: 12px;
	padding: 10px 14px; margin: 10px 0; color: var(--ink); line-height: 1.55; }
.ax .gm-alert { border-color: var(--bad) !important; }
/* the credit line at the bottom of the page (Arteria's MIT License) */
.ax .ax-credit { margin: 14px 0 2px 0; padding-top: 8px; border-top: 1px solid var(--line); color: var(--muted); font-size: 11px; text-align: right; }
.ax .ax-credit a { color: var(--muted); text-decoration: underline; }
.ax .ax-credit a:hover { color: var(--ink-2); }
</style>
<script>
var custom_settings = <% get_custom_settings(); %>;
/* Lingua: italiano se l'interfaccia del router e' in italiano, altrimenti inglese.
   T(it, en) sceglie il testo; i testi fissi della pagina hanno l'attributo data-en
   (data-en-ph per i placeholder), applicato da translatePage(). */
var GF_EN = "<% nvram_get("preferred_lang"); %>".toUpperCase() !== "IT";
function T(it, en) { return GF_EN ? en : it; }
function translatePage() {
	if (!GF_EN) return;
	document.documentElement.lang = "en";
	var e = document.querySelectorAll("[data-en]"), i;
	for (i = 0; i < e.length; i++) {
		if (e[i].tagName === "INPUT") e[i].value = e[i].getAttribute("data-en");
		else e[i].innerHTML = e[i].getAttribute("data-en");
	}
	e = document.querySelectorAll("[data-en-ph]");
	for (i = 0; i < e.length; i++) e[i].placeholder = e[i].getAttribute("data-en-ph");
}
var GF_STATUS_URL = "user/geofilter/status.js";
var GF_COLORS = { service: "#00e1ff", inside: "#2ecc71", assist: "#1abc9c", allowlist: "#3498db", outside: "#e67e22",
                  blocked: "#e74c3c", pinglimit: "#ff4fa3", denylist: "#9b59b6", pending: "#f1c40f", unknown: "#95a5a6" };
var GF_LABELS = { service: T("Servizio gioco", "Game service"), inside: T("Nel raggio", "In range"), assist: "Ping Assist",
                  allowlist: T("Consentito", "Allowed"), outside: T("Fuori raggio", "Out of range"), blocked: T("Bloccato", "Blocked"),
                  pinglimit: T("Ping troppo alto", "Ping too high"), denylist: T("Negato", "Denied"),
                  pending: T("In analisi", "Checking"), unknown: T("Sconosciuto", "Unknown") };

/* Profili gioco: stessi giochi del Game Mode, senza le porte dei servizi di piattaforma.
   Le porte valide sono in geofilter.sh (game_ports / game_rports): se cambiano, aggiornare
   anche i testi qui sotto. L'ordine qui e' quello del menu a tendina.
   I servizi online (SERVICE_NETS in geofilter.sh) valgono per tutti i profili. */
var GF_SVC_INFO = T("I servizi online Activision/Demonware (185.34.106.0/23) non vengono mai bloccati.",
	"Activision/Demonware online services (185.34.106.0/23) are never blocked.");
var GF_SRV = T("Login, chat e download non vengono toccati.", "Login, chat and downloads are not affected.");
/* wide: intervallo ampio, che puo' comprendere anche app non di gioco */
var GF_WIDE = T(" Attenzione: l'intervallo e' ampio, anche altre app UDP del dispositivo che usano queste porte " +
	"(es. Zoom 8801-8810) possono essere bloccate se il loro server e' fuori raggio.",
	" Note: this is a wide range, so other UDP apps on the device using these ports " +
	"(e.g. Zoom 8801-8810) can be blocked if their server is out of range.");
function gfSrv(ports, wide) { return T("Porte UDP dei server di gioco: ", "Game server UDP ports: ") + ports + ". " + GF_SRV + (wide ? GF_WIDE : ""); }
var GF_GAMES = {
	cod: { name: "Call of Duty / Warzone", svc: true,
	       info: T("Porte UDP 3074-3079 (partite, lobby e server di gioco). ", "UDP ports 3074-3079 (matches, lobbies and game servers). ") + GF_SRV },
	fortnite:  { name: "Fortnite", info: gfSrv("9000-9100") },
	valorant:  { name: "Valorant", info: gfSrv("7000-8000, 8180-8181", true) },
	apex:      { name: "Apex Legends", info: gfSrv("37000-40000") },
	eafc:      { name: "EA Sports FC / Battlefield", info: gfSrv("3659, 9000-9999", true) },
	rocket:    { name: "Rocket League", info: gfSrv("7000-9000", true) },
	overwatch: { name: "Overwatch", info: gfSrv("26400-27000") },
	steam:     { name: "CS2 / Dota 2 / Steam",
	             info: gfSrv(T("27031-27200 (anche i relay Steam Datagram Relay; 27015-27030 escluse: servono al client Steam)",
	                           "27031-27200 (Steam Datagram Relay included; 27015-27030 excluded: used by the Steam client)")) },
	psn:       { name: "PlayStation Network",
	             info: T("Porta UDP 3658 (server). Le porte 3478-3479 (test NAT di Sony) non vengono filtrate. ",
	                     "UDP port 3658 (servers). Ports 3478-3479 (Sony NAT test) are not filtered. ") + GF_SRV },
	xbox:      { name: "Xbox Live",
	             info: T("Porta UDP 3074 (giocatori e server). La porta 3544 (Teredo di Xbox Live) non viene filtrata. ",
	                     "UDP port 3074 (players and servers). Port 3544 (Xbox Live Teredo) is not filtered. ") + GF_SRV },
	all: { name: T("Tutti i giochi (tutto il traffico UDP)", "All games (all UDP traffic)"), svc: true,
	       info: T("Filtra tutto il traffico UDP del dispositivo: anche chat vocali e app video possono essere bloccate.",
	               "Filters all UDP traffic of the device: voice chat and video apps can be blocked too.") },
	custom: { name: T("Personalizzato (porte)", "Custom (ports)"), svc: true,
	       info: T("Inserisci le porte UDP del gioco: singole o intervalli separati da virgola (max 15, un intervallo conta 2).",
	               "Enter the game's UDP ports: single ports or ranges separated by commas (max 15, a range counts as 2).") }
};

var cfg, map, homeMarker, radiusCircle, radiusHandle, hostLayer, lastStatus = null, mapFitted = false;

function gs(k, d) { var v = custom_settings["geofilter_" + k]; return (v === undefined || v === "") ? d : String(v); }
function splitList(s) { return String(s || "").split(/[\s,;]+/).filter(function (x) { return /^(\d{1,3}\.){3}\d{1,3}$/.test(x); }); }
function esc(s) { return String(s).replace(/[&<>"']/g, function (c) { return "&#" + c.charCodeAt(0) + ";"; }); }
function intField(id) { return parseInt(document.getElementById(id).value, 10) || 0; }
/* "Citta (CC)" e "85 ms" / "n/d" di una riga host */
function placeText(h) { return esc(h[5].replace(/_/g, " ")) + " (" + esc(h[4]) + ")"; }
function pingText(h) { return h[8] === "-" ? T("n/d", "n/a") : esc(h[8]) + " ms"; }
function uniq(a) { return a.filter(function (x, i) { return a.indexOf(x) === i; }); }

function loadConfig() {
	cfg = {
		enabled: gs("enabled", "0") === "1",
		mode: gs("mode", "filter"),
		lat: parseFloat(gs("lat", "45.4642")),
		lon: parseFloat(gs("lon", "9.1900")),
		radius: parseInt(gs("radius", "1500"), 10),
		devices: splitList(gs("devices", "")),
		ping: parseInt(gs("ping", "0"), 10),
		pinglimit: parseInt(gs("pinglimit", "0"), 10),
		tcp: gs("tcp", "0") === "1",
		game: Object.prototype.hasOwnProperty.call(GF_GAMES, gs("game", "cod")) ? gs("game", "cod") : "cod",
		ports: gs("ports", ""),
		allow: splitList(gs("allow", "")),
		deny: splitList(gs("deny", ""))
	};
	if (isNaN(cfg.lat)) cfg.lat = 45.4642;
	if (isNaN(cfg.lon)) cfg.lon = 9.19;
	if (isNaN(cfg.radius)) cfg.radius = 1500;
	if (isNaN(cfg.ping)) cfg.ping = 0;
	if (isNaN(cfg.pinglimit)) cfg.pinglimit = 0;
}

/* punto a distanza d (km) e direzione brg (gradi) da lat/lon */
function destPoint(lat, lon, d, brg) {
	var R = 6371, r = Math.PI / 180, dr = d / R, b = brg * r, p1 = lat * r, l1 = lon * r;
	var p2 = Math.asin(Math.sin(p1) * Math.cos(dr) + Math.cos(p1) * Math.sin(dr) * Math.cos(b));
	var l2 = l1 + Math.atan2(Math.sin(b) * Math.sin(dr) * Math.cos(p1), Math.cos(dr) - Math.sin(p1) * Math.sin(p2));
	return L.latLng(p2 / r, ((l2 / r + 540) % 360) - 180);
}

function initMap() {
	if (typeof L === "undefined") {
		document.getElementById("gf_map").innerHTML =
			"<div style='padding:40px;color:#fff;text-align:center'>" + T("Impossibile caricare la mappa (Leaflet). " +
			"Il browser deve avere accesso a Internet.", "Unable to load the map (Leaflet). The browser needs Internet access.") + "</div>";
		return;
	}
	map = L.map("gf_map", { worldCopyJump: true, minZoom: 2, maxZoom: 12 }).setView([cfg.lat, cfg.lon], 4);
	L.tileLayer("https://tile.openstreetmap.org/{z}/{x}/{y}.png", {
		attribution: "&copy; OpenStreetMap contributors", maxZoom: 12, className: "gf-tiles"
	}).addTo(map);

	radiusCircle = L.circle([cfg.lat, cfg.lon], { radius: cfg.radius * 1000, color: "#00e1ff", weight: 2,
		fillColor: "#00e1ff", fillOpacity: 0.10 }).addTo(map);
	hostLayer = L.layerGroup().addTo(map);

	homeMarker = L.marker([cfg.lat, cfg.lon], { draggable: true, zIndexOffset: 1000,
		icon: L.divIcon({ className: "gf-home", html: "&#8962;", iconSize: [30, 30], iconAnchor: [15, 15] }),
		title: T("Casa - trascinami", "Home - drag me") }).addTo(map);
	radiusHandle = L.marker(destPoint(cfg.lat, cfg.lon, cfg.radius, 90), { draggable: true, zIndexOffset: 900,
		icon: L.divIcon({ className: "gf-handle", iconSize: [16, 16], iconAnchor: [8, 8] }),
		title: T("Trascina per cambiare il raggio", "Drag to change the radius") }).addTo(map);

	homeMarker.on("drag", function (e) { setHome(e.latlng.lat, e.latlng.lng, false); });
	homeMarker.on("dragend", function () { map.panTo(homeMarker.getLatLng()); });
	radiusHandle.on("drag", function (e) {
		setRadius(Math.round(homeMarker.getLatLng().distanceTo(e.latlng) / 1000), false);
	});
	radiusHandle.on("dragend", function () { setRadius(cfg.radius, true); });
	map.on("click", function (e) { setHome(e.latlng.lat, e.latlng.lng, true); });
	fitRadius();
}

function fitRadius() { if (map && radiusCircle) map.fitBounds(radiusCircle.getBounds(), { padding: [20, 20] }); }

function setHome(lat, lon, moveMarker) {
	lon = ((lon + 540) % 360) - 180;
	cfg.lat = Math.round(lat * 10000) / 10000;
	cfg.lon = Math.round(lon * 10000) / 10000;
	if (map) {
		if (moveMarker) homeMarker.setLatLng([cfg.lat, cfg.lon]);
		radiusCircle.setLatLng([cfg.lat, cfg.lon]);
		radiusHandle.setLatLng(destPoint(cfg.lat, cfg.lon, cfg.radius, 90));
	}
	document.getElementById("gf_lat").value = cfg.lat;
	document.getElementById("gf_lon").value = cfg.lon;
	markDirty();
	if (lastStatus) renderHosts(lastStatus);
}

function setRadius(km, moveHandle) {
	km = Math.max(50, Math.min(20000, parseInt(km, 10) || 50));
	cfg.radius = km;
	if (map) {
		radiusCircle.setRadius(km * 1000);
		if (moveHandle) radiusHandle.setLatLng(destPoint(cfg.lat, cfg.lon, km, 90));
	}
	document.getElementById("gf_radius_range").value = Math.min(km, 10000);
	document.getElementById("gf_radius").value = km;
	markDirty();
	if (lastStatus) renderHosts(lastStatus);
}

function markDirty() { document.getElementById("gf_dirty").style.display = ""; }

function searchPlace() {
	var q = document.getElementById("gf_search").value.trim();
	if (!q) return;
	fetch("https://nominatim.openstreetmap.org/search?format=json&limit=1&q=" + encodeURIComponent(q))
		.then(function (r) { return r.json(); })
		.then(function (j) {
			if (!j.length) { alert(T("Localita' non trovata", "Place not found")); return; }
			setHome(parseFloat(j[0].lat), parseFloat(j[0].lon), true);
			fitRadius();
		})
		.catch(function () { alert(T("Ricerca non disponibile", "Search not available")); });
}

/* ------------------------------ stato dal router ------------------------------ */
function loadStatus() {
	var s = document.createElement("script");
	s.src = GF_STATUS_URL + "?_=" + Date.now();
	s.onload = function () { s.parentNode.removeChild(s); if (window.gf_status) render(window.gf_status); };
	s.onerror = function () {
		s.parentNode.removeChild(s);
		document.getElementById("gf_daemon").innerHTML = "<span class='gf-stat gf-off'>" + T("Daemon non attivo", "Daemon not running") + "</span>";
	};
	document.head.appendChild(s);
}

function haversine(a1, o1, a2, o2) {
	var r = Math.PI / 180, dl = (a2 - a1) * r, dn = (o2 - o1) * r;
	var h = Math.pow(Math.sin(dl / 2), 2) + Math.cos(a1 * r) * Math.cos(a2 * r) * Math.pow(Math.sin(dn / 2), 2);
	return 2 * 6371 * Math.atan2(Math.sqrt(h), Math.sqrt(1 - h));
}

function render(st) {
	lastStatus = st;
	var age = Math.round(Date.now() / 1000 - st.time);
	var daemon = (age < 30) ? "<span class='gf-stat gf-on'>" + T("Daemon attivo", "Daemon running") + "</span>"
		: "<span class='gf-stat gf-off'>" + T("Daemon fermo da " + age + "s", "Daemon stopped for " + age + "s") + "</span>";
	document.getElementById("gf_daemon").innerHTML = daemon + " &nbsp;<span class='gf-stat'>" + T("Host bloccati: ", "Blocked hosts: ") +
		st.blocked + "</span> &nbsp;<span class='gf-stat'>v" + esc(st.ver) + "</span>";
	renderDevices(st.devices || []);
	renderHosts(st);
}

var GF_KINDS = { service: T("Servizi online", "Online services"), match: T("Server partita", "Match server"), server: "Server",
                 peer: T("Giocatore", "Player"), host: "Host" };
var GF_TABLE_ROWS = 10;

/* server della partita: scelto dal router (traffico continuo + piu' byte), visto negli ultimi 15 s */
function currentServers(hosts) {
	var m = hosts.filter(function (h) { return h[10] === "match" && h[9] < 15 && h[6] !== null; });
	m.sort(function (a, b) { return a[9] - b[9]; });
	return m.slice(0, 1);
}

function renderServerPanel(servers, hosts) {
	var el = document.getElementById("gf_server");
	if (!servers.length) {
		/* Ping Limit: server appena scartato perche' risponde troppo lentamente */
		var drop = hosts.filter(function (h) { return h[1] === "pinglimit" && h[9] < 15 && h[10] !== "peer"; })[0];
		el.innerHTML = drop
			? "&#9940; <b>" + T("Server scartato per ping alto:", "Server dropped for high ping:") + "</b> " + placeText(drop) + " &middot; ping " +
			  pingText(drop) + " &gt; " + cfg.pinglimit + " ms &middot; <span style='color:var(--muted)'>" +
			  T("il gioco cerchera' un'altra partita", "the game will look for another match") + "</span>"
			: "<span style='color:var(--muted)'>&#127918; " + T("Nessuna partita in corso", "No match in progress") + "</span>";
		return;
	}
	el.innerHTML = servers.map(function (h) {
		var d = Math.round(haversine(cfg.lat, cfg.lon, h[6], h[7]));
		return "&#127918; <b>" + T("Server della partita:", "Match server:") + "</b> " + placeText(h) + " &middot; " +
			d + " km &middot; ping " + pingText(h) +
			(h[1] === "pinglimit" ? " <b style='color:" + GF_COLORS.pinglimit + "'>" + T("(oltre il Ping Limit)", "(over the Ping Limit)") + "</b>" : "") +
			(h[12] ? " &middot; " + T("traffico ", "traffic ") + (Math.round(h[12] * 8 / 100) / 10) + " kbit/s" : "") +
			" &middot; <span style='color:var(--muted)'>" + esc(h[0]) + ":" + esc(h[11]) + "</span>";
	}).join("<br>");
}

function renderHosts(st) {
	var rows = [], hosts = (st.hosts || []).slice();
	hosts.sort(function (a, b) { return a[9] - b[9]; });
	if (hostLayer) hostLayer.clearLayers();
	var servers = currentServers(hosts);
	renderServerPanel(servers, hosts);
	if (hostLayer) servers.forEach(function (h) {
		/* linea casa -> server e indicatore evidenziato */
		hostLayer.addLayer(L.polyline([[cfg.lat, cfg.lon], [h[6], h[7]]],
			{ color: "#00e1ff", weight: 2, dashArray: "6 6", opacity: 0.9, interactive: false }));
		hostLayer.addLayer(L.marker([h[6], h[7]], { zIndexOffset: 800, interactive: false,
			icon: L.divIcon({ className: "gf-server", html: "&#127918;", iconSize: [30, 30], iconAnchor: [15, 15] })
		}).bindTooltip("Server: " + esc(h[5].replace(/_/g, " ")) + (h[8] === "-" ? "" : " · " + esc(h[8]) + " ms"),
			{ permanent: true, direction: "top", offset: [0, -16], className: "gf-server-tip" }));
	});
	hosts.forEach(function (h) {
		var ip = h[0], state = h[1], dist = h[2], dev = h[3], cc = h[4], city = h[5], lat = h[6], lon = h[7], rtt = h[8], age = h[9];
		var kind = GF_KINDS[h[10]] || "Host", rport = h[11] || "";
		/* anteprima: se il raggio e' stato cambiato ma non applicato, mostra lo stato previsto */
		var preview = "";
		if (lat !== null && ["inside", "outside", "blocked"].indexOf(state) >= 0) {
			var nd = Math.round(haversine(cfg.lat, cfg.lon, lat, lon));
			var nin = nd <= cfg.radius;
			if (nin && state !== "inside") preview = " &rarr; " + T("entrera'", "will enter");
			if (!nin && state === "inside") preview = " &rarr; " + T("uscira'", "will leave");
			dist = nd;
		}
		var color = GF_COLORS[state] || "#999";
		if (hostLayer && lat !== null) {
			var m = L.circleMarker([lat, lon], { radius: 7, color: "#FFF", weight: 1, fillColor: color, fillOpacity: 0.95 });
			m.bindPopup("<b>" + esc(ip) + "</b><br>" + esc(city.replace(/_/g, " ")) + " (" + esc(cc) + ")<br>" +
				T("Distanza: ", "Distance: ") + (dist >= 0 ? dist + " km" : "?") + "<br>Ping: " + pingText(h) +
				"<br>" + T("Stato: ", "Status: ") + "<b style='color:" + color + "'>" + (GF_LABELS[state] || state) + "</b>" + preview + "<br>" +
				T("Tipo: ", "Type: ") + kind + " (" + T("porta ", "port ") + esc(rport) + ")<br>" + T("Dispositivo: ", "Device: ") + esc(dev) +
				"<br><br>" + actionButtons(ip));
			hostLayer.addLayer(m);
		}
		/* tabella: solo le connessioni piu' recenti (il CSV le contiene tutte) */
		if (rows.length < GF_TABLE_ROWS) rows.push("<tr><td><span class='gf-dot' style='background:" + color + "'></span>" + (GF_LABELS[state] || state) +
			preview + "</td><td>" + kind + "</td><td>" + esc(ip) + "</td><td>" + esc(city.replace(/_/g, " ")) + " " + esc(cc) + "</td><td>" +
			(dist >= 0 ? dist + " km" : "?") + "</td><td>" + (rtt === "-" ? "-" : esc(rtt) + " ms") + "</td><td>" +
			esc(dev) + "</td><td>" + (age < 10 ? T("ora", "now") : T(age + "s fa", age + "s ago")) + "</td><td>" + actionButtons(ip) + "</td></tr>");
	});
	if (hosts.length > GF_TABLE_ROWS)
		rows.push("<tr><td colspan='9' style='color:var(--muted)'>" + T("Mostrate le ultime " + GF_TABLE_ROWS + " di " + hosts.length +
			" connessioni degli ultimi 10 minuti. Usa \"Scarica CSV\" per l'elenco completo.",
			"Showing the last " + GF_TABLE_ROWS + " of " + hosts.length +
			" connections from the last 10 minutes. Use \"Download CSV\" for the full list.") + "</td></tr>");
	document.getElementById("gf_hosts_body").innerHTML = rows.length ? rows.join("") :
		"<tr><td colspan='9' style='color:var(--muted)'>" + T("Nessuna connessione rilevata. Avvia una partita sulla console.",
		"No connections detected. Start a match on the console.") + "</td></tr>";
}

/* ------------------------------ esportazione CSV ------------------------------ */
function downloadCSV() {
	var hosts = (lastStatus && lastStatus.hosts) || [];
	if (!hosts.length) { alert(T("Nessuna connessione da esportare", "No connections to export")); return; }
	var now = Date.now();
	/* separatore ";" per Excel in italiano, "," per Excel in inglese */
	var sep = T(";", ",");
	function cell(v) { v = (v === null || v === undefined) ? "" : String(v); return /[";,\n]/.test(v) ? '"' + v.replace(/"/g, '""') + '"' : v; }
	function ts(ms) { var d = new Date(ms), p = function (n) { return (n < 10 ? "0" : "") + n; };
		return d.getFullYear() + "-" + p(d.getMonth() + 1) + "-" + p(d.getDate()) + " " + p(d.getHours()) + ":" + p(d.getMinutes()) + ":" + p(d.getSeconds()); }
	var lines = [(GF_EN
		? ["Last seen", "Status", "Type", "IP", "Remote port", "City", "Country", "Latitude", "Longitude", "Distance km", "Ping ms", "Device"]
		: ["Ultimo contatto", "Stato", "Tipo", "IP", "Porta remota", "Citta", "Paese", "Latitudine", "Longitudine",
		   "Distanza km", "Ping ms", "Dispositivo"]).join(sep)];
	hosts.forEach(function (h) {
		var dist = (h[6] !== null) ? Math.round(haversine(cfg.lat, cfg.lon, h[6], h[7])) : "";
		lines.push([ts(now - h[9] * 1000), GF_LABELS[h[1]] || h[1], GF_KINDS[h[10]] || "Host", h[0], h[11],
			h[5].replace(/_/g, " "), h[4], h[6], h[7], dist, h[8] === "-" ? "" : h[8], h[3]].map(cell).join(sep));
	});
	/* BOM: Excel riconosce l'UTF-8 (lettere accentate) */
	var blob = new Blob(["﻿" + lines.join("\r\n")], { type: "text/csv;charset=utf-8" });
	var a = document.createElement("a");
	a.href = URL.createObjectURL(blob);
	a.download = T("geofilter_connessioni_", "geofilter_connections_") + ts(now).replace(/[: ]/g, "-") + ".csv";
	document.body.appendChild(a); a.click(); document.body.removeChild(a);
	setTimeout(function () { URL.revokeObjectURL(a.href); }, 1000);
}

/* ------------------------------ autolocalizzazione ------------------------------ */
function autoLocate() {
	var btn = document.getElementById("gf_locate_btn");
	function done() { btn.disabled = false; btn.value = T("Autolocalizza", "Locate me"); }
	function useWan() {
		var w = lastStatus && lastStatus.wan;
		if (w && typeof w.lat === "number") {
			setHome(w.lat, w.lon, true); fitRadius(); done();
			document.getElementById("gf_locate_info").innerHTML = T("Posizione stimata dalla connessione Internet: ",
				"Position estimated from the Internet connection: ") +
				esc(String(w.city).replace(/_/g, " ")) + " (" + esc(w.cc) + "). " + T("Trascina la casa per correggerla.", "Drag the home to correct it.");
			return;
		}
		/* ultimo tentativo direttamente dal browser */
		fetch("http://ip-api.com/json/?fields=status,lat,lon,city,countryCode").then(function (r) { return r.json(); })
			.then(function (j) {
				if (j.status !== "success") throw 0;
				setHome(j.lat, j.lon, true); fitRadius();
				document.getElementById("gf_locate_info").innerHTML = T("Posizione stimata: ", "Estimated position: ") + esc(j.city) + " (" + esc(j.countryCode) + ")";
			})
			.catch(function () { alert(T("Posizione non disponibile. Usa la ricerca o clicca sulla mappa.", "Position not available. Use the search or click on the map.")); })
			.then(done);
	}
	btn.disabled = true; btn.value = T("Ricerca...", "Locating...");
	/* il GPS/Wi-Fi del browser funziona solo su HTTPS */
	if (window.isSecureContext && navigator.geolocation) {
		navigator.geolocation.getCurrentPosition(function (p) {
			setHome(p.coords.latitude, p.coords.longitude, true); fitRadius(); done();
			document.getElementById("gf_locate_info").innerHTML = T("Posizione rilevata dal dispositivo (precisione ~",
				"Position from this device (accuracy ~") + Math.round(p.coords.accuracy) + " m)";
		}, useWan, { enableHighAccuracy: true, timeout: 10000 });
	} else useWan();
}

function actionButtons(ip) {
	var e = esc(ip), h = "";
	if (cfg.allow.indexOf(ip) < 0) h += "<button type='button' class='gf-btn gf-btn-allow' onclick=\"gfList('allow','" + e + "')\">" + T("Consenti", "Allow") + "</button> ";
	if (cfg.deny.indexOf(ip) < 0) h += "<button type='button' class='gf-btn gf-btn-deny' onclick=\"gfList('deny','" + e + "')\">" + T("Nega", "Deny") + "</button> ";
	if (cfg.allow.indexOf(ip) >= 0 || cfg.deny.indexOf(ip) >= 0)
		h += "<button type='button' class='gf-btn gf-btn-clear' onclick=\"gfList('clear','" + e + "')\">" + T("Rimuovi", "Remove") + "</button>";
	return h;
}

function gfList(which, ip) {
	cfg.allow = cfg.allow.filter(function (x) { return x !== ip; });
	cfg.deny = cfg.deny.filter(function (x) { return x !== ip; });
	if (which === "allow") cfg.allow.push(ip);
	if (which === "deny") cfg.deny.push(ip);
	document.getElementById("gf_allow").value = cfg.allow.join(", ");
	document.getElementById("gf_deny").value = cfg.deny.join(", ");
	applySettings();
}

var knownDevices = {};
function renderDevices(list) {
	var changed = false;
	list.forEach(function (d) { if (!knownDevices[d[0]] || knownDevices[d[0]].name !== d[2]) { knownDevices[d[0]] = { mac: d[1], name: d[2] }; changed = true; } });
	cfg.devices.forEach(function (ip) { if (!knownDevices[ip]) { knownDevices[ip] = { mac: "", name: T("(manuale)", "(manual)") }; changed = true; } });
	if (!changed && document.getElementById("gf_devices").childNodes.length) return;
	var ips = Object.keys(knownDevices).sort(function (a, b) {
		var pa = a.split(".").map(Number), pb = b.split(".").map(Number);
		for (var i = 0; i < 4; i++) if (pa[i] !== pb[i]) return pa[i] - pb[i];
		return 0;
	});
	document.getElementById("gf_devices").innerHTML = ips.map(function (ip) {
		var d = knownDevices[ip];
		return "<label><input type='checkbox' class='gf-devchk' value='" + esc(ip) + "'" +
			(cfg.devices.indexOf(ip) >= 0 ? " checked" : "") + " onchange='gfDevChange()'> " +
			esc(d.name === "*" ? T("Sconosciuto", "Unknown") : d.name) + " <span style='color:var(--muted)'>" + esc(ip) + "</span></label>";
	}).join("");
}

function gfDevChange() {
	cfg.devices = [];
	var c = document.querySelectorAll(".gf-devchk");
	for (var i = 0; i < c.length; i++) if (c[i].checked) cfg.devices.push(c[i].value);
	markDirty();
}

function addManualDevice() {
	var ip = document.getElementById("gf_newdev").value.trim();
	if (!/^(\d{1,3}\.){3}\d{1,3}$/.test(ip)) { alert(T("Indirizzo IP non valido", "Invalid IP address")); return; }
	if (cfg.devices.indexOf(ip) < 0) cfg.devices.push(ip);
	knownDevices[ip] = knownDevices[ip] || { mac: "", name: T("(manuale)", "(manual)") };
	document.getElementById("gf_devices").innerHTML = "";
	renderDevices([]);
	document.getElementById("gf_newdev").value = "";
	markDirty();
}

/* ------------------------------ salvataggio ------------------------------ */
function applySettings(actionScript) {
	var lat = parseFloat(document.getElementById("gf_lat").value);
	var lon = parseFloat(document.getElementById("gf_lon").value);
	var rad = parseInt(document.getElementById("gf_radius").value, 10);
	var ping = intField("gf_ping");
	if (isNaN(lat) || lat < -90 || lat > 90 || isNaN(lon) || lon < -180 || lon > 180) { alert(T("Coordinate non valide", "Invalid coordinates")); return false; }
	if (isNaN(rad) || rad < 50 || rad > 20000) { alert(T("Il raggio deve essere tra 50 e 20000 km", "The radius must be between 50 and 20000 km")); return false; }
	if (ping < 0 || ping > 500) { alert(T("Ping Assist deve essere tra 0 e 500 ms", "Ping Assist must be between 0 and 500 ms")); return false; }
	var plim = intField("gf_pinglimit");
	if (plim !== 0 && (plim < 10 || plim > 500)) { alert(T("Ping Limit deve essere 0 (spento) oppure tra 10 e 500 ms", "Ping Limit must be 0 (off) or between 10 and 500 ms")); return false; }
	var game = document.getElementById("gf_game").value;
	var ports = document.getElementById("gf_ports").value.replace(/\s+/g, "").replace(/:/g, "-");
	if (game === "custom") {
		var perr = validatePorts(ports);
		if (perr) { alert(perr); return false; }
	}
	cfg.allow = uniq(splitList(document.getElementById("gf_allow").value));
	cfg.deny = uniq(splitList(document.getElementById("gf_deny").value)).filter(function (x) { return cfg.allow.indexOf(x) < 0; });
	if (!cfg.devices.length && document.getElementById("gf_enable").checked) {
		if (!confirm(T("Nessun dispositivo selezionato: il filtro non bloccherà nulla. Continuare?", "No device selected: the filter will not block anything. Continue?"))) return false;
	}
	custom_settings.geofilter_enabled = document.getElementById("gf_enable").checked ? "1" : "0";
	custom_settings.geofilter_mode = document.getElementById("gf_mode").value;
	custom_settings.geofilter_lat = String(lat);
	custom_settings.geofilter_lon = String(lon);
	custom_settings.geofilter_radius = String(rad);
	custom_settings.geofilter_ping = String(ping);
	custom_settings.geofilter_pinglimit = String(plim);
	custom_settings.geofilter_tcp = document.getElementById("gf_tcp").checked ? "1" : "0";
	custom_settings.geofilter_game = game;
	custom_settings.geofilter_ports = ports;
	custom_settings.geofilter_devices = cfg.devices.join(",");
	custom_settings.geofilter_allow = cfg.allow.join(",");
	custom_settings.geofilter_deny = cfg.deny.join(",");
	if (JSON.stringify(custom_settings).length > 7900) { alert(T("Liste troppo lunghe", "Lists too long")); return false; }
	submitSettings(actionScript);
	return true;
}

function submitSettings(actionScript) {
	document.getElementById("amng_custom").value = JSON.stringify(custom_settings);
	document.form.action_script.value = actionScript || "restart_geofilter";
	document.form.current_page.value = window.location.pathname.substring(1);
	document.form.next_page.value = window.location.pathname.substring(1);
	if (typeof showLoading === "function") showLoading();
	document.form.submit();
}

function validatePorts(p) {
	if (!/^\d+(-\d+)?(,\d+(-\d+)?)*$/.test(p)) return T("Porte non valide. Esempio: 3074-3079,9000", "Invalid ports. Example: 3074-3079,9000");
	var parts = p.split(","), slots = 0;
	for (var i = 0; i < parts.length; i++) {
		var ab = parts[i].split("-").map(Number);
		if (ab.some(function (x) { return x < 1 || x > 65535; })) return T("Le porte devono essere tra 1 e 65535", "Ports must be between 1 and 65535");
		if (ab.length === 2 && ab[0] >= ab[1]) return T("Intervallo non valido: ", "Invalid range: ") + parts[i];
		slots += ab.length;
	}
	if (slots > 15) return T("Troppe porte: massimo 15 (un intervallo conta 2)", "Too many ports: max 15 (a range counts as 2)");
	return "";
}

function updateGameUI() {
	var g = document.getElementById("gf_game").value;
	/* l'esenzione Demonware riguarda Call of Duty: la si cita solo dove puo' servire */
	document.getElementById("gf_game_info").innerHTML = GF_GAMES[g].info + (GF_GAMES[g].svc ? " " + GF_SVC_INFO : "");
	document.getElementById("gf_ports_row").style.display = (g === "custom") ? "" : "none";
	document.getElementById("gf_tcp_row").style.display = (g === "all") ? "" : "none";
	updateModeBadge();
}

/* Spegnere una funzione la applica subito: il riavvio (restart_geofilter) svuota
   l'intera lista dei bloccati, quindi tutti i server vengono sbloccati.
   Se c'erano altre modifiche non applicate si salvano insieme (applySettings);
   se non sono valide si salva comunque lo spegnimento, da solo: un errore in un
   altro campo non deve impedire di spegnere. */
function isDirty() { return document.getElementById("gf_dirty").style.display !== "none"; }

function switchOffNow(key, hadEdits) {
	if (hadEdits && applySettings()) return;
	custom_settings["geofilter_" + key] = "0";
	submitSettings();
}

function toggleEnable(chk) {
	var hadEdits = isDirty();
	updateModeBadge();
	markDirty();
	if (!chk.checked) switchOffNow("enabled", hadEdits);
}

function pingLimitChange(el) {
	var hadEdits = isDirty();
	updateModeBadge();
	markDirty();
	if (intField(el.id) === 0 && cfg.pinglimit > 0) switchOffNow("pinglimit", hadEdits);
}

function flushBlocks() {
	if (!confirm(T("Sbloccare subito tutti gli host bloccati temporaneamente?", "Unblock all temporarily blocked hosts now?"))) return;
	applySettings("restart_geofilterflush");
}

/* legenda costruita dagli stessi colori ed etichette di mappa e tabella */
var GF_LEGEND_NOTES = { service: T(" (mai bloccato)", " (never blocked)"), outside: T(" (spettatore)", " (spectator)") };
function renderLegend() {
	document.getElementById("gf_legend").innerHTML = Object.keys(GF_COLORS).filter(function (k) { return k !== "unknown"; })
		.map(function (k) {
			return "<span><span class='gf-dot' style='background:" + GF_COLORS[k] + "'></span>" + GF_LABELS[k] + (GF_LEGEND_NOTES[k] || "") + "</span>";
		}).join("");
}

/* Arteria skin: the router's own theme (rog_support / tuf_support from state.js), as Arteria picks it */
function axTheme() {
	var t = "";
	try { t = window.rog_support ? "rog" : (window.tuf_support ? "tuf" : ""); } catch (e) { /* no firmware globals: the standard theme */ }
	if (t) document.getElementById("ax").className += " th-" + t;
	/* credit line: Italian if the router is in Italian, English otherwise (as the rest of the page) */
	var it = (document.getElementById("preferred_lang") || {}).value === "IT", a = "<a href='https://github.com/IfSugar/arteria' target='_blank' rel='noopener'>Arteria</a>";
	document.getElementById("ax_credit").innerHTML = it ? "Grafica basata su " + a + " di Iva Antonova &middot; licenza MIT" : "Look based on " + a + " by Iva Antonova &middot; MIT License";
	return t;
}
function initial() {
	/* un errore nel menu Asus non deve bloccare il Geo-Filter */
	try { if (typeof show_menu === "function") show_menu(); } catch (e) { if (window.console) console.error("show_menu:", e); }
	axTheme();
	translatePage();
	loadConfig();
	document.getElementById("gf_enable").checked = cfg.enabled;
	document.getElementById("gf_mode").value = cfg.mode;
	document.getElementById("gf_lat").value = cfg.lat;
	document.getElementById("gf_lon").value = cfg.lon;
	document.getElementById("gf_radius").value = cfg.radius;
	document.getElementById("gf_radius_range").value = Math.min(cfg.radius, 10000);
	document.getElementById("gf_ping").value = cfg.ping;
	document.getElementById("gf_pinglimit").value = cfg.pinglimit;
	document.getElementById("gf_tcp").checked = cfg.tcp;
	document.getElementById("gf_allow").value = cfg.allow.join(", ");
	document.getElementById("gf_deny").value = cfg.deny.join(", ");
	/* menu dei giochi costruito da GF_GAMES */
	document.getElementById("gf_game").innerHTML = Object.keys(GF_GAMES).map(function (k) {
		return "<option value='" + k + "'>" + esc(GF_GAMES[k].name) + "</option>";
	}).join("");
	document.getElementById("gf_game").value = cfg.game;
	document.getElementById("gf_ports").value = cfg.ports;
	updateGameUI();
	renderLegend();
	try { initMap(); } catch (e) {
		map = null;
		document.getElementById("gf_map").innerHTML = "<div style='padding:40px;color:#fff;text-align:center'>" + T("Errore mappa: ", "Map error: ") + esc(e.message) + "</div>";
	}
	renderDevices([]);
	document.getElementById("gf_dirty").style.display = "none";
	loadStatus();
	setInterval(loadStatus, 3000);
}

function updateModeBadge() {
	var en = document.getElementById("gf_enable").checked, mode = document.getElementById("gf_mode").value;
	var b = document.getElementById("gf_modebadge");
	if (!en) { b.className = "gf-stat gf-off"; b.innerHTML = T("DISATTIVATO", "DISABLED"); }
	else if (mode === "spectate") { b.className = "gf-stat gf-spec"; b.innerHTML = T("SPETTATORE (nessun blocco)", "SPECTATOR (no blocking)"); }
	else { b.className = "gf-stat gf-on"; b.innerHTML = T("FILTRO ATTIVO", "FILTER ACTIVE"); }
	if (en) b.innerHTML += " &middot; " + GF_GAMES[document.getElementById("gf_game").value].name;
	var pl = intField("gf_pinglimit");
	if (en && pl > 0) b.innerHTML += " &middot; Ping &le; " + pl + " ms";
}
</script>
</head>
<body onload="initial();" class="bg">
<div id="TopBanner"></div>
<div id="Loading" class="popup_bg"></div>
<iframe name="hidden_frame" id="hidden_frame" src="" width="0" height="0" frameborder="0"></iframe>
<form method="post" name="form" action="start_apply.htm" target="hidden_frame">
<input type="hidden" name="current_page" value="">
<input type="hidden" name="next_page" value="">
<input type="hidden" name="group_id" value="">
<input type="hidden" name="modified" value="0">
<input type="hidden" name="action_mode" value="apply">
<input type="hidden" name="action_wait" value="3">
<input type="hidden" name="first_time" value="">
<input type="hidden" name="action_script" value="restart_geofilter">
<input type="hidden" name="preferred_lang" id="preferred_lang" value="<% nvram_get("preferred_lang"); %>">
<input type="hidden" name="firmver" value="<% nvram_get("firmver"); %>">
<input type="hidden" name="amng_custom" id="amng_custom" value="">
<table class="content" align="center" cellpadding="0" cellspacing="0">
<tr>
<td width="17">&nbsp;</td>
<td valign="top" width="202">
<div id="mainMenu"></div>
<div id="subMenu"></div>
</td>
<td valign="top">
<div id="tabMenu" class="submenuBlock"></div>
<table width="98%" border="0" align="left" cellpadding="0" cellspacing="0">
<tr><td align="left" valign="top">
<table width="760px" border="0" cellpadding="5" cellspacing="0" bordercolor="#6b8fa3" class="FormTitle" id="FormTitle">
<tr><td bgcolor="#4D595D" colspan="3" valign="top">
<div id="ax" class="ax">
<div>&nbsp;</div>
<div class="formfonttitle">Game - Geo-Filter</div>
<div style="margin:10px 0 10px 5px;" class="splitLine"></div>
<div class="formfontdesc" data-en="Limits online matches to servers and players within a radius of your location. Drag the <b>home</b> to move the center, drag the <b>white dot</b> on the edge (or use the slider) for the radius, or click on the map.">Limita le partite online a server e giocatori entro un raggio dalla tua posizione.
Trascina la <b>casa</b> per spostare il centro, trascina il <b>pallino bianco</b> sul bordo (o usa la barra) per il raggio,
oppure clicca sulla mappa.</div>

<div class="gf-bar">
	<span id="gf_modebadge" class="gf-stat"></span>
	<span id="gf_daemon"></span>
	<span id="gf_dirty" class="gf-note" style="display:none" data-en="&#9888; Changes not applied">&#9888; Modifiche non applicate</span>
</div>

<div class="gf-bar">
	<input type="text" id="gf_search" class="input_25_table" placeholder="Cerca citta' (es. Milano)" data-en-ph="Search city (e.g. London)"
		onkeydown="if(event.keyCode==13){searchPlace();return false;}">
	<input type="button" class="button_gen" value="Cerca" data-en="Search" onclick="searchPlace();">
	<input type="button" class="button_gen" id="gf_locate_btn" value="Autolocalizza" data-en="Locate me" onclick="autoLocate();">
	<input type="button" class="button_gen" value="Centra" data-en="Center" onclick="fitRadius();">
</div>
<div id="gf_locate_info" style="color:var(--muted);font-size:11px;margin:-4px 0 6px 0"></div>
<div id="gf_server" class="gf-server-panel"></div>

<div id="gf_map"></div>

<div class="gf-bar">
	<span data-en="Radius">Raggio</span>
	<input type="range" id="gf_radius_range" min="100" max="10000" step="50"
		oninput="setRadius(this.value, true);">
	<input type="text" id="gf_radius" class="input_6_table" maxlength="5" style="width:60px"
		onchange="setRadius(this.value, true);"> km
</div>
<div class="gf-legend" id="gf_legend"></div>

<table width="100%" border="1" align="center" cellpadding="4" cellspacing="0" bordercolor="#6b8fa3" class="FormTable" style="margin-top:10px">
<thead><tr><td colspan="2" data-en="Settings">Impostazioni</td></tr></thead>
<tr>
	<th width="35%" data-en="Enable Geo-Filter">Abilita Geo-Filter</th>
	<td><input type="checkbox" id="gf_enable" onchange="toggleEnable(this);">
		<span style="color:var(--muted);font-size:11px" data-en="When disabled, all servers are unblocked immediately">Disattivando, tutti i server vengono sbloccati subito</span></td>
</tr>
<tr>
	<th data-en="Mode">Modalita'</th>
	<td><select id="gf_mode" class="input_option" onchange="updateModeBadge();markDirty();">
		<option value="filter" data-en="Filter (block out of range)">Filtro (blocca chi e' fuori raggio)</option>
		<option value="spectate" data-en="Spectator (show only, no blocking)">Spettatore (mostra soltanto, non blocca)</option>
	</select></td>
</tr>
<tr>
	<th data-en="Game<br><span style='font-weight:normal;font-size:11px'>Filters only this game's traffic</span>">Gioco<br><span style="font-weight:normal;font-size:11px">Filtra solo il traffico di questo gioco</span></th>
	<td><select id="gf_game" class="input_option" onchange="updateGameUI();markDirty();"></select>
	<div id="gf_game_info" style="color:var(--muted);font-size:11px;margin-top:4px"></div>
	<div id="gf_ports_row" style="display:none;margin-top:4px">
		<span data-en="UDP ports:">Porte UDP:</span> <input type="text" id="gf_ports" class="input_25_table" style="width:200px"
			placeholder="es. 3074-3079,9000" data-en-ph="e.g. 3074-3079,9000" onchange="markDirty();">
	</div></td>
</tr>
<tr>
	<th data-en="Home position (lat / lon)">Posizione casa (lat / lon)</th>
	<td><input type="text" id="gf_lat" class="input_12_table" style="width:90px" onchange="setHome(parseFloat(this.value)||0, cfg.lon, true);">
		<input type="text" id="gf_lon" class="input_12_table" style="width:90px" onchange="setHome(cfg.lat, parseFloat(this.value)||0, true);"></td>
</tr>
<tr>
	<th data-en="Filtered devices<br><span style='font-weight:normal;font-size:11px'>Use a DHCP reservation for the console</span>">Dispositivi filtrati<br><span style="font-weight:normal;font-size:11px">Usa una prenotazione DHCP per la console</span></th>
	<td><div id="gf_devices" class="gf-devices"></div>
		<input type="text" id="gf_newdev" class="input_15_table" placeholder="192.168.50.x" style="width:110px">
		<input type="button" class="button_gen" value="Aggiungi IP" data-en="Add IP" onclick="addManualDevice();"></td>
</tr>
<tr>
	<th data-en="Ping Assist (ms)<br><span style='font-weight:normal;font-size:11px'>Allow out-of-range hosts with a lower ping. 0 = off</span>">Ping Assist (ms)<br><span style="font-weight:normal;font-size:11px">Consenti host fuori raggio con ping inferiore. 0 = non attivo</span></th>
	<td><input type="text" id="gf_ping" class="input_6_table" maxlength="3" style="width:50px" onchange="markDirty();"> ms
		<span class="gf-note" data-en="(0 = off)">(0 = non attivo)</span></td>
</tr>
<tr>
	<th data-en="Ping Limit (ms)<br><span style='font-weight:normal;font-size:11px'>Block the match server if its ping is over the threshold. 0 = off</span>">Ping Limit (ms)<br><span style="font-weight:normal;font-size:11px">Blocca il server della partita se il ping supera la soglia. 0 = non attivo</span></th>
	<td><input type="text" id="gf_pinglimit" class="input_6_table" maxlength="3" style="width:50px" onchange="pingLimitChange(this);"> ms
		<span class="gf-note" data-en="(0 = off: setting 0 turns the Ping Limit off immediately and all servers are unblocked)">(0 = non attivo: impostando 0 il Ping Limit si spegne subito e tutti i server vengono sbloccati)</span>
		<div style="color:var(--muted);font-size:11px;margin-top:4px" data-en="The router measures the server as soon as the match starts (ping, or traceroute if the server does not answer: in that case the value is shown with ~). If it is too slow it is blocked for 15 minutes: the current match is interrupted and the game looks for another one.">Il router misura il server appena inizia la partita (ping, oppure traceroute se il
		server non risponde: in quel caso il valore e' indicato con ~). Se e' troppo lento viene bloccato per 15 minuti:
		la partita in corso si interrompe e il gioco ne cerca un'altra.</div></td>
</tr>
<tr id="gf_tcp_row">
	<th data-en="Also filter TCP<br><span style='font-weight:normal;font-size:11px'>Normally UDP only (game traffic)</span>">Filtra anche TCP<br><span style="font-weight:normal;font-size:11px">Di norma solo UDP (il traffico di gioco)</span></th>
	<td><input type="checkbox" id="gf_tcp" onchange="markDirty();"></td>
</tr>
<tr>
	<th data-en="Allow list">Lista consentiti (Allow)</th>
	<td><textarea id="gf_allow" class="gf-list" onchange="markDirty();"></textarea></td>
</tr>
<tr>
	<th data-en="Deny list">Lista negati (Deny)</th>
	<td><textarea id="gf_deny" class="gf-list" onchange="markDirty();"></textarea></td>
</tr>
</table>

<div class="apply_gen">
	<input type="button" class="button_gen" value="Applica" data-en="Apply" onclick="applySettings();">
	<input type="button" class="button_gen" value="Sblocca tutti" data-en="Unblock all" onclick="flushBlocks();">
</div>
<div style="color:var(--muted);font-size:11px;text-align:center;margin-top:4px" data-en="Apply saves the settings and unblocks all servers (the Allow/Deny buttons in the table and on the map do too). With the filter on, out-of-range servers are blocked again when the game contacts them.">Applica salva le impostazioni e sblocca tutti i server (anche i pulsanti Consenti/Nega nella tabella e sulla mappa). Con il filtro attivo, quelli fuori raggio vengono ribloccati quando il gioco li ricontatta.</div>

<table width="100%" border="1" align="center" cellpadding="4" cellspacing="0" bordercolor="#6b8fa3" class="FormTable_table" id="gf_hosts" style="margin-top:10px">
<thead><tr><td colspan="9"><span data-en="Last 10 detected connections">Ultime 10 connessioni rilevate</span>
	<input type="button" class="button_gen" value="Scarica CSV" data-en="Download CSV" onclick="downloadCSV();" style="float:right;margin-top:-4px"></td></tr></thead>
<tr><th data-en="Status">Stato</th><th data-en="Type">Tipo</th><th>IP</th><th data-en="Location">Localita'</th><th data-en="Distance">Distanza</th><th>Ping</th><th data-en="Device">Dispositivo</th><th data-en="Seen">Visto</th><th data-en="Actions">Azioni</th></tr>
<tbody id="gf_hosts_body"></tbody>
</table>
<div class="gf-note" style="margin-top:8px" data-en="Note: geolocation uses ip-api.com (free external service). Blocked hosts stay blocked for 1 hour (15 minutes if dropped for high ping), until &quot;Unblock all&quot; or until you disable the Geo-Filter.">Nota: la geolocalizzazione usa ip-api.com (servizio esterno gratuito). Gli host bloccati restano bloccati per 1 ora (15 minuti se scartati per ping alto), fino a "Sblocca tutti" o finché non disattivi il Geo-Filter.</div>
<div class="ax-credit" id="ax_credit"></div>
</div>
</td></tr></table>
</td></tr></table>
</td>
<td width="10" align="center" valign="top">&nbsp;</td>
</tr>
</table>
</form>
<div id="footer"></div>
</body>
</html>
