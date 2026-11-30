<!DOCTYPE html PUBLIC "-//W3C//DTD XHTML 1.0 Transitional//EN" "http://www.w3.org/TR/xhtml1/DTD/xhtml1-transitional.dtd">
<html xmlns="http://www.w3.org/1999/xhtml">
<head>
<meta http-equiv="X-UA-Compatible" content="IE=Edge"/>
<meta http-equiv="Content-Type" content="text/html; charset=utf-8" />
<meta http-equiv="Pragma" content="no-cache">
<meta http-equiv="Expires" content="-1">
<link rel="shortcut icon" href="images/favicon.png">
<link rel="icon" href="images/favicon.png">
<title>Game Mode</title>
<link rel="stylesheet" type="text/css" href="index_style.css">
<link rel="stylesheet" type="text/css" href="form_style.css">
<script language="JavaScript" type="text/javascript" src="/js/jquery.js"></script>
<script language="JavaScript" type="text/javascript" src="/js/httpApi.js"></script>
<script language="JavaScript" type="text/javascript" src="/state.js"></script>
<script language="JavaScript" type="text/javascript" src="/general.js"></script>
<script language="JavaScript" type="text/javascript" src="/popup.js"></script>
<script language="JavaScript" type="text/javascript" src="/help.js"></script>
<script language="JavaScript" type="text/javascript" src="/validator.js"></script>
<style>
.gm-bar { display: flex; align-items: center; gap: 8px; margin: 8px 0; flex-wrap: wrap; color: #FFF; }
.gm-stat { display: inline-block; padding: 3px 9px; border-radius: 10px; font-weight: bold; background: #2b373b; color: #FFF; }
.gm-ok { background: #1f7a3d; } .gm-bad { background: #7a1f1f; } .gm-warn { background: #6b5a14; } .gm-idle { background: #005f73; }
.gm-tiles { display: grid; grid-template-columns: repeat(4, 1fr); gap: 8px; margin: 8px 0; }
.gm-tile { background: #2b373b; border-radius: 6px; padding: 8px 10px; border-left: 4px solid #555; color: #FFF; min-height: 58px; }
.gm-tile .l { font-size: 11px; color: #9fb3b9; text-transform: uppercase; letter-spacing: .4px; }
.gm-tile .v { font-size: 22px; font-weight: bold; margin: 2px 0; font-variant-numeric: tabular-nums; }
.gm-tile .v small { font-size: 12px; font-weight: normal; color: #cfd8dc; }
.gm-tile .s { font-size: 11px; color: #cfd8dc; }
.gm-g { border-left-color: #2ecc71; } .gm-c { border-left-color: #00e1ff; } .gm-o { border-left-color: #ff9f43; } .gm-n { border-left-color: #555; }
.gm-h { color: #FFF; font-weight: bold; margin: 14px 0 4px 0; font-size: 13px; }
table.gm-t td, table.gm-t th { text-align: center; padding: 4px; }
.gm-advice { background: #2b373b; border-left: 3px solid #00e1ff; border-radius: 4px; padding: 8px 10px; color: #FFF; margin: 8px 0; line-height: 1.5; }
.gm-alert { border-left-color: #e74c3c; }
.gm-pill { display: inline-block; padding: 1px 7px; border-radius: 8px; font-size: 11px; color: #FFF; }
.gm-meter { display: inline-block; height: 4px; border-radius: 2px; vertical-align: middle; background: var(--track); overflow: hidden; margin-right: 4px; }
.gm-meter > span { display: block; height: 4px; border-radius: 2px; }
.gm-note { color: #FFCC00; font-size: 12px; }
.gm-legend { color: #cfd8dc; font-size: 11px; margin: 3px 0; }
.gm-empty { color: #9fb3b9; padding: 10px; text-align: center; }
.gm-scroll { position: relative; overflow: auto; max-height: 270px; }
.gm-scroll thead th { position: sticky; top: 0; z-index: 1; background: #4D595D; }
.gm-modes label { display: block; color: #FFF; margin: 3px 0; cursor: pointer; }
.gm-modes label small { color: #9fb3b9; }
.gm-prof { display: grid; grid-template-columns: repeat(2, 1fr); gap: 2px 12px; color: #FFF; }
.gm-prof label { cursor: pointer; }
.gm-prof small { color: #9fb3b9; }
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
var GM_URL = "/user/gamemode/status.js";
var GM_FLOW_ROWS = 5;	/* righe visibili nella tabella delle partite */
/* lingua: italiano se il router e' in italiano, inglese per tutte le altre lingue */
var GM_EN = "<% nvram_get("preferred_lang"); %>" !== "IT";
function L(it, en) { return GM_EN ? en : it; }
/* stesse chiavi di profile_ports() in gamemode.sh; le porte arrivano da status.js */
var GM_PROFILES = [
	["cod", "Call of Duty / Warzone"], ["fortnite", "Fortnite"], ["valorant", "Valorant"], ["apex", "Apex Legends"],
	["eafc", "EA Sports FC / Battlefield"], ["rocket", "Rocket League"], ["overwatch", "Overwatch"],
	["steam", "CS2 / Dota 2 / Steam"], ["psn", "PlayStation Network"], ["xbox", "Xbox Live"]
];
/* le velocita' garantite e massime arrivano da status.js (rates), calcolate da shape_dev() */
var GM_CLASSES = [
	{ n: L("Gioco", "Game"), c: "#3ddc97" }, { n: L("Alta", "High"), c: "#59c3ff" }, { n: L("Normale", "Normal"), c: "#c3c2b7" }, { n: L("Bassa", "Low"), c: "#ff8a3d" }
];
var GM_WARN = GM_EN ? {
	qos: "The router's <b>QoS</b> is on: Game Mode cannot start. Turn it off in <i>QoS &gt; QoS &gt; Off</i> (Game Mode replaces it).",
	nospeed: "Line speed <b>unknown</b>: enter it below (run a speed test with everything else off). Without a speed Game Mode cannot limit the line.",
	autospeed: "There is only an <b>estimate</b> of the speed (the highest seen by Monitor Linea in 24 hours), which can be much lower than the real line: " +
		"Game Mode <b>does not limit the line</b> until you enter the speed below.",
	fwerr: "Some <b>firewall rules</b> were not created: games may not get priority. Details in the log (<i>grep GameMode /tmp/syslog.log</i>).",
	tcerr: "Some <b>queue commands</b> (tc) failed: the classes may not work. Details in the log.",
	ctstall: "Some game connections are <b>hardware accelerated</b> and the router cannot see their traffic: automatic detection may miss the game. " +
		"Tick your <b>gaming device</b> and the game in the list (so the router recognises it without counting traffic), or use <b>Always on</b> mode.",
	noipset: "<b>ipset</b> command not found in the firmware.",
	notc: "<b>tc</b> command not found in the firmware."
} : {
	qos: "La <b>QoS del router</b> &egrave; attiva: il Game Mode non pu&ograve; partire. Spegnila in <i>QoS &gt; QoS &gt; Off</i> (il Game Mode la sostituisce).",
	nospeed: "Velocit&agrave; della linea <b>sconosciuta</b>: inseriscila qui sotto (fai uno speed test con tutto spento). Senza velocit&agrave; il Game Mode non pu&ograve; limitare la linea.",
	autospeed: "C'&egrave; solo una <b>stima</b> della velocit&agrave; (il massimo visto dal Monitor Linea in 24 ore), che pu&ograve; essere molto pi&ugrave; bassa della linea vera: " +
		"il Game Mode <b>non limita la linea</b> finch&eacute; non inserisci la velocit&agrave; qui sotto.",
	fwerr: "Alcune <b>regole del firewall</b> non sono state create: le partite potrebbero non avere priorit&agrave;. Dettagli nel log (<i>grep GameMode /tmp/syslog.log</i>).",
	tcerr: "Alcuni <b>comandi delle code</b> (tc) sono falliti: le classi potrebbero non funzionare. Dettagli nel log.",
	ctstall: "Alcune connessioni di gioco sono <b>accelerate in hardware</b> e il router non ne vede il traffico: il rilevamento automatico pu&ograve; non accorgersi della partita. " +
		"Spunta il tuo <b>dispositivo da gioco</b> e il gioco nell'elenco (cos&igrave; il router lo riconosce anche senza contare il traffico), oppure usa il modo <b>Sempre attivo</b>.",
	noipset: "Comando <b>ipset</b> non trovato nel firmware.",
	notc: "Comando <b>tc</b> non trovato nel firmware."
};
var WHY = { porta: L("porta del gioco", "game port"), auto: L("rilevata", "detected"), geofilter: "Geo-Filter" };
/* testi fissi della pagina in inglese (elementi con data-t) */
var GM_EN_HTML = {
	desc: "Game packets always go <b>first</b>, ahead of downloads, streaming and updates from the other devices. " +
		"The router limits the line slightly below its speed: this way the queue builds up in the router, where it can choose the order, and not in the ISP modem.",
	h_flows: "Games in progress (traffic with Game priority)",
	th_flows: "<th style='text-align:left'>Device</th><th>Server</th><th>Server port</th><th>Local port</th><th>Download</th><th>Upload</th><th>Detected by</th>",
	h_cls: "Priority classes",
	th_cls: "<th style='text-align:left'>Class</th><th>Order</th><th>Guaranteed &darr;/&uarr;</th><th>Max</th><th style='text-align:left'>Download now</th><th>Upload now</th><th>Dropped</th>",
	lg_cls: "When the line is full, the class with the lowest order goes first. A class can use the bandwidth the others leave unused " +
		"(except <b>Low</b>, which has a cap). Dropped packets are normal in the Normal and Low classes: that is how the router slows down downloads.",
	h_set: "Settings",
	dirty: "&#9888; Changes not applied",
	th_mode: "Mode",
	m_auto: "Automatic",
	m_auto_d: "&ndash; turns on when you start playing, turns off <span id='gm_hold'>90</span> s after the game ends",
	m_always: "Always on",
	m_always_d: "&ndash; priority and line limit always on",
	m_off: "Off",
	th_speed: "Line speed",
	b_netmon: "Use Monitor Linea",
	lg_speed: "The real one, from a speed test run with the other devices off. 0 = taken from Monitor Linea.",
	th_pct: "Line limit",
	t_pct: " of the speed",
	lg_pct: "Lower = steadier ping when the line is full, but slightly slower downloads while you play. " +
		"If the ping still rises during a heavy download, lower it to 85% or 80%.",
	th_games: "Games",
	lg_games: "The ports of the selected games get Game priority from the first packet.",
	th_autodet: "Automatic detection",
	t_autodet: " also recognise games that are not in the list",
	lg_autodet: "A UDP flow to the Internet with traffic both ways between 1.5 and 150 KB/s is treated as a game (this also applies to voice chats, " +
		"e.g. Discord). VPN, Zoom and Google Meet are excluded. If Geo-Filter is on, the game server it detects always has priority.",
	th_ports: "Custom ports",
	lg_ports: "<b>r:</b> server port, <b>l:</b> device port, separated by commas. UDP only.",
	th_lomax: "Low priority: max",
	t_lomax: " of the line",
	lg_lomax: "Maximum bandwidth of Low priority devices while Game Mode is active (e.g. TV, PC downloading).",
	h_devs: "Devices",
	th_devs: "<th style='text-align:left'>Name</th><th>IP</th><th>Gaming</th><th>Priority of the other traffic</th>",
	lg_devs: "<b>Gaming</b>: only these devices are checked for games (none ticked = all). " +
		"<b>Priority</b>: High for devices that must not slow down (e.g. a work-from-home PC), Low for heavy downloaders. The game still comes before everything. " +
		"For a fixed IP, assign it in <i>LAN &gt; DHCP Server</i>.",
	b_apply: "Apply",
	note_hw: "While Game Mode is active, hardware acceleration (NAT acceleration) is turned off, because accelerated packets " +
		"skip the queues: the router CPU works harder. In Automatic mode it turns back on when the game ends. Works with the router QoS turned off."
};
var st = null, prevCls = null, names = {}, devKey = "", dirty = false, profKey = "", pollT = 0;

function gs(k, d) { var v = custom_settings["gamemode_" + k]; return (v === undefined || v === "") ? d : String(v); }
function el(id) { return document.getElementById(id); }
function esc(s) { return String(s).replace(/[&<>"']/g, function (c) { return "&#" + c.charCodeAt(0) + ";"; }); }
function pad(n) { return (n < 10 ? "0" : "") + n; }
function dur(s) { s = Math.max(0, Math.round(s)); if (s < 60) return s + " s"; if (s < 3600) return Math.floor(s / 60) + " min " + pad(s % 60) + " s"; return Math.floor(s / 3600) + " h " + pad(Math.floor(s % 3600 / 60)) + " min"; }
function kb(k) { return k >= 1000 ? (k / 1000).toFixed(k >= 10000 ? 0 : 1) + " Mbps" : Math.round(k) + " kbps"; }
function rate(bps) { return kb((bps || 0) * 8 / 1000); }
function devName(ip) { return names[ip] ? esc(names[ip]) + "<br><span style='color:var(--muted);font-size:11px'>" + esc(ip) + "</span>" : esc(ip); }
function list(k) { return gs(k, "").split(",").filter(function (x) { return x; }); }
/* velocita' impostata nel Monitor Linea, in Mbps (0 = nessuna) */
function nmSpeed() { return { d: parseInt(custom_settings.netmon_down, 10) || 0, u: parseInt(custom_settings.netmon_up, 10) || 0 }; }
/* "l:3074-3079 r:44998" -> "UDP 3074-3079 (locale), 44998" */
function portsTxt(r) {
	return r ? "UDP " + r.split(" ").map(function (x) { return x.slice(2) + (x.charAt(0) === "l" ? L(" (locale)", " (local)") : ""); }).join(", ") : "";
}

function loadScript(url, cb, err) {
	var s = document.createElement("script");
	s.src = url + "?_=" + Date.now();
	s.onload = function () { s.parentNode.removeChild(s); cb(); };
	s.onerror = function () { s.parentNode.removeChild(s); err(); };
	document.head.appendChild(s);
}
/* ogni 2 s se attivo, 4 s a riposo (il daemon controlla le partite ogni 4 s);
   con la scheda nascosta si ferma e riparte quando torna visibile */
function nextPoll(ms) { clearTimeout(pollT); pollT = document.hidden ? 0 : setTimeout(loadStatus, ms); }
function loadStatus() {
	pollT = 0;
	loadScript(GM_URL, function () {
			try { if (window.gm_status) render(window.gm_status); }
			catch (e) { if (window.console) console.error("render:", e); }
			finally { nextPoll(st && st.active ? 2000 : 4000); }
		},
		function () { el("gm_bar").innerHTML = "<span class='gm-stat gm-bad'>" + L("Daemon non attivo", "Daemon not running") + "</span>"; nextPoll(5000); });
}
document.addEventListener("visibilitychange", function () { if (!document.hidden && !pollT) loadStatus(); });
var resizeT = 0;
window.addEventListener("resize", function () { clearTimeout(resizeT); resizeT = setTimeout(flowsHeight, 200); });

/* ------------------------------------------------------------------
   Stato
   ------------------------------------------------------------------ */
function render(s) {
	var now = Date.now() / 1000, old = now - s.time > 15;
	s.devices.forEach(function (d) { if (d[1]) names[d[0]] = d[1]; });
	var b = "";
	if (old) b += "<span class='gm-stat gm-bad'>" + L("Dati fermi da ", "Data stale for ") + dur(now - s.time) + "</span>";
	if (s.mode === "off") b += "<span class='gm-stat'>" + L("Game Mode spento", "Game Mode off") + "</span>";
	else if (s.active) b += "<span class='gm-stat gm-ok'>&#9654; " + L("ATTIVO da ", "ACTIVE for ") + dur(s.time - s.since) + "</span>";
	else b += "<span class='gm-stat gm-idle'>" + L("In attesa: si attiva quando inizi a giocare", "Waiting: turns on when you start playing") + "</span>";
	b += "<span class='gm-stat'>" + L("Modo: ", "Mode: ") + (GM_EN ? { off: "off", auto: "automatic", always: "always on" } : { off: "spento", auto: "automatico", always: "sempre attivo" })[s.mode] + "</span>";
	if (s.active && s.mode === "auto" && s.lastgame && !s.flows.length) {
		var left = s.hold - (s.time - s.lastgame);
		if (left > 0) b += "<span class='gm-stat gm-warn'>" + L("Nessun traffico di gioco: si spegne tra ", "No game traffic: turning off in ") + dur(left) + "</span>";
	}
	if (s.hw !== "na") b += "<span class='gm-stat'>" + L("Accelerazione HW: ", "HW acceleration: ") +
		(s.hw === "off" ? L("spenta (serve per le code)", "off (needed for the queues)") : L("accesa", "on")) + "</span>";
	b += "<span style='color:var(--muted);font-size:11px'>v" + esc(s.ver) + "</span>";
	el("gm_bar").innerHTML = b;

	el("gm_warn").innerHTML = s.warn.map(function (w) {
		var t = GM_WARN[w] || esc(w);
		var cmd = w === "fwerr" ? s.err.fw : (w === "tcerr" ? s.err.tc : "");
		if (cmd) t += "<br><span style='font-family:monospace;font-size:11px;color:var(--ink-2)'>" + esc(cmd) + "</span>";
		return "<div class='gm-advice gm-alert'>&#9888; " + t + "</div>";
	}).join("");

	var gu = 0, gd = 0;
	s.flows.forEach(function (f) { gu += f[4]; gd += f[5]; });
	var srcTxt = (GM_EN ? { gamemode: "set here", netmon: "from Monitor Linea", none: "unknown" } :
		{ gamemode: "impostata qui", netmon: "dal Monitor Linea", none: "sconosciuta" })[s.speed.src];
	var of = L("% di ", "% of ");
	el("gm_t_state").className = "gm-tile " + (s.active ? "gm-g" : "gm-n");
	el("gm_t_state").innerHTML = "<div class='l'>" + L("Priorit&agrave; gioco", "Game priority") + "</div><div class='v'>" + (s.active ? "ON" : "OFF") + "</div><div class='s'>" +
		(s.active ? (s.why === "always" ? L("sempre attivo", "always on") : L("partita rilevata", "game detected")) :
			(s.mode === "off" ? L("spento", "off") : L("in attesa di una partita", "waiting for a game"))) + "</div>";
	el("gm_t_dn").innerHTML = "<div class='l'>" + L("Limite download", "Download limit") + "</div><div class='v ax-dn'>" + (s.lim.down ? kb(s.lim.down) : "&ndash;") + "</div>" +
		"<div class='ax-track'><div style='width:" + (s.lim.down ? s.pct : 0) + "%;background:var(--dn)'></div></div><div class='s'>" +
		s.pct + of + (s.speed.down ? kb(s.speed.down) : "?") + " (" + srcTxt + ")</div>";
	el("gm_t_up").innerHTML = "<div class='l'>" + L("Limite upload", "Upload limit") + "</div><div class='v ax-up'>" + (s.lim.up ? kb(s.lim.up) : "&ndash;") + "</div>" +
		"<div class='ax-track'><div style='width:" + (s.lim.up ? s.pct : 0) + "%;background:var(--up)'></div></div><div class='s'>" +
		s.pct + of + (s.speed.up ? kb(s.speed.up) : "?") + "</div>";
	el("gm_t_game").className = "gm-tile " + (s.flows.length ? "gm-g" : "gm-n");
	el("gm_t_game").innerHTML = "<div class='l'>" + L("Traffico di gioco ora", "Game traffic now") + "</div><div class='v'>" + rate(gd) + " <small>&darr;</small></div><div class='s'>" +
		rate(gu) + " &uarr; &middot; " + s.flows.length + " " + (s.flows.length === 1 ? L("flusso", "flow") : L("flussi", "flows")) + "</div>";

	el("gm_hold").innerHTML = s.hold;
	renderFlows(s);
	renderClasses(s);
	renderDevices(s.devices);
	renderProfilePorts(s.profiles);
	st = s;
}

function renderFlows(s) {
	var h = "";
	/* prima le partite iniziate piu' di recente (f[7] = ora di comparsa); a parita', server e porta: ordine fisso tra un aggiornamento e l'altro */
	s.flows.slice().sort(function (a, b) {
		return (b[7] - a[7]) || (a[1] < b[1] ? -1 : a[1] > b[1] ? 1 : 0) || (a[2] - b[2]) || (a[3] - b[3]);
	}).forEach(function (f) {
		h += "<tr><td style='text-align:left'>" + devName(f[0]) + "</td><td>" + esc(f[1]) + "</td><td>" + f[2] + "</td><td>" + f[3] +
			"</td><td class='ax-dn'>" + rate(f[5]) + "</td><td class='ax-up'>" + rate(f[4]) + "</td><td>" + (WHY[f[6]] || esc(f[6])) + "</td></tr>";
	});
	el("gm_flows").innerHTML = h || "<tr><td colspan='7' class='gm-empty'>" + L("Nessuna partita in corso.", "No game in progress.") + "</td></tr>";
	var n = s.flows.length;
	el("gm_flows_more").innerHTML = n <= GM_FLOW_ROWS ? "" : "&nbsp;&middot; " +
		L("le " + GM_FLOW_ROWS + " pi&ugrave; recenti di " + n + ", scorri per le altre", "the " + GM_FLOW_ROWS + " most recent of " + n + ", scroll for the others");
	flowsHeight();
}

/* altezza fissa: intestazione + GM_FLOW_ROWS righe, le altre con lo scorrimento */
function flowsHeight() {
	var w = el("gm_flows_wrap"), r = el("gm_flows").rows;
	if (!w || !r) return;
	if (r.length <= GM_FLOW_ROWS) { w.style.maxHeight = "none"; return; }
	/* offsetTop 0 = pagina non ancora disegnata: resta l'altezza di prima (o quella del CSS) */
	if (r[GM_FLOW_ROWS].offsetTop) w.style.maxHeight = (r[GM_FLOW_ROWS].offsetTop + 1) + "px";
}

/* velocita' delle classi: differenza dei byte tra due letture */
function renderClasses(s) {
	var cur = { t: s.time, down: {}, up: {} }, h = "";
	["down", "up"].forEach(function (dir) { s.cls[dir].forEach(function (c) { cur[dir][c[0]] = c; }); });
	function r(dir, i) {
		var c = cur[dir][i], p = prevCls && prevCls[dir][i], dt = prevCls ? cur.t - prevCls.t : 0;
		if (!c || !p || dt <= 0 || c[1] < p[1]) return null;
		return (c[1] - p[1]) / dt;
	}
	/* [garantita, massimo] in kbps per classe: ci sono solo con le code attive */
	var rtd = s.rates.down, rtu = s.rates.up;
	GM_CLASSES.forEach(function (k, n) {
		var i = n + 1, qd = rtd[n], qu = rtu[n];
		var rd = r("down", i), ru = r("up", i), dd = cur.down[i], du = cur.up[i];
		var drops = (dd ? dd[2] : 0) + (du ? du[2] : 0);
		var pd = (rd !== null && s.lim.down) ? Math.min(100, rd * 8 / 10 / s.lim.down) : 0;
		h += "<tr><td style='text-align:left'><span class='ax-chip'><i style='background:" + k.c + "'></i>" + k.n + "</span></td>" +
			"<td>" + i + "</td><td>" + (qd && qu ? kb(qd[0]) + " / " + kb(qu[0]) : "&ndash;") + "</td>" +
			"<td>" + (qd && qu ? (qd[1] === s.lim.down ? L("tutta", "all") : kb(qd[1]) + " / " + kb(qu[1])) : "&ndash;") + "</td>" +
			"<td style='text-align:left'>" + (s.active && rd !== null ? "<span class='gm-meter' style='width:60px'><span style='width:" + Math.max(3, pd) + "%;background:" + k.c + "'></span></span> " + rate(rd) : "&ndash;") + "</td>" +
			"<td>" + (s.active && ru !== null ? rate(ru) : "&ndash;") + "</td>" +
			"<td>" + (s.active ? drops : "&ndash;") + "</td></tr>";
	});
	el("gm_cls").innerHTML = h;
	prevCls = s.active ? cur : null;
}

/* ------------------------------------------------------------------
   Dispositivi: da gioco + priorita'. La tabella si disegna subito con
   le scelte salvate (initial) e si ridisegna solo se cambia l'elenco dei
   dispositivi e non ci sono modifiche in sospeso.
   ------------------------------------------------------------------ */
function renderDevices(dhcp) {
	var devs = list("devs"), hi = list("hi"), lo = list("lo"), all = {};
	dhcp.forEach(function (d) { all[d[0]] = d[1]; });
	devs.concat(hi, lo).forEach(function (ip) { if (!(ip in all)) all[ip] = ""; });
	var ips = Object.keys(all).sort(function (a, b) { return (all[a] || "~" + a).localeCompare(all[b] || "~" + b); });
	var key = ips.join(",");
	if (key === devKey || dirty) return;
	devKey = key;
	var h = "";
	ips.forEach(function (ip) {
		var p = hi.indexOf(ip) >= 0 ? "hi" : (lo.indexOf(ip) >= 0 ? "lo" : "");
		h += "<tr data-ip='" + esc(ip) + "'><td style='text-align:left'>" + esc(all[ip] || L("(senza nome)", "(no name)")) + "</td><td>" + esc(ip) + "</td>" +
			"<td><input type='checkbox' class='gm-dev' onchange='markDirty()'" + (devs.indexOf(ip) >= 0 ? " checked" : "") + "></td>" +
			"<td><select class='input_option gm-prio' onchange='markDirty()'>" +
			"<option value='hi'" + (p === "hi" ? " selected" : "") + ">" + GM_CLASSES[1].n + "</option>" +
			"<option value=''" + (p === "" ? " selected" : "") + ">" + GM_CLASSES[2].n + "</option>" +
			"<option value='lo'" + (p === "lo" ? " selected" : "") + ">" + GM_CLASSES[3].n + "</option></select></td></tr>";
	});
	el("gm_devs").innerHTML = h || "<tr><td colspan='4' class='gm-empty'>" + L("Nessun dispositivo nella tabella DHCP.", "No devices in the DHCP table.") + "</td></tr>";
}

function renderProfilePorts(prof) {
	var key = JSON.stringify(prof);
	if (key === profKey) return;
	profKey = key;
	GM_PROFILES.forEach(function (g) { var e = el("gm_pp_" + g[0]); if (e) e.innerHTML = esc(portsTxt(prof[g[0]])); });
}

/* ------------------------------------------------------------------
   Impostazioni
   ------------------------------------------------------------------ */
function markDirty() { dirty = true; el("gm_dirty").style.display = ""; }

function useNetmon() {
	var nm = nmSpeed(), d = nm.d, u = nm.u;
	if ((!d || !u) && st && st.speed.est.down) {
		d = Math.round(st.speed.est.down / 1000); u = Math.round(st.speed.est.up / 1000);
		if (!confirm(L("Il Monitor Linea ha solo una stima: " + d + "/" + u + " Mbps (il massimo visto in 24 ore).\nUsala solo se sei sicuro che sia la velocita' vera della linea. Continuare?",
			"Monitor Linea only has an estimate: " + d + "/" + u + " Mbps (the highest seen in 24 hours).\nUse it only if you are sure it is the real line speed. Continue?"))) return;
	}
	if (!d || !u) { alert(L("Il Monitor Linea non ha ancora una velocita' della linea.", "Monitor Linea does not have a line speed yet.")); return; }
	el("gm_down").value = d; el("gm_up").value = u; markDirty();
}

function applySettings() {
	var mode = (document.querySelector("input[name=gm_mode]:checked") || {}).value || "auto";
	var down = parseInt(el("gm_down").value, 10) || 0, up = parseInt(el("gm_up").value, 10) || 0;
	if (down < 0 || down > 10000 || up < 0 || up > 10000) { alert(L("Velocita' della linea non valida (Mbps, 0 = dal Monitor Linea)", "Invalid line speed (Mbps, 0 = from Monitor Linea)")); return; }
	/* la stima del Monitor Linea non basta: serve una velocita' impostata (qui o nel Monitor Linea) */
	var nm = nmSpeed();
	if (mode !== "off" && (!down || !up) && !(nm.d && nm.u)) {
		if (!confirm(L("Non hai inserito la velocita' della linea: il Game Mode non potra' limitare la linea. Salvare comunque?",
			"You have not entered the line speed: Game Mode will not be able to limit the line. Save anyway?"))) return;
	}
	var ports = el("gm_ports").value.replace(/\s+/g, "").toLowerCase();
	var bad = ports.split(",").filter(function (p) { return p && !/^[lr]:\d{1,5}(-\d{1,5})?$/.test(p); });
	if (bad.length) {
		alert(L("Porte non valide: ", "Invalid ports: ") + bad.join(", ") + L("\nFormato: r:44998 (porta del server) oppure l:3074 (porta del dispositivo), r:30000-45000 per un intervallo",
			"\nFormat: r:44998 (server port) or l:3074 (device port), r:30000-45000 for a range"));
		return;
	}
	/* la tabella contiene sempre almeno i dispositivi salvati (vedi initial) */
	var devs = [], hi = [], lo = [];
	[].forEach.call(document.querySelectorAll("#gm_devs tr[data-ip]"), function (tr) {
		var ip = tr.getAttribute("data-ip");
		if (tr.querySelector(".gm-dev").checked) devs.push(ip);
		var p = tr.querySelector(".gm-prio").value;
		if (p === "hi") hi.push(ip); else if (p === "lo") lo.push(ip);
	});
	var prof = [];
	[].forEach.call(document.querySelectorAll(".gm-pf:checked"), function (c) { prof.push(c.value); });
	var v = { mode: mode, down: String(down), up: String(up), pct: el("gm_pct").value, lomax: el("gm_lomax").value,
		devs: devs.join(","), hi: hi.join(","), lo: lo.join(","), profiles: prof.join(",") || "none", ports: ports,
		autodet: el("gm_autodet").checked ? "1" : "0" };
	Object.keys(v).forEach(function (k) { custom_settings["gamemode_" + k] = v[k]; });
	el("amng_custom").value = JSON.stringify(custom_settings);
	document.form.action_script.value = "restart_gamemode";
	document.form.current_page.value = window.location.pathname.substring(1);
	document.form.next_page.value = window.location.pathname.substring(1);
	if (typeof showLoading === "function") showLoading();
	document.form.submit();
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
	try { if (typeof show_menu === "function") show_menu(); } catch (e) { if (window.console) console.error("show_menu:", e); }
	axTheme();
	if (GM_EN) [].forEach.call(document.querySelectorAll("[data-t]"), function (e) {
		var t = GM_EN_HTML[e.getAttribute("data-t")];
		if (t === undefined) return;
		if (e.tagName === "INPUT") e.value = t; else e.innerHTML = t;
	});
	var m = gs("mode", "auto");
	[].forEach.call(document.querySelectorAll("input[name=gm_mode]"), function (r) { r.checked = r.value === m; });
	el("gm_down").value = gs("down", "0"); el("gm_up").value = gs("up", "0");
	var pct = el("gm_pct"), lom = el("gm_lomax"), h = "";
	for (var p = 100; p >= 50; p -= 5) h += "<option value='" + p + "'>" + p + "%</option>";
	pct.innerHTML = h; pct.value = gs("pct", "90");
	h = ""; [10, 20, 30, 40, 50, 60, 70, 80, 90, 100].forEach(function (x) { h += "<option value='" + x + "'>" + x + "%</option>"; });
	lom.innerHTML = h; lom.value = gs("lomax", "50");
	var prof = gs("profiles", "cod").split(","); h = "";
	GM_PROFILES.forEach(function (g) {
		h += "<label><input type='checkbox' class='gm-pf' value='" + g[0] + "' onchange='markDirty()'" + (prof.indexOf(g[0]) >= 0 ? " checked" : "") +
			"> " + g[1] + " <small id='gm_pp_" + g[0] + "'></small></label>";
	});
	el("gm_prof").innerHTML = h;
	el("gm_ports").value = gs("ports", "");
	el("gm_autodet").checked = gs("autodet", "1") === "1";
	renderDevices([]);
	loadStatus();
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
<input type="hidden" name="action_script" value="restart_gamemode">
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
<div class="formfonttitle">Game - Game Mode</div>
<div style="margin:10px 0 10px 5px;" class="splitLine"></div>
<div class="formfontdesc" data-t="desc">I pacchetti della partita passano <b>sempre per primi</b>, prima di download, streaming e aggiornamenti degli altri dispositivi.
Il router limita la linea poco sotto la sua velocit&agrave;: cos&igrave; la coda si forma nel router, dove pu&ograve; scegliere l'ordine, e non nel modem del provider.</div>

<div class="gm-bar" id="gm_bar"></div>
<div id="gm_warn"></div>

<div class="gm-tiles">
	<div class="gm-tile gm-n" id="gm_t_state"></div>
	<div class="gm-tile gm-c" id="gm_t_dn"></div>
	<div class="gm-tile gm-c" id="gm_t_up"></div>
	<div class="gm-tile gm-n" id="gm_t_game"></div>
</div>

<div class="gm-h"><span data-t="h_flows">Partite in corso (traffico con priorit&agrave; Gioco)</span><span id="gm_flows_more" class="gm-legend" style="font-weight:normal"></span></div>
<div id="gm_flows_wrap" class="gm-scroll">
<table width="100%" border="1" align="center" cellpadding="4" cellspacing="0" bordercolor="#6b8fa3" class="FormTable_table gm-t">
<thead><tr data-t="th_flows"><th style="text-align:left">Dispositivo</th><th>Server</th><th>Porta server</th><th>Porta locale</th><th>Download</th><th>Upload</th><th>Riconosciuta da</th></tr></thead>
<tbody id="gm_flows"></tbody>
</table>
</div>

<div class="gm-h" data-t="h_cls">Classi di priorit&agrave;</div>
<table width="100%" border="1" align="center" cellpadding="4" cellspacing="0" bordercolor="#6b8fa3" class="FormTable_table gm-t">
<tr data-t="th_cls"><th style="text-align:left">Classe</th><th>Ordine</th><th>Garantita &darr;/&uarr;</th><th>Massimo</th><th style="text-align:left">Download ora</th><th>Upload ora</th><th>Scartati</th></tr>
<tbody id="gm_cls"></tbody>
</table>
<div class="gm-legend" data-t="lg_cls">Quando la linea &egrave; piena passa prima la classe con l'ordine pi&ugrave; basso. Una classe pu&ograve; usare la banda che le altre non usano
(tranne <b>Bassa</b>, che ha un tetto). I pacchetti scartati sono normali sulle classi Normale e Bassa: &egrave; cos&igrave; che il router rallenta i download.</div>

<div class="gm-h"><span data-t="h_set">Impostazioni</span> <span id="gm_dirty" class="gm-note" style="display:none" data-t="dirty">&#9888; Modifiche non applicate</span></div>
<table width="100%" border="1" align="center" cellpadding="4" cellspacing="0" bordercolor="#6b8fa3" class="FormTable">
<tr>
	<th width="30%" data-t="th_mode">Modo</th>
	<td class="gm-modes">
		<label><input type="radio" name="gm_mode" value="auto" onchange="markDirty()"> <b data-t="m_auto">Automatico</b> <small data-t="m_auto_d">&ndash; si attiva quando inizi a giocare, si spegne <span id="gm_hold">90</span> s dopo la fine della partita</small></label>
		<label><input type="radio" name="gm_mode" value="always" onchange="markDirty()"> <b data-t="m_always">Sempre attivo</b> <small data-t="m_always_d">&ndash; priorit&agrave; e limite della linea sempre accesi</small></label>
		<label><input type="radio" name="gm_mode" value="off" onchange="markDirty()"> <b data-t="m_off">Spento</b></label>
	</td>
</tr>
<tr>
	<th data-t="th_speed">Velocit&agrave; della linea</th>
	<td>&darr; <input type="text" id="gm_down" class="input_6_table" maxlength="5" onchange="markDirty()"> Mbps &nbsp;
		&uarr; <input type="text" id="gm_up" class="input_6_table" maxlength="5" onchange="markDirty()"> Mbps &nbsp;
		<input type="button" class="button_gen" style="min-width:0;padding:0 8px;height:24px" value="Usa Monitor Linea" data-t="b_netmon" onclick="useNetmon()">
		<div class="gm-legend" data-t="lg_speed">Quella reale, da uno speed test fatto con gli altri dispositivi spenti. 0 = presa dal Monitor Linea.</div></td>
</tr>
<tr>
	<th data-t="th_pct">Limite della linea</th>
	<td><select id="gm_pct" class="input_option" onchange="markDirty()"></select><span data-t="t_pct"> della velocit&agrave;</span>
		<div class="gm-legend" data-t="lg_pct">Pi&ugrave; basso = ping pi&ugrave; stabile quando la linea &egrave; piena, ma download un po' pi&ugrave; lenti mentre giochi.
		Se durante un download pesante il ping sale ancora, abbassalo a 85% o 80%.</div></td>
</tr>
<tr>
	<th data-t="th_games">Giochi</th>
	<td><div class="gm-prof" id="gm_prof"></div>
		<div class="gm-legend" data-t="lg_games">Le porte dei giochi scelti hanno priorit&agrave; Gioco dal primo pacchetto.</div></td>
</tr>
<tr>
	<th data-t="th_autodet">Rilevamento automatico</th>
	<td><label style="color:#FFF"><input type="checkbox" id="gm_autodet" onchange="markDirty()"><span data-t="t_autodet"> riconosci le partite anche dei giochi non in elenco</span></label>
		<div class="gm-legend" data-t="lg_autodet">Un flusso UDP verso Internet con traffico nei due sensi tra 1,5 e 150 KB/s &egrave; trattato come partita (vale anche per le chat vocali,
		es. Discord). VPN, Zoom e Google Meet sono esclusi. Se il Geo-Filter &egrave; attivo, il server della partita che rileva lui ha sempre priorit&agrave;.</div></td>
</tr>
<tr>
	<th data-t="th_ports">Porte personalizzate</th>
	<td><input type="text" id="gm_ports" class="input_32_table" maxlength="200" placeholder="r:30000-45000,l:3074" onchange="markDirty()">
		<div class="gm-legend" data-t="lg_ports"><b>r:</b> porta del server, <b>l:</b> porta del dispositivo, separate da virgole. Solo UDP.</div></td>
</tr>
<tr>
	<th data-t="th_lomax">Bassa priorit&agrave;: massimo</th>
	<td><select id="gm_lomax" class="input_option" onchange="markDirty()"></select><span data-t="t_lomax"> della linea</span>
		<div class="gm-legend" data-t="lg_lomax">Banda massima dei dispositivi a priorit&agrave; Bassa mentre il Game Mode &egrave; attivo (es. TV, PC che scarica).</div></td>
</tr>
</table>

<div class="gm-h" data-t="h_devs">Dispositivi</div>
<table width="100%" border="1" align="center" cellpadding="4" cellspacing="0" bordercolor="#6b8fa3" class="FormTable_table gm-t">
<tr data-t="th_devs"><th style="text-align:left">Nome</th><th>IP</th><th>Da gioco</th><th>Priorit&agrave; del resto del traffico</th></tr>
<tbody id="gm_devs"><tr><td colspan="4" class="gm-empty">Caricamento&hellip;</td></tr></tbody>
</table>
<div class="gm-legend" data-t="lg_devs"><b>Da gioco</b>: solo questi dispositivi vengono controllati per le partite (nessuno spuntato = tutti).
<b>Priorit&agrave;</b>: Alta per chi non deve rallentare (es. PC in smart working), Bassa per chi scarica tanto. La partita ha comunque la precedenza su tutto.
Per avere un IP fisso, assegnalo in <i>LAN &gt; DHCP Server</i>.</div>

<div class="apply_gen">
	<input type="button" class="button_gen" value="Applica" data-t="b_apply" onclick="applySettings();">
</div>
<div class="gm-note" style="margin-top:8px" data-t="note_hw">Mentre il Game Mode &egrave; attivo l'accelerazione hardware (NAT acceleration) viene spenta, perch&eacute; i pacchetti accelerati
saltano le code: il processore del router lavora di pi&ugrave;. In modo Automatico si riaccende a fine partita. Funziona con la QoS del router spenta.</div>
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
