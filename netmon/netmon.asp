<!DOCTYPE html PUBLIC "-//W3C//DTD XHTML 1.0 Transitional//EN" "http://www.w3.org/TR/xhtml1/DTD/xhtml1-transitional.dtd">
<html xmlns="http://www.w3.org/1999/xhtml">
<head>
<meta http-equiv="X-UA-Compatible" content="IE=Edge"/>
<meta http-equiv="Content-Type" content="text/html; charset=utf-8" />
<meta http-equiv="Pragma" content="no-cache">
<meta http-equiv="Expires" content="-1">
<link rel="shortcut icon" href="images/favicon.png">
<link rel="icon" href="images/favicon.png">
<title>Monitor Linea</title>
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
.nm-bar { display: flex; align-items: center; gap: 8px; margin: 8px 0; flex-wrap: wrap; color: #FFF; }
.nm-stat { display: inline-block; padding: 3px 9px; border-radius: 10px; font-weight: bold; background: #2b373b; color: #FFF; }
.nm-ok { background: #1f7a3d; } .nm-bad { background: #7a1f1f; } .nm-warn { background: #6b5a14; } .nm-game { background: #005f73; }
.nm-tiles { display: grid; grid-template-columns: repeat(3, 1fr); gap: 8px; margin: 8px 0; }
.nm-tile { background: #2b373b; border-radius: 6px; padding: 8px 10px; border-left: 4px solid #555; color: #FFF; min-height: 62px; }
.nm-tile .l { font-size: 11px; color: #9fb3b9; text-transform: uppercase; letter-spacing: .4px; }
.nm-tile .v { font-size: 24px; font-weight: bold; margin: 2px 0; font-variant-numeric: tabular-nums; }
.nm-tile .v small { font-size: 13px; font-weight: normal; color: #cfd8dc; }
.nm-tile .s { font-size: 11px; color: #cfd8dc; }
.nm-g { border-left-color: #2ecc71; } .nm-y { border-left-color: #f1c40f; } .nm-r { border-left-color: #e74c3c; } .nm-n { border-left-color: #555; }
.nm-chart { position: relative; clear: both; background: var(--tile); border: 1px solid var(--line); border-radius: 12px; overflow: hidden; margin: 6px 0 2px 0; }
.nm-chart canvas { display: block; width: 100%; }
.nm-tip { position: absolute; pointer-events: none; background: rgba(14,20,23,.93); border: 1px solid rgba(255,255,255,.2); color: var(--ink);
  font-size: 11px; padding: 5px 9px; border-radius: 8px; white-space: nowrap; display: none; z-index: 5; }
.nm-legend { color: var(--muted); font-size: 11px; margin: 2px 0 6px 0; }
.nm-legend span { display: inline-block; margin-right: 12px; cursor: pointer; user-select: none; }
.nm-legend span.off { opacity: .35; }
.nm-legend span.nm-x { display: inline; margin: 0; cursor: inherit; }
.nm-legend i { display: inline-block; width: 12px; height: 3px; vertical-align: middle; margin-right: 4px; }
.nm-h { color: #FFF; font-weight: bold; margin: 14px 0 4px 0; font-size: 13px; }
.nm-h .r { float: right; font-weight: normal; }
.nm-rng { height: 26px; padding: 0 11px; font: 600 11px inherit; font-family: inherit; border: 1px solid var(--ctl); background: var(--surface); color: var(--ink-2); cursor: pointer; border-radius: 13px; }
.nm-rng:hover { color: #fff; }
.nm-rng.on { background: var(--ctl-on); border-color: var(--accent); color: #fff; }
table.nm-t td, table.nm-t th { text-align: center; padding: 4px; }
/* tabella partite: 10 righe visibili, le altre con la barra di scorrimento (altezza da renderMatches) */
.nm-scroll { position: relative; overflow-y: auto; }
.nm-scroll thead th { position: sticky; top: 0; z-index: 1; background: #4D595D; }
.nm-advice { background: #2b373b; border-left: 3px solid #00e1ff; border-radius: 4px; padding: 8px 10px; color: #FFF; margin: 8px 0; line-height: 1.5; }
.nm-pill { display: inline-block; padding: 1px 6px; border-radius: 8px; font-size: 11px; color: #FFF; }
.nm-meter { display: inline-block; height: 4px; background: var(--dn); border-radius: 2px; vertical-align: middle; }
.nm-note { color: #FFCC00; font-size: 12px; }
.nm-empty { color: #9fb3b9; padding: 10px; text-align: center; }
/* riquadro "Server partita" cliccabile (traceroute) e finestra del traceroute */
.nm-click { cursor: pointer; }
.nm-click:hover { outline: 1px solid #00e1ff; }
.nm-trc { float: right; font-size: 10px; text-transform: none; letter-spacing: 0; color: #00e1ff; }
.nm-modal { position: fixed; left: 0; top: 0; right: 0; bottom: 0; background: rgba(0,0,0,.55); z-index: 9999;
  display: flex; align-items: flex-start; justify-content: center; padding-top: 80px; }
.nm-modal-box { background: #2b373b; border: 1px solid #6b8fa3; border-radius: 10px; padding: 6px 16px 14px; width: 560px;
  max-width: calc(100vw - 32px); max-height: calc(100vh - 120px); overflow: auto; color: #FFF; }
.nm-modal-box tr.nm-last td { color: #2ecc71; font-weight: bold; }
.nm-spin { display: inline-block; width: 10px; height: 10px; border: 2px solid #00e1ff; border-right-color: transparent;
  border-radius: 50%; vertical-align: -1px; animation: nm-spin .8s linear infinite; }
@keyframes nm-spin { to { transform: rotate(360deg); } }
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
.ax .nm-trc { color: var(--accent); }
.ax .nm-tile.nm-click:hover { border-color: var(--accent) !important; outline: 0; }
.ax .nm-modal-box { background: var(--surface); border-color: var(--line); color: var(--ink); }
.ax .nm-spin { border-color: var(--accent); border-right-color: transparent; }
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
.ax .gm-scroll, .ax .nm-scroll { border-radius: 12px; }
.ax .gm-scroll thead th, .ax .nm-scroll thead th { background: var(--tile) !important; }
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
/* lingua: italiano se l'interfaccia del router e' in italiano, altrimenti inglese
   (?lang=it / ?lang=en nell'indirizzo per forzarla) */
var NM_LANG = "<% nvram_get("preferred_lang"); %>", nm_lq = location.search.match(/[?&]lang=(\w+)/);
if (nm_lq) NM_LANG = nm_lq[1];
var NM_IT = /^it/i.test(NM_LANG);
function LT(it, en) { return NM_IT ? it : en; }
/* testi fissi della pagina in inglese, per gli elementi con data-t (l'italiano e' scritto nell'HTML) */
var NM_EN = {
	title: "Game - Line Monitor",
	desc: "Real-time ping and jitter to your ISP, the Internet and the game server. When ping rises, the router records a " +
		"<b>lag event</b> and shows its cause and the device that was using the line.",
	h_live: "Last 5 minutes", gw: "ISP gateway", srv: "Game server", lg_down: "Download (Mbps, right axis)",
	lg_lost: "packet lost", lg_thr: "lag threshold", loading: "Loading&hellip;",
	h_talk: "Devices using the line now", dev: "Device", traffic: "Traffic",
	h_events: "Lag events", when: "When", duration: "Duration", cause: "Cause", bw: "Max bandwidth &darr;/&uarr; (Mbps)",
	topdev: "Most active device", match: "Match",
	h_matches: "Matches", start: "Start", avgping: "Avg ping", loss: "Loss",
	h_hist: "History", r1: "1 hour", r6: "6 hours", r24: "24 hours", hist_empty: "History fills in one minute at a time.",
	inet_avg: "Internet avg", inet_max: "Internet max", gw_avg: "Gateway avg", pct_lost: "% loss", down_avg: "Download avg",
	h_prof: "When the line is worst", d7: "7 days", d30: "30 days",
	h_set: "Settings", dirty: "&#9888; Changes not applied",
	s_on: "Monitoring enabled", s_dev: "Gaming device",
	s_dev_h: "Used to detect the game server. If Geo-Filter is active, the server it detects is used.",
	s_target: "Internet target", s_target_h: "Always-reachable IP used to measure the line (1.1.1.1 Cloudflare, 8.8.8.8 Google).",
	s_gw: "ISP gateway", s_gw_h: "<b>auto</b> = first hop outside your home (if the router is behind a modem, the hop after the modem).",
	s_thr: "Lag threshold", s_thr_u: "ms above idle ping",
	s_ivl: "Ping interval", s_ivl_h: "How often to ping the gateway, the Internet and the game server. Longer intervals send less " +
		"traffic but react later: a lag event opens after 3 high pings.",
	iv1: "every second", iv5: "every 5 seconds", iv30: "every 30 seconds", iv60: "every minute", iv120: "every 2 minutes",
	tr_title: "Route to", tr_close: "Close",
	s_speed: "Line speed", s_speed_h: "0 = estimated from the peak seen in the last 24 hours. Used to tell when the line is saturated.",
	b_apply: "Apply", b_csv: "Download 24h CSV", b_csv1: "Download 1h CSV", tt_csv1: "Last hour, one row per second", b_clear: "Clear history",
	note: "The router pings the gateway, the Internet and the game server at the chosen interval. Many game servers do not answer ping: " +
		"in that case the router measures the last hop of the route that answers (value with \"~\", a little lower than the real ping). " +
		"Click the \"Game server\" tile to see the route (traceroute) to the server."
};
function applyLang() {
	if (NM_IT) return;
	document.title = "Line Monitor";
	[].forEach.call(document.querySelectorAll("[data-t]"), function (e) {
		var t = NM_EN[e.getAttribute("data-t")];
		if (t === undefined) return;
		if (e.tagName === "INPUT") e.value = t; else if (e.tagName === "OPTION") e.text = t; else e.innerHTML = t;
	});
	[].forEach.call(document.querySelectorAll("[data-t-title]"), function (e) { e.title = NM_EN[e.getAttribute("data-t-title")] || e.title; });
}
var NM_URL = { status: "/user/netmon/status.js", hist: "/user/netmon/history.js", hourly: "/user/netmon/hourly.js", sec: "/user/netmon/seconds.js",
	trace: "/user/netmon/trace.js" };
var NM_CAUSES = {
	bloat_down: { t: LT("Linea satura in download", "Line saturated (download)"), c: "#e67e22" },
	bloat_up:   { t: LT("Linea satura in upload", "Line saturated (upload)"), c: "#e74c3c" },
	isp:        { t: LT("Rete del provider", "ISP network"), c: "#9b59b6" },
	net:        { t: LT("Oltre il provider", "Beyond the ISP"), c: "#3498db" }
};
/* impostazioni: id del campo, chiave netmon_*, valore predefinito (gli stessi di setting() in netmon.sh) */
var NM_FIELDS = [["nm_dev", "dev", ""], ["nm_target", "target", "1.1.1.1"], ["nm_gw", "gw", "auto"],
                 ["nm_thr", "thr", "30"], ["nm_down", "down", "0"], ["nm_up", "up", "0"], ["nm_ivl", "ivl", "1"]];
var C = { gw: "#90a4ae", inet: "#00e1ff", match: "#ff9f43", down: "#2ecc71", up: "#b388ff", loss: "#e74c3c", grid: "#3d4a4f", text: "#93a9b1" };	/* grid and text: the skin's line and muted (axTheme sets the ROG ones) */
var st = null, hist = null, hourly = null, names = {}, lastStatT = 0, lastStatChange = 0, histRange = 24, profDays = 7;
var liveOn = { gw: true, inet: true, match: true, down: true, up: true };
var tableKey = "", devKey = "";

function gs(k, d) { var v = custom_settings["netmon_" + k]; return (v === undefined || v === "") ? d : String(v); }
function el(id) { return document.getElementById(id); }
function esc(s) { return String(s).replace(/[&<>"']/g, function (c) { return "&#" + c.charCodeAt(0) + ";"; }); }
function isIP(s) { return /^(\d{1,3}\.){3}\d{1,3}$/.test(s) && s.split(".").every(function (o) { return +o <= 255; }); }
function pad(n) { return (n < 10 ? "0" : "") + n; }
function hm(t) { var d = new Date(t * 1000); return pad(d.getHours()) + ":" + pad(d.getMinutes()); }
function hms(t) { var d = new Date(t * 1000); return hm(t) + ":" + pad(d.getSeconds()); }
function dayhm(t) {
	var d = new Date(t * 1000), n = new Date();
	if (d.toDateString() === n.toDateString()) return LT("oggi ", "today ") + hm(t);
	var y = new Date(n.getTime() - 86400000);
	if (d.toDateString() === y.toDateString()) return LT("ieri ", "yesterday ") + hm(t);
	return pad(d.getDate()) + "/" + pad(d.getMonth() + 1) + " " + hm(t);
}
function dur(s) { s = Math.max(0, Math.round(s)); if (s < 60) return s + " s"; if (s < 3600) return Math.floor(s / 60) + " min " + pad(s % 60) + " s"; return Math.floor(s / 3600) + " h " + pad(Math.floor(s % 3600 / 60)) + " min"; }
function mbps(k) { k = k || 0; return k >= 10000 ? (k / 1000).toFixed(0) : (k / 1000).toFixed(1); }
function rate(bps) { bps = bps || 0; var k = bps * 8 / 1000; return k >= 1000 ? (k / 1000).toFixed(1) + " Mbps" : k.toFixed(0) + " kbps"; }
function ms(v) { return (v === null || v === undefined) ? "&ndash;" : (v < 0 ? LT("perso", "lost") : (v < 10 ? v.toFixed(1) : Math.round(v)) + " ms"); }
function f1(v, unit) { return (v === null || v === undefined) ? "&ndash;" : v.toFixed(1) + " " + unit; }
/* nome del dispositivo: dalla tabella DHCP attuale, altrimenti quello salvato con l'evento */
function devName(ip, saved) { return esc(names[ip] || saved || ip); }
function sub(t) { return "<br><span style='color:var(--muted);font-size:11px'>" + esc(t) + "</span>"; }

/* Statistiche di una colonna dei campioni (-1 = perso, null = non misurato).
   Stessa definizione di AWK_STATS in netmon.sh: se cambi una, cambia l'altra. */
function stats(arr) {
	var n = 0, lost = 0, sum = 0, c = 0, j = 0, jn = 0, pv = null, mn = null;
	arr.forEach(function (v) {
		if (v === null) return;
		n++;
		if (v < 0) { lost++; return; }
		c++; sum += v;
		if (mn === null || v < mn) mn = v;
		if (pv !== null) { j += Math.abs(v - pv); jn++; }
		pv = v;
	});
	return { avg: c ? sum / c : null, jit: jn ? j / jn : null, loss: n ? lost * 100 / n : null, min: mn };
}

/* ------------------------------------------------------------------
   Canvas: dimensioni con devicePixelRatio e griglia orizzontale
   ------------------------------------------------------------------ */
function setupCanvas(cv, W, H) {
	var dpr = window.devicePixelRatio || 1;
	if (cv.width !== W * dpr || cv.height !== H * dpr) { cv.width = W * dpr; cv.height = H * dpr; }
	cv.style.width = W + "px"; cv.style.height = H + "px";
	var g = cv.getContext("2d"); g.setTransform(dpr, 0, 0, dpr, 0, 0); g.clearRect(0, 0, W, H);
	g.font = "10px Arial"; g.lineWidth = 1;
	return g;
}
/* 4 righe orizzontali con le etichette dell'asse sinistro (e destro, se maxR) */
function drawYGrid(g, L, T, pw, ph, maxL, unitL, maxR, unitR) {
	for (var i = 0; i <= 4; i++) {
		var y = T + ph * i / 4;
		g.strokeStyle = C.grid; g.beginPath(); g.moveTo(L, y + .5); g.lineTo(L + pw, y + .5); g.stroke();
		g.fillStyle = C.text; g.textAlign = "right"; g.fillText(Math.round(maxL * (4 - i) / 4) + (i === 0 ? " " + unitL : ""), L - 4, y + 3);
		if (maxR) { g.textAlign = "left"; var rv = maxR * (4 - i) / 4; g.fillText((rv >= 10 ? Math.round(rv) : rv.toFixed(1)) + (i === 0 ? " " + unitR : ""), L + pw + 4, y + 3); }
	}
}

/* ------------------------------------------------------------------
   Grafico: serie a linee (asse sinistro, ms) e aree (asse destro, Mbps),
   segni rossi per i pacchetti persi, tooltip al passaggio del mouse.
   Tutte le serie hanno gli stessi istanti (stesse righe di dati), quindi
   il tooltip usa lo stesso indice per tutte.
   Il grafico viene disegnato una volta in un canvas nascosto: al passaggio
   del mouse si copia l'immagine e si aggiungono solo cursore e tooltip.
   ------------------------------------------------------------------ */
function Chart(id, h) {
	this.wrap = el(id);
	this.cv = document.createElement("canvas");
	this.layer = document.createElement("canvas");
	this.tip = document.createElement("div"); this.tip.className = "nm-tip";
	this.wrap.appendChild(this.cv); this.wrap.appendChild(this.tip);
	this.h = h; this.cfg = null; this.hover = null; this.raf = 0;
	var self = this;
	this.cv.addEventListener("mousemove", function (e) { self.hover = e.clientX - self.cv.getBoundingClientRect().left; self.queue(); });
	this.cv.addEventListener("mouseleave", function () { self.hover = null; self.tip.style.display = "none"; self.queue(); });
}
Chart.prototype.queue = function () {
	var self = this;
	if (!this.raf) this.raf = requestAnimationFrame(function () { self.raf = 0; self.overlay(); });
};
Chart.prototype.set = function (cfg) { this.cfg = cfg; this.draw(); };
Chart.prototype.draw = function () {
	var cfg = this.cfg; if (!cfg) return;
	var W = this.wrap.clientWidth || 740, H = this.h, g = setupCanvas(this.layer, W, H);
	var L = 42, R = cfg.right ? 46 : 10, T = 10, B = 22, pw = W - L - R, ph = H - T - B;
	var t0 = cfg.t0, t1 = cfg.t1; if (t1 <= t0) t1 = t0 + 1;
	var maxL = 20, maxR = 1;
	cfg.series.forEach(function (s) {
		if (s.hidden || s.bars) return;
		s.data.forEach(function (p) { if (p[1] === null || p[1] < 0) return; if (s.axis === "R") maxR = Math.max(maxR, p[1]); else maxL = Math.max(maxL, p[1]); });
	});
	function nice(v) { var e = Math.pow(10, Math.floor(Math.log(v) / Math.LN10)), f = v / e; return (f <= 1 ? 1 : f <= 2 ? 2 : f <= 4 ? 4 : f <= 8 ? 8 : 10) * e; }
	maxL = nice(maxL * 1.1); maxR = nice(maxR * 1.1);
	function X(t) { return L + (t - t0) / (t1 - t0) * pw; }
	function YL(v) { return T + ph - v / maxL * ph; }
	function YR(v) { return T + ph - v / maxR * ph; }
	drawYGrid(g, L, T, pw, ph, maxL, "ms", cfg.right ? maxR : 0, "Mb");
	var step = cfg.xstep;
	g.textAlign = "center"; g.fillStyle = C.text;
	for (var tx = Math.ceil(t0 / step) * step; tx <= t1; tx += step) {
		var x = X(tx); g.strokeStyle = C.grid; g.beginPath(); g.moveTo(x + .5, T); g.lineTo(x + .5, T + ph); g.stroke();
		g.fillText(cfg.xfmt(tx), x, H - 6);
	}
	if (cfg.thr) {   /* soglia di lag */
		g.strokeStyle = "rgba(231,76,60,.6)"; g.setLineDash([4, 4]); g.beginPath(); g.moveTo(L, YL(cfg.thr) + .5); g.lineTo(L + pw, YL(cfg.thr) + .5); g.stroke(); g.setLineDash([]);
	}
	cfg.series.forEach(function (s) {
		if (s.hidden) return;
		var Y = s.axis === "R" ? YR : YL, prev = null;
		if (s.bars) {
			g.fillStyle = s.color;
			s.data.forEach(function (p) { if (p[1] > 0) { var hh = Math.max(1, p[1] / 100 * ph * 2); g.fillRect(X(p[0]) - 1, T + ph - hh, 2, hh); } });
			return;
		}
		if (s.fill) {
			g.fillStyle = s.fill; g.beginPath();
			s.data.forEach(function (p, k) { var x = X(p[0]); if (!k) g.moveTo(x, T + ph); g.lineTo(x, Y(Math.max(0, p[1] || 0))); prev = x; });
			if (prev !== null) { g.lineTo(prev, T + ph); g.closePath(); g.fill(); }
			prev = null;
		}
		g.strokeStyle = s.color; g.lineWidth = s.width || 1.5; g.setLineDash(s.dash || []); g.beginPath();
		s.data.forEach(function (p) {
			/* null = non misurato (es. secondi tra un ping e l'altro): la linea continua
			   se il punto successivo arriva entro cfg.gap; un ping perso la interrompe */
			if (p[1] === null) return;
			if (p[1] < 0) { prev = null; return; }
			if (prev === null || p[0] - prev > cfg.gap) g.moveTo(X(p[0]), Y(p[1])); else g.lineTo(X(p[0]), Y(p[1]));
			prev = p[0];
		});
		g.stroke(); g.setLineDash([]); g.lineWidth = 1;
		if (s.lossMarks) {
			g.fillStyle = C.loss;
			s.data.forEach(function (p) { if (p[1] !== null && p[1] < 0) g.fillRect(X(p[0]) - 1, T + ph - 6, 2, 6); });
		}
	});
	this.geo = { W: W, H: H, L: L, T: T, pw: pw, ph: ph, t0: t0, t1: t1 };
	this.overlay();
};
Chart.prototype.overlay = function () {
	var cfg = this.cfg, G = this.geo; if (!cfg || !G) return;
	var g = setupCanvas(this.cv, G.W, G.H);
	g.setTransform(1, 0, 0, 1, 0, 0); g.drawImage(this.layer, 0, 0);
	var dpr = window.devicePixelRatio || 1; g.setTransform(dpr, 0, 0, dpr, 0, 0);
	var ref = cfg.series[0].data;
	if (this.hover === null || this.hover < G.L || this.hover > G.L + G.pw || !ref.length) return;
	/* punto piu' vicino (ricerca binaria: i dati sono in ordine di tempo) */
	var th = G.t0 + (this.hover - G.L) / G.pw * (G.t1 - G.t0), lo = 0, hi = ref.length - 1;
	while (lo < hi) { var mid = (lo + hi) >> 1; if (ref[mid][0] < th) lo = mid + 1; else hi = mid; }
	if (lo > 0 && th - ref[lo - 1][0] < ref[lo][0] - th) lo--;
	var tt = ref[lo][0], xh = G.L + (tt - G.t0) / (G.t1 - G.t0) * G.pw, lines = ["<b>" + cfg.tipfmt(tt) + "</b>"];
	g.strokeStyle = "rgba(255,255,255,.5)"; g.beginPath(); g.moveTo(xh + .5, G.T); g.lineTo(xh + .5, G.T + G.ph); g.stroke();
	cfg.series.forEach(function (s) {
		if (s.hidden) return;
		var v = s.data[lo][1];
		lines.push("<span style='color:" + s.color + "'>&#9632;</span> " + s.label + ": " + (s.axis === "R" ? f1(v, "Mbps") : (s.bars ? f1(v, "%") : ms(v))));
	});
	this.tip.innerHTML = lines.join("<br>"); this.tip.style.display = "block";
	var tw = this.tip.offsetWidth;
	this.tip.style.left = (xh + 12 + tw > G.W ? xh - tw - 12 : xh + 12) + "px"; this.tip.style.top = (G.T + 4) + "px";
};

var liveChart, histChart;

/* ------------------------------------------------------------------
   Caricamento dati
   ------------------------------------------------------------------ */
function loadScript(url, cb, err) {
	var s = document.createElement("script");
	s.src = url + "?_=" + Date.now();
	s.onload = function () { s.parentNode.removeChild(s); cb(); };
	s.onerror = function () { s.parentNode.removeChild(s); if (err) err(); };
	document.head.appendChild(s);
}
/* la richiesta successiva parte solo quando la precedente e' finita */
function loadStatus() {
	loadScript(NM_URL.status, function () {
			/* un errore nel disegno non deve fermare gli aggiornamenti */
			try { if (window.nm_status) render(window.nm_status); }
			catch (e) { if (window.console) console.error("render:", e); }
			finally { setTimeout(loadStatus, 2000); }
		},
		function () { el("nm_daemon").innerHTML = "<span class='nm-stat nm-bad'>" + LT("Daemon non attivo", "Daemon not running") + "</span>"; setTimeout(loadStatus, 5000); });
}
function loadHistory() {
	loadScript(NM_URL.hist, function () { if (window.nm_hist) { hist = window.nm_hist; renderHistory(); } });
}
function loadHourly() {
	loadScript(NM_URL.hourly, function () { if (window.nm_hourly) { hourly = window.nm_hourly; renderProfile(); } });
}

/* ------------------------------------------------------------------
   Riquadri
   ------------------------------------------------------------------ */
function cls(v, base, thr) {
	if (v === null || v === undefined) return "nm-n";
	if (v < 0) return "nm-r";
	if (!base) return "nm-g";
	return v <= base + thr / 2 ? "nm-g" : (v <= base + thr ? "nm-y" : "nm-r");
}
function pctCls(p, sat) { return p >= sat ? "nm-r" : (p >= sat * 2 / 3 ? "nm-y" : "nm-g"); }
function lossCls(p) { return p === null ? "nm-n" : (p === 0 ? "nm-g" : (p < 2 ? "nm-y" : "nm-r")); }
function tile(id, label, value, subtxt, c) {
	var e = el(id);
	e.className = "nm-tile " + c;
	e.innerHTML = "<div class='l'>" + label + "</div><div class='v'>" + value + "</div><div class='s'>" + subtxt + "</div>";
}
function bwTile(s, id, label, k, cap) {
	var last = s.samples[s.samples.length - 1], p = last ? last[k] * 100 / cap : 0;
	tile(id, label, last ? mbps(last[k]) + " <small>Mbps</small>" : "&ndash;",
		Math.round(p) + LT("% della linea (", "% of line (") + mbps(cap) + " Mbps" + (s.cap.auto ? LT(", stimata", ", estimated") : "") + ")", pctCls(p, s.sat || 60));
}

/* ultimo ping misurato della colonna k (dall'orario from in poi), null se nessuno */
function lastPing(sm, k, from) {
	for (var i = sm.length - 1; i >= 0 && sm[i][0] >= (from || 0); i--) if (sm[i][k] !== null) return sm[i][k];
	return null;
}
/* ping con "~" quando e' misurato sull'ultimo salto del percorso, non sul server */
function msHop(v, hop) { return v !== null && v >= 0 && hop ? "~" + ms(v) : ms(v); }
/* salto davvero misurato: un IP (non "" = da cercare, "?" o "-" = nessun salto risponde) */
function hopIP(h) { return h && h !== "?" && h !== "-" ? h : ""; }
function hopNote(hop) {
	return "<br><span title='" + LT("Il server blocca il ping: si misura l'ultimo salto del percorso (traceroute) che risponde. Il ping vero al server &egrave; un po' pi&ugrave; alto.",
		"The server blocks ping: the last hop of the route (traceroute) that answers is measured instead. The real ping to the server is a bit higher.") + "'>~ " +
		LT("ultimo salto che risponde: ", "last hop that answers: ") + esc(hop) + "</span>";
}

/* Riquadro "Server partita": il server della partita; se blocca il ping, l'ultimo
   salto del percorso che risponde (m.hop, ping con "~"). Se non c'e' una partita
   o il salto non e' ancora noto, l'ultimo server giocato (s.last, pingato dal
   router: lui o il suo salto). Un clic apre il traceroute verso il server mostrato. */
function renderServerTile(s, sx, thr) {
	var m = s.match, L = s.last, label = LT("Server partita", "Game server"), val, sub, c = "nm-n", ip = null;
	var gf = m && m.src === "geofilter" ? LT(" &middot; da Geo-Filter", " &middot; from Geo-Filter") : "";
	function place(x) { return x.city ? " &middot; " + esc(x.city) : ""; }
	var mh = m ? hopIP(m.hop) : "";
	/* stato del server della partita che blocca il ping, prima del ping al salto */
	var mwait = m && m.hop === "-" ? LT(" non risponde al ping (nemmeno i salti del percorso)", " does not answer ping (nor do the hops of the route)")
		: LT(" non risponde al ping: cerco il percorso&hellip;", " does not answer ping: tracing the route&hellip;");
	if (m && (!m.noping || mh)) {
		var v = lastPing(s.samples, 3, m.since);
		val = msHop(v, mh); c = cls(v, sx.min, thr); ip = m.ip;
		sub = esc(m.ip) + place(m) + " &middot; jitter " + f1(sx.jit, "ms") + gf + (mh ? hopNote(mh) : "");
	} else if (L && (!m || L.ip !== m.ip)) {
		var lh = hopIP(L.hop);
		label += " &middot; " + LT("ultimo", "last");
		ip = m ? m.ip : L.ip;
		if (L.hop === "?") val = "<small>" + LT("cerco il percorso&hellip;", "tracing the route&hellip;") + "</small>";
		else if (L.hop === "-") val = "<small>" + LT("non risponde al ping", "does not answer ping") + "</small>";
		else { val = msHop(L.rtt, lh); c = L.rtt === null ? "nm-n" : cls(L.rtt, 0, thr); }
		sub = (m ? esc(m.ip) + mwait + "<br>" : "") +
			esc(L.ip) + place(L) + LT(" &middot; partita ", " &middot; match ") + dayhm(L.end) + (lh ? hopNote(lh) : "");
	} else if (m) {
		val = "<small>" + LT("non risponde al ping", "does not answer ping") + "</small>"; ip = m.ip;
		sub = esc(m.ip) + place(m) + gf + (m.hop === "-" ? "" : "<br>" + LT("cerco il percorso&hellip;", "tracing the route&hellip;"));
	} else {
		val = "<small>" + LT("nessuna partita", "no match") + "</small>";
		sub = s.dev ? LT("dispositivo ", "device ") + devName(s.dev) : LT("imposta il dispositivo da gioco qui sotto", "set the gaming device below");
	}
	if (ip) label += "<span class='nm-trc'>tracert &rsaquo;</span>";
	tile("nm_t_mt", label, val, sub, c + (ip ? " nm-click" : ""));
	var e = el("nm_t_mt");
	e.setAttribute("data-ip", ip || "");
	e.title = ip ? LT("Clic: percorso (traceroute) verso ", "Click: route (traceroute) to ") + ip : "";
}

/* ------------------------------------------------------------------
   Traceroute: l'IP viaggia nel nome dell'evento (restart_netmontrace_<ip>),
   senza salvare impostazioni; il router scrive trace.js un salto alla volta.
   La richiesta si ricorda in sessionStorage: se la pagina si ricarica
   dopo l'invio del modulo, la finestra si riapre da sola.
   ------------------------------------------------------------------ */
var traceGen = 0, TRACE_MS = 45000;
function startTrace(ip) {
	if (!isIP(ip)) return;
	var req = { ip: ip, rt: st ? st.time : 0, pc: Date.now() };
	try { sessionStorage.setItem("nm_trace", JSON.stringify(req)); } catch (e) {}
	pollTrace(req);
	var gen = traceGen;
	submitSettings("restart_netmontrace_" + ip, true, function (err) {
		if (gen !== traceGen) return;     /* finestra chiusa o richiesta piu' nuova */
		traceGen++;
		try { sessionStorage.removeItem("nm_trace"); } catch (e) {}
		el("nm_trace_state").innerHTML = err === "login"
			? LT("Sessione del router scaduta: ricarica la pagina, accedi e riprova.", "The router session has expired: reload the page, log in and try again.")
			: LT("Il router non ha accettato la richiesta: ricarica la pagina e riprova.", "The router did not accept the request: reload the page and try again.");
	});
}
function pollTrace(req) {
	var gen = ++traceGen;              /* una richiesta piu' nuova o la chiusura fermano questo giro */
	showTrace(req.ip, null, false);
	function next(t) {
		if (Date.now() - req.pc < TRACE_MS) setTimeout(poll, 1000);
		else showTrace(req.ip, t, true);
	}
	function poll() {
		if (gen !== traceGen) return;
		loadScript(NM_URL.trace, function () {
			if (gen !== traceGen) return;
			var t = window.nm_trace, mine = t && t.ip === req.ip && t.time >= req.rt - 3;
			if (mine) showTrace(req.ip, t, false);
			if (mine && t.done) { try { sessionStorage.removeItem("nm_trace"); } catch (e) {} return; }
			next(mine ? t : null);
		}, function () { if (gen === traceGen) next(null); });
	}
	poll();
}
function showTrace(ip, t, timedOut) {
	el("nm_trace").style.display = "";
	el("nm_trace_ip").innerHTML = esc(ip);
	var rows = t && t.hops.length ? t.hops.map(function (h) {
		var last = h[1] === ip;
		return "<tr" + (last ? " class='nm-last'" : "") + "><td>" + h[0] + "</td><td style='text-align:left'>" + (h[1] ? esc(h[1]) : "* * *") +
			(h[3] ? sub(h[3]) : "") + "</td><td>" + ms(h[2]) + "</td></tr>";
	}).join("") : "";
	var state;
	if (t && t.done) {
		var arrived = t.hops.some(function (h) { return h[1] === ip; });
		state = arrived ? LT("Arrivato al server in ", "Reached the server in ") + t.hops.length + LT(" salti.", " hops.")
			: LT("Il server non risponde al traceroute: l'ultimo salto visibile &egrave; il punto pi&ugrave; vicino che si pu&ograve; misurare.",
				"The server does not answer traceroute: the last visible hop is the closest point that can be measured.");
	} else if (timedOut) {
		state = LT("Nessuna risposta dal router entro 45 s: forse &egrave; gi&agrave; in corso un altro traceroute. Riprova tra poco.",
			"No answer from the router within 45 s: another traceroute may already be running. Try again shortly.");
	} else {
		state = "<span class='nm-spin'></span> " + LT("Traceroute in corso (fino a 20 salti, circa 20 s)&hellip;", "Traceroute running (up to 20 hops, about 20 s)&hellip;");
	}
	el("nm_trace_body").innerHTML = rows || "<tr><td colspan='3' class='nm-empty'>&hellip;</td></tr>";
	el("nm_trace_state").innerHTML = state;
}
function closeTrace() {
	traceGen++;
	el("nm_trace").style.display = "none";
	try { sessionStorage.removeItem("nm_trace"); } catch (e) {}
}
function resumeTrace() {
	var req = null;
	try { req = JSON.parse(sessionStorage.getItem("nm_trace") || "null"); } catch (e) {}
	if (req && req.ip && Date.now() - req.pc < TRACE_MS) pollTrace(req);
}

function render(s) {
	st = s;
	names = {};
	s.devices.forEach(function (d) { if (d[1]) names[d[0]] = d[1]; });
	/* il daemon e' vivo se il suo orario avanza (niente confronto con l'orologio del PC) */
	var nowp = Date.now() / 1000;
	if (s.time !== lastStatT) { lastStatT = s.time; lastStatChange = nowp; }
	var alive = nowp - lastStatChange < 15;
	var badges = alive ? (s.enabled ? "<span class='nm-stat nm-ok'>" + LT("Monitoraggio attivo", "Monitoring active") + "</span>"
			: "<span class='nm-stat nm-warn'>" + LT("Monitoraggio disattivato", "Monitoring disabled") + "</span>")
		: "<span class='nm-stat nm-bad'>" + LT("Daemon fermo", "Daemon stopped") + "</span>";
	if (s.bloat) badges += " <span class='nm-stat nm-bad'>&#9888; " + LT("LAG IN CORSO", "LAG NOW") + ": ping " + s.bloat.base + " &rarr; " + s.bloat.peak + " ms " + LT("da ", "for ") + dur(s.time - s.bloat.since) + "</span>";
	else if (s.enabled && alive) badges += " <span class='nm-stat nm-ok'>" + LT("Linea stabile", "Line stable") + "</span>";
	if (s.match) badges += " <span class='nm-stat nm-game'>&#127918; " + LT("In partita da ", "In a match for ") + dur(s.time - s.match.since) + "</span>";
	el("nm_daemon").innerHTML = badges;

	/* con un intervallo di ping > 1 s i secondi senza ping valgono null: i riquadri
	   mostrano l'ultimo ping misurato, le statistiche coprono almeno 10 ping */
	var sm = s.samples, win = (s.ivl || 1) >= 30 ? 300 : 60, recent = sm.filter(function (r) { return r[0] > s.time - win; });
	function col(k) { return recent.map(function (r) { return r[k]; }); }
	var sg = stats(col(1)), si = stats(col(2)), sx = stats(col(3)), thr = s.thr, pg = lastPing(sm, 1), pi = lastPing(sm, 2);
	tile("nm_t_gw", LT("Gateway provider", "ISP gateway"), ms(pg),
		(s.gw ? esc(s.gw) + (s.gwauto ? " (auto)" : "") : LT("non trovato", "not found")) + " &middot; base " + (s.base.gw || "&ndash;") + " ms &middot; jitter " + f1(sg.jit, "ms"),
		cls(pg, s.base.gw, thr));
	tile("nm_t_in", "Internet (" + esc(s.target) + ")", ms(pi),
		"base " + (s.base.inet || "&ndash;") + " ms &middot; jitter " + f1(si.jit, "ms"), cls(pi, s.base.inet, thr));
	renderServerTile(s, sx, thr);
	var lossM = s.match && (!s.match.noping || hopIP(s.match.hop)) ? sx.loss : null, wl = win / 60 + " min";
	tile("nm_t_loss", LT("Pacchetti persi (", "Packet loss (") + wl + ")", si.loss === null ? "&ndash;" : si.loss.toFixed(1) + " <small>%</small>",
		"Internet" + (lossM !== null ? LT(" &middot; partita ", " &middot; match ") + f1(lossM, "%") : "") + " &middot; gateway " + f1(sg.loss, "%"),
		lossCls(si.loss === null ? null : Math.max(si.loss, lossM || 0)));
	bwTile(s, "nm_t_dn", "Download", 4, s.cap.down);
	bwTile(s, "nm_t_up", "Upload", 5, s.cap.up);

	renderLive(s);
	renderTalkers(s);
	/* eventi e partite cambiano di rado: tabelle ricostruite solo quando cambiano
	   (o ogni 10 minuti, per "oggi/ieri" e la finestra di 24 ore) */
	var dk = s.devices.map(function (d) { return d[0] + "=" + d[1]; }).join(",");
	if (dk !== devKey) { devKey = dk; renderDevices(s); }
	var ev = s.events, mt = s.matches;
	var key = ev.length + ":" + (ev.length ? ev[ev.length - 1][1] : 0) + ":" + mt.length + ":" + (mt.length ? mt[mt.length - 1][1] : 0) +
		":" + Math.floor(s.time / 600) + ":" + devKey;   /* anche i nomi dei dispositivi compaiono nelle tabelle */
	if (key !== tableKey) { tableKey = key; renderEvents(s); renderMatches(s); renderAdvice(s); }
}

function renderLive(s) {
	var sm = s.samples; if (!sm.length) return;
	function ser(k, div) { return sm.map(function (r) { return [r[0], div ? r[k] / div : r[k]]; }); }
	var t1 = sm[sm.length - 1][0];
	liveChart.set({
		t0: t1 - 300, t1: t1, xstep: 60, xfmt: hm, tipfmt: hms, right: true, gap: Math.max(6, (s.ivl || 1) * 2 + 1),
		thr: s.base.inet ? s.base.inet + s.thr : 0,
		series: [
			{ label: "Internet", data: ser(2), color: C.inet, width: 2, lossMarks: true, hidden: !liveOn.inet },
			{ label: "Gateway", data: ser(1), color: C.gw, hidden: !liveOn.gw },
			{ label: LT("Server partita", "Game server"), data: ser(3), color: C.match, width: 2, lossMarks: true, hidden: !liveOn.match },
			{ label: "Download", data: ser(4, 1000), color: C.down, axis: "R", fill: "rgba(46,204,113,.18)", width: 1, hidden: !liveOn.down },
			{ label: "Upload", data: ser(5, 1000), color: C.up, axis: "R", fill: "rgba(179,136,255,.18)", width: 1, hidden: !liveOn.up }
		]
	});
}

function renderHistory() {
	if (!hist) return;
	var m = hist.minutes, box = el("nm_hist_empty");
	if (!m.length) { box.style.display = ""; return; }
	box.style.display = "none";
	var t1 = m[m.length - 1][0] + 60, t0 = t1 - histRange * 3600;
	m = m.filter(function (r) { return r[0] >= t0; });
	/* minuto senza ping riusciti ma con pacchetti persi (lk = colonna dei persi): -1 interrompe la linea,
	   null (non misurato) invece la fa unire */
	function ser(k, div, lk) { return m.map(function (r) { return [r[0], r[k] === null ? (lk && r[lk] > 0 ? -1 : null) : (div ? r[k] / div : r[k])]; }); }
	histChart.set({
		t0: t0, t1: t1, xstep: histRange <= 1 ? 600 : (histRange <= 6 ? 3600 : 3 * 3600), xfmt: hm, tipfmt: dayhm, right: true, gap: 130,
		thr: st && st.base.inet ? st.base.inet + st.thr : 0,
		series: [
			{ label: LT("Internet medio", "Internet avg"), data: ser(4, 0, 7), color: C.inet, width: 2 },
			{ label: LT("Internet massimo", "Internet max"), data: ser(5, 0, 7), color: "rgba(0,225,255,.45)", width: 1, dash: [3, 3] },
			{ label: LT("Gateway medio", "Gateway avg"), data: ser(2), color: C.gw },
			{ label: LT("Server partita", "Game server"), data: ser(8, 0, 10), color: C.match, width: 2 },
			{ label: LT("Persi", "Loss"), data: ser(7), color: C.loss, bars: true },
			{ label: LT("Download medio", "Download avg"), data: ser(11, 1000), color: C.down, axis: "R", fill: "rgba(46,204,113,.15)", width: 1 }
		]
	});
}

/* Profilo per ora del giorno: media degli aggregati orari degli ultimi N giorni */
function renderProfile() {
	if (!hourly) return;
	var from = Date.now() / 1000 - profDays * 86400, H = [], n = 0;
	for (var i = 0; i < 24; i++) H.push({ p: 0, pn: 0, j: 0, jn: 0, l: 0, ln: 0, ev: 0 });
	hourly.forEach(function (r) {
		if (r[0] < from) return;
		var h = H[new Date(r[0] * 1000).getHours()]; n++;
		if (r[1] !== null) { h.p += r[1]; h.pn++; }
		if (r[3] !== null) { h.j += r[3]; h.jn++; }
		if (r[4] !== null) { h.l += r[4]; h.ln++; }
		h.ev += r[7];
	});
	var cv = el("nm_prof"), sum = el("nm_prof_sum");
	if (n < 3) { cv.style.display = "none"; sum.innerHTML = "<div class='nm-empty'>" + LT("Servono almeno 3 ore di dati: il profilo si riempie da solo con il passare dei giorni.",
		"At least 3 hours of data are needed: the profile fills in by itself over the coming days.") + "</div>"; return; }
	cv.style.display = "";
	var W = cv.parentNode.clientWidth || 740, Hh = 170, g = setupCanvas(cv, W, Hh);
	var L = 42, T = 16, pw = W - L - 10, ph = Hh - T - 22, mx = 10, bw = pw / 24;
	H.forEach(function (h) { h.avg = h.pn ? h.p / h.pn : null; h.jit = h.jn ? h.j / h.jn : null; h.loss = h.ln ? h.l / h.ln : null; if (h.avg !== null) mx = Math.max(mx, h.avg); });
	mx = Math.ceil(mx * 1.15 / 20) * 20;
	drawYGrid(g, L, T, pw, ph, mx, "ms", 0);
	var base = st && st.base.inet ? st.base.inet : null, thr = st ? st.thr : 30, best = null, worst = null;
	H.forEach(function (h, i) {
		var x = L + i * bw;
		g.fillStyle = C.text; g.textAlign = "center"; if (i % 2 === 0) g.fillText(pad(i), x + bw / 2, Hh - 6);
		if (h.avg === null) return;
		/* qualita' dell'ora: ping sopra la base, jitter e pacchetti persi */
		h.score = (base ? (h.avg - base) / thr : 0) + (h.jit || 0) / 10 + (h.loss || 0) / 2;
		g.fillStyle = h.score < .35 ? "#2ecc71" : (h.score < .8 ? "#f1c40f" : "#e74c3c");
		var bh = h.avg / mx * ph;
		g.fillRect(x + 2, T + ph - bh, bw - 4, bh);
		if (h.ev) { g.fillStyle = "#FFF"; g.fillText(h.ev + "⚠", x + bw / 2, T + ph - bh - 3); }
		if (best === null || h.score < H[best].score) best = i;
		if (worst === null || h.score > H[worst].score) worst = i;
	});
	function desc(i) { var h = H[i]; return "<b>" + pad(i) + ":00&ndash;" + pad((i + 1) % 24) + ":00</b> (" + LT("ping medio ", "avg ping ") + h.avg.toFixed(0) + " ms, jitter " + f1(h.jit, "ms") + (h.ev ? ", " + h.ev + " lag" : "") + ")"; }
	sum.innerHTML = LT("Ora migliore per giocare: ", "Best hour to play: ") + desc(best) + "<br>" + LT("Ora peggiore: ", "Worst hour: ") + desc(worst) +
		"<div class='nm-legend'>" + LT("Altezza = ping medio verso Internet &middot; colore = qualit&agrave; (ping sopra la base, jitter, pacchetti persi) &middot; &#9888; = eventi di lag",
			"Height = average ping to the Internet &middot; colour = quality (ping above baseline, jitter, packet loss) &middot; &#9888; = lag events") + "</div>";
}

/* ------------------------------------------------------------------
   Tabelle (eventi e partite arrivano dalla piu' vecchia: si invertono)
   ------------------------------------------------------------------ */
function renderTalkers(s) {
	var tb = el("nm_talk"), rows = s.talkers.filter(function (t) { return t[1] + t[2] >= 1000; });
	if (!rows.length) { tb.innerHTML = "<tr><td colspan='4' class='nm-empty'>" + LT("Nessun dispositivo sta usando la linea in modo significativo", "No device is using the line significantly") + "</td></tr>"; return; }
	var mx = rows[0][1] + rows[0][2];
	tb.innerHTML = rows.map(function (t) {
		var w = Math.max(2, Math.round((t[1] + t[2]) / mx * 160));
		return "<tr><td style='text-align:left'>" + devName(t[0]) + (t[0] === s.dev ? " &#127918;" : "") + sub(t[0]) + "</td>" +
			"<td>" + rate(t[1]) + "</td><td>" + rate(t[2]) + "</td><td style='text-align:left'><span class='nm-meter' style='width:" + w + "px'></span></td></tr>";
	}).join("");
}

function causePill(c) { var x = NM_CAUSES[c] || { t: c, c: "#555" }; return "<span class='ax-chip'><i style='background:" + x.c + "'></i>" + x.t + "</span>"; }

function renderEvents(s) {
	var tb = el("nm_events");
	if (!s.events.length) { tb.innerHTML = "<tr><td colspan='8' class='nm-empty'>" + LT("Nessun evento di lag registrato", "No lag events recorded") + "</td></tr>"; return; }
	tb.innerHTML = s.events.slice(-15).reverse().map(function (e) {
		return "<tr><td>" + dayhm(e[0]) + "</td><td>" + dur(e[1] - e[0]) + "</td><td>" + e[3] + " &rarr; <b>" + e[2] + "</b> ms</td>" +
			"<td>" + (e[5] ? e[5] + " &rarr; " + e[4] + " ms" : "&ndash;") + "</td><td>" + causePill(e[8]) + "</td>" +
			"<td>" + mbps(e[6]) + " / " + mbps(e[7]) + "</td><td>" + (e[10] ? devName(e[10], e[11]) : "&ndash;") + "</td>" +
			"<td>" + (e[9] ? "&#127918;" : "") + "</td></tr>";
	}).join("");
}

/* 10 partite visibili: l'altezza del riquadro arriva alla fine della decima riga
   (le righe con la citta' sono piu' alte), le altre si vedono scorrendo */
var MATCH_ROWS = 10;
function fitMatches() {
	var wrap = el("nm_matches_wrap"), rows = el("nm_matches").rows, n = rows.length;
	el("nm_matches_n").innerHTML = n > MATCH_ROWS ? LT("ultime ", "last ") + MATCH_ROWS + LT(" &middot; scorri per le altre ", " &middot; scroll for ") + (n - MATCH_ROWS) + LT("", " more") : "";
	if (n <= MATCH_ROWS) { wrap.style.maxHeight = ""; return; }
	/* offsetTop conta dall'inizio della tabella (intestazione compresa) e non
	   dipende dallo scorrimento: la posizione scelta dall'utente resta */
	var r = rows[MATCH_ROWS - 1], h = r.offsetTop + r.offsetHeight;
	if (h > 0) wrap.style.maxHeight = h + "px";
}
window.addEventListener("resize", function () { if (el("nm_matches_wrap")) fitMatches(); });
function renderMatches(s) {
	var tb = el("nm_matches");
	if (!s.matches.length) { el("nm_matches_n").innerHTML = ""; tb.innerHTML = "<tr><td colspan='8' class='nm-empty'>" + LT("Nessuna partita registrata (servono il dispositivo da gioco e almeno 1 minuto di partita)",
		"No matches recorded (needs the gaming device and at least 1 minute of play)") + "</td></tr>"; return; }
	tb.innerHTML = s.matches.slice().reverse().map(function (m) {
		return "<tr><td>" + dayhm(m[0]) + "</td><td>" + dur(m[1] - m[0]) + "</td><td>" + esc(m[2]) + (m[3] ? sub(m[3]) : "") + "</td>" +
			"<td>" + (m[4] !== null && m[11] ? "<b title='" + LT("Il server blocca il ping: valori misurati sull'ultimo salto del percorso che risponde (", "The server blocks ping: values measured on the last hop of the route that answers (") +
				esc(m[11]) + ")'>~" + Math.round(m[4]) + " ms</b>" : m[4] === null ? "<span title='" + LT("Il server blocca il ping: la latenza verso di lui non si pu&ograve; misurare. Ping verso Internet durante la partita: ",
				"The server blocks ping, so its latency cannot be measured. Internet ping during the match: ") +
				(m[9] === null ? "&ndash;" : Math.round(m[9]) + " ms") + "'>" + LT("non risponde al ping", "no ping reply") + "</span>" : "<b>" + Math.round(m[4]) + " ms</b>") + "</td>" +
			"<td>" + (m[5] === null ? "&ndash;" : Math.round(m[5]) + "&ndash;" + Math.round(m[6]) + " ms") + "</td>" +
			"<td>" + f1(m[7], "ms") + "</td><td>" + f1(m[8], "%") + "</td>" +
			"<td>" + (m[10] ? "<span style='color:var(--bad)'>" + m[10] + "</span>" : "0") + "</td></tr>";
	}).join("");
	fitMatches();
}

function renderAdvice(s) {
	var from = s.time - 86400, ev = s.events.filter(function (e) { return e[0] >= from; }), box = el("nm_advice");
	if (!ev.length) { box.innerHTML = "&#9989; " + LT("<b>Nessun lag nelle ultime 24 ore.</b> Il ping resta vicino alla base anche quando la linea &egrave; usata.",
		"<b>No lag in the last 24 hours.</b> Ping stays close to the baseline even when the line is busy."); return; }
	var cnt = {}, talk = {}, game = 0;
	ev.forEach(function (e) { cnt[e[8]] = (cnt[e[8]] || 0) + 1; if (e[10]) talk[e[10]] = (talk[e[10]] || 0) + 1; if (e[9]) game++; });
	var top = Object.keys(cnt).sort(function (a, b) { return cnt[b] - cnt[a]; })[0];
	var tt = Object.keys(talk).sort(function (a, b) { return talk[b] - talk[a]; })[0];
	var html = "<b>" + LT("Ultime 24 ore: ", "Last 24 hours: ") + ev.length + LT(" eventi di lag", ev.length === 1 ? " lag event" : " lag events") + "</b>" +
		(game ? " (" + game + LT(" durante una partita", " during a match") + ")" : "") + " &middot; ";
	html += Object.keys(cnt).map(function (c) { return causePill(c) + " " + cnt[c]; }).join(" ") + "<br>";
	if (top === "bloat_down" || top === "bloat_up") {
		html += LT("Il ping sale quando la linea &egrave; piena", "Ping rises when the line is full") + (top === "bloat_up" ? LT(" in <b>upload</b>", " on <b>upload</b>") : LT(" in <b>download</b>", " on <b>download</b>")) +
			LT(": &egrave; <b>bufferbloat</b>. ", ": this is <b>bufferbloat</b>. ");
		html += LT("Soluzione: un limitatore di banda (QoS con CAKE) poco sotto la velocit&agrave; della linea, oppure un \"Game Mode\" che rallenta gli altri dispositivi mentre giochi.",
			"Fix: a bandwidth limiter (QoS with CAKE) set slightly below the line speed, or a \"Game Mode\" that slows the other devices while you play.");
	} else if (top === "isp") {
		html += LT("Il ping sale gi&agrave; al <b>gateway del provider</b> senza che la tua linea sia piena: &egrave; congestione della rete del provider (spesso la sera). ",
			"Ping already rises at the <b>ISP gateway</b> while your line is not full: the ISP network is congested (often in the evening). ");
		html += LT("In casa non si pu&ograve; correggere: controlla nel profilo orario qui sotto quando succede e, se &egrave; frequente, segnalalo al provider.",
			"This cannot be fixed at home: check the hourly profile below to see when it happens and, if it is frequent, report it to your ISP.");
	} else {
		html += LT("Il gateway del provider resta stabile ma il ping verso Internet sale: il problema &egrave; <b>oltre il provider</b> (percorso verso i server). ",
			"The ISP gateway stays stable but the Internet ping rises: the problem is <b>beyond the ISP</b> (the route to the servers). ");
		html += LT("Un instradamento diverso (VPN verso Singapore solo per il gioco) potrebbe aiutare.",
			"A different route (a VPN used only for game traffic) might help.");
	}
	if (tt) html += "<br>" + LT("Dispositivo pi&ugrave; attivo durante i lag: ", "Most active device during lag: ") + "<b>" + devName(tt) + "</b> (" + talk[tt] +
		(talk[tt] === 1 ? LT(" volta", " time") : LT(" volte", " times")) + ").";
	box.innerHTML = html;
}

/* ------------------------------------------------------------------
   Impostazioni
   ------------------------------------------------------------------ */
function renderDevices(s) {
	var sel = el("nm_dev_sel"), cur = el("nm_dev").value;
	var opts = "<option value=''>&ndash; " + LT("nessuno", "none") + " &ndash;</option>", found = false;
	s.devices.slice().sort(function (a, b) { return (a[1] || a[0]).localeCompare(b[1] || b[0]); }).forEach(function (d) {
		if (d[0] === cur) found = true;
		opts += "<option value='" + esc(d[0]) + "'>" + esc(d[1] ? d[1] + " (" + d[0] + ")" : d[0]) + "</option>";
	});
	if (cur && !found) opts += "<option value='" + esc(cur) + "'>" + esc(cur) + "</option>";
	sel.innerHTML = opts; sel.value = cur;
}
function markDirty() { el("nm_dirty").style.display = ""; }

function applySettings() {
	var v = {};
	NM_FIELDS.forEach(function (f) { v[f[1]] = el(f[0]).value.trim(); });
	v.gw = v.gw || "auto";
	var thr = parseInt(v.thr, 10), down = parseInt(v.down, 10) || 0, up = parseInt(v.up, 10) || 0;
	if (v.dev && !isIP(v.dev)) { alert(LT("Dispositivo da gioco: IP non valido", "Gaming device: invalid IP")); return; }
	if (!isIP(v.target)) { alert(LT("Destinazione Internet: inserisci un indirizzo IP (es. 1.1.1.1)", "Internet target: enter an IP address (e.g. 1.1.1.1)")); return; }
	if (v.gw !== "auto" && !isIP(v.gw)) { alert(LT("Gateway: scrivi auto oppure un indirizzo IP", "Gateway: enter auto or an IP address")); return; }
	if (isNaN(thr) || thr < 5 || thr > 500) { alert(LT("La soglia di lag deve essere tra 5 e 500 ms", "The lag threshold must be between 5 and 500 ms")); return; }
	if (down < 0 || down > 10000 || up < 0 || up > 10000) { alert(LT("Velocita' della linea non valida (0 = automatica)", "Invalid line speed (0 = automatic)")); return; }
	v.thr = String(thr); v.down = String(down); v.up = String(up);
	custom_settings.netmon_enabled = el("nm_enable").checked ? "1" : "0";
	NM_FIELDS.forEach(function (f) { custom_settings["netmon_" + f[1]] = v[f[1]]; });
	submitSettings("restart_netmon");
}
/* quiet: solo l'evento (es. traceroute), senza salvare impostazioni. Va in
   background (XHR): la risposta di start_apply.htm non viene eseguita, quindi
   niente schermata di attesa che resta aperta e niente ricarica della pagina
   (che chiuderebbe la finestra del traceroute). Il router esegue l'evento lo stesso.
   onFail("login" | "error"): sessione scaduta (torna la pagina di accesso) o errore */
function submitSettings(actionScript, quiet, onFail) {
	if (quiet) {
		var f = { current_page: "", next_page: "", group_id: "", modified: "0", action_mode: "apply", action_wait: "0",
			first_time: "", action_script: actionScript, preferred_lang: document.form.preferred_lang.value,
			firmver: document.form.firmver.value, amng_custom: "" };
		var body = Object.keys(f).map(function (k) { return k + "=" + encodeURIComponent(f[k]); }).join("&");
		var x = new XMLHttpRequest();
		x.open("POST", "/start_apply.htm", true);
		x.setRequestHeader("Content-Type", "application/x-www-form-urlencoded");
		if (onFail) {
			x.onload = function () {
				/* senza sessione httpd risponde con un rimando a /Main_Login.asp (la risposta
				   normale di start_apply.htm nomina Main_Login solo in un controllo) */
				if (/location\.href\s*=\s*['"]\/Main_Login/.test(x.responseText || "")) onFail("login");
				else if (x.status !== 200) onFail("error");
			};
			x.onerror = function () { onFail("error"); };
		}
		x.send(body);
		return;
	}
	el("amng_custom").value = JSON.stringify(custom_settings);
	document.form.action_script.value = actionScript;
	document.form.current_page.value = window.location.pathname.substring(1);
	document.form.next_page.value = window.location.pathname.substring(1);
	if (typeof showLoading === "function") showLoading();
	document.form.submit();
}
function clearHistory() {
	if (!confirm(LT("Cancellare lo storico di eventi di lag, partite e profilo orario? Non si puo' annullare.",
		"Delete the history of lag events, matches and the hourly profile? This cannot be undone."))) return;
	submitSettings("restart_netmonclear");
}
function downloadCSV() {
	if (!hist || !hist.minutes.length) { alert(LT("Nessun dato ancora", "No data yet")); return; }
	var head = NM_IT ? ["data_ora", "gateway_min_ms", "gateway_medio_ms", "internet_min_ms", "internet_medio_ms", "internet_max_ms", "internet_jitter_ms", "internet_persi_%",
		"partita_medio_ms", "partita_jitter_ms", "partita_persi_%", "download_medio_kbps", "upload_medio_kbps", "download_max_kbps", "upload_max_kbps"]
		: ["datetime", "gateway_min_ms", "gateway_avg_ms", "internet_min_ms", "internet_avg_ms", "internet_max_ms", "internet_jitter_ms", "internet_loss_%",
		"match_avg_ms", "match_jitter_ms", "match_loss_%", "download_avg_kbps", "upload_avg_kbps", "download_max_kbps", "upload_max_kbps"];
	var rows = [], from = hist.minutes[hist.minutes.length - 1][0] - 86400;
	hist.minutes.forEach(function (r) {
		if (r[0] <= from) return;   /* il file del router puo' tenere qualche ora in piu' */
		rows.push([ymd(r[0]) + " " + hm(r[0])].concat(r.slice(1).map(csvNum)));
	});
	saveCSV(LT("monitor-linea-24h.csv", "line-monitor-24h.csv"), head, rows);
}
/* Excel italiano: separatore ";" e virgola decimale; inglese: "," e punto */
function csvNum(x) { return x === null ? "" : (NM_IT ? String(x).replace(".", ",") : String(x)); }
function ymd(t) { var d = new Date(t * 1000); return d.getFullYear() + "-" + pad(d.getMonth() + 1) + "-" + pad(d.getDate()); }
function saveCSV(name, head, rows) {
	var sep = NM_IT ? ";" : ",";
	var lines = [head.join(sep)].concat(rows.map(function (r) { return r.join(sep); }));
	var a = document.createElement("a");
	a.href = URL.createObjectURL(new Blob(["﻿" + lines.join("\r\n")], { type: "text/csv" }));
	a.download = name; document.body.appendChild(a); a.click(); document.body.removeChild(a);
	setTimeout(function () { URL.revokeObjectURL(a.href); }, 1000);
}
/* ultima ora secondo per secondo: seconds.js (scritto dal router ogni minuto)
   piu' i secondi successivi presi da status.js */
function downloadCSV1h() {
	loadScript(NM_URL.sec, function () {
		var sm = (window.nm_sec && window.nm_sec.samples) || [], lastT = sm.length ? sm[sm.length - 1][0] : 0;
		if (st) sm = sm.concat(st.samples.filter(function (r) { return r[0] > lastT; }));
		if (!sm.length) { alert(LT("Nessun dato ancora", "No data yet")); return; }
		var t1 = sm[sm.length - 1][0], ev = st ? st.events.slice() : [];
		if (st && st.bloat) ev.push([st.bloat.since, t1 + 1]);
		var lost = LT("perso", "lost");
		function ping(v) { return v === null ? "" : (v < 0 ? lost : csvNum(v)); }
		var rows = sm.filter(function (r) { return r[0] > t1 - 3600; }).map(function (r) {
			var lag = ev.some(function (e) { return r[0] >= e[0] && r[0] <= e[1]; });
			return [ymd(r[0]) + " " + hms(r[0]), ping(r[1]), ping(r[2]), ping(r[3]), r[4], r[5], lag ? 1 : 0];
		});
		var head = NM_IT ? ["data_ora", "gateway_ms", "internet_ms", "partita_ms", "download_kbps", "upload_kbps", "lag"]
			: ["datetime", "gateway_ms", "internet_ms", "match_ms", "download_kbps", "upload_kbps", "lag"];
		var d = new Date(t1 * 1000), stamp = ymd(t1).replace(/-/g, "") + "-" + pad(d.getHours()) + pad(d.getMinutes());
		saveCSV(LT("monitor-linea-1h-", "line-monitor-1h-") + stamp + ".csv", head, rows);
	}, function () { alert(LT("Dati dell'ultima ora non disponibili: aggiorna il monitor sul router e riprova tra un minuto.",
		"Last-hour data not available: update the monitor on the router and try again in a minute.")); });
}

/* gruppo di pulsanti con uno solo attivo */
function selectBtn(groupId, btn) {
	[].forEach.call(document.querySelectorAll("#" + groupId + " .nm-rng"), function (b) { b.className = "nm-rng" + (b === btn ? " on" : ""); });
}
function setRange(h, btn) { histRange = h; selectBtn("nm_rng", btn); renderHistory(); }
function setDays(d, btn) { profDays = d; selectBtn("nm_days", btn); renderProfile(); }
function toggleLive(k, e) { liveOn[k] = !liveOn[k]; e.className = liveOn[k] ? "" : "off"; if (st) renderLive(st); }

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
	applyLang();
	try { if (typeof show_menu === "function") show_menu(); } catch (e) { if (window.console) console.error("show_menu:", e); }
	if (axTheme()) { C.grid = "#2d2f32"; C.text = "#a2a6a9"; }
	el("nm_enable").checked = gs("enabled", "1") === "1";
	NM_FIELDS.forEach(function (f) { el(f[0]).value = gs(f[1], f[2]); });
	liveChart = new Chart("nm_live", 230);
	histChart = new Chart("nm_hist", 200);
	el("nm_t_mt").onclick = function () { var ip = this.getAttribute("data-ip"); if (ip) startTrace(ip); };
	resumeTrace();
	loadStatus(); loadHistory(); loadHourly();
	setInterval(loadHistory, 60000);
	setInterval(loadHourly, 600000);
	var rt = 0;
	window.addEventListener("resize", function () {
		clearTimeout(rt);
		rt = setTimeout(function () { liveChart.draw(); histChart.draw(); renderProfile(); }, 200);
	});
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
<input type="hidden" name="action_script" value="restart_netmon">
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
<div class="formfonttitle" data-t="title">Game - Monitor Linea</div>
<div style="margin:10px 0 10px 5px;" class="splitLine"></div>
<div class="formfontdesc" data-t="desc">Ping e jitter in tempo reale verso il provider, Internet e il server della partita. Quando il ping sale
il router registra un <b>evento di lag</b>, ne indica la causa e il dispositivo che stava usando la linea.</div>

<div class="nm-bar" id="nm_daemon"></div>

<div class="nm-tiles">
	<div class="nm-tile nm-n" id="nm_t_gw"></div>
	<div class="nm-tile nm-n" id="nm_t_in"></div>
	<div class="nm-tile nm-n" id="nm_t_mt"></div>
	<div class="nm-tile nm-n" id="nm_t_loss"></div>
	<div class="nm-tile nm-n" id="nm_t_dn"></div>
	<div class="nm-tile nm-n" id="nm_t_up"></div>
</div>

<div class="nm-h" data-t="h_live">Ultimi 5 minuti</div>
<div class="nm-chart" id="nm_live"></div>
<div class="nm-legend">
	<span onclick="toggleLive('inet', this)"><i style="background:#00e1ff"></i>Internet</span>
	<span onclick="toggleLive('gw', this)"><i style="background:#90a4ae"></i><span class="nm-x" data-t="gw">Gateway provider</span></span>
	<span onclick="toggleLive('match', this)"><i style="background:#ff9f43"></i><span class="nm-x" data-t="srv">Server partita</span></span>
	<span onclick="toggleLive('down', this)"><i style="background:#2ecc71"></i><span class="nm-x" data-t="lg_down">Download (Mbps, asse destro)</span></span>
	<span onclick="toggleLive('up', this)"><i style="background:#b388ff"></i>Upload</span>
	<span style="cursor:default"><i style="background:#e74c3c;width:3px;height:9px"></i><span class="nm-x" data-t="lg_lost">pacchetto perso</span></span>
	<span style="cursor:default"><i style="background:none;border-top:1px dashed #e74c3c"></i><span class="nm-x" data-t="lg_thr">soglia di lag</span></span>
</div>

<div class="nm-advice" id="nm_advice" data-t="loading">Caricamento&hellip;</div>

<div class="nm-h" data-t="h_talk">Dispositivi che usano la linea adesso</div>
<table width="100%" border="1" align="center" cellpadding="4" cellspacing="0" bordercolor="#6b8fa3" class="FormTable_table nm-t">
<tr><th style="text-align:left" data-t="dev">Dispositivo</th><th>Download</th><th>Upload</th><th style="text-align:left" data-t="traffic">Traffico</th></tr>
<tbody id="nm_talk"></tbody>
</table>

<div class="nm-h" data-t="h_events">Eventi di lag</div>
<table width="100%" border="1" align="center" cellpadding="4" cellspacing="0" bordercolor="#6b8fa3" class="FormTable_table nm-t">
<tr><th data-t="when">Quando</th><th data-t="duration">Durata</th><th>Ping Internet</th><th>Ping gateway</th><th data-t="cause">Causa</th><th data-t="bw">Banda max &darr;/&uarr; (Mbps)</th><th data-t="topdev">Dispositivo pi&ugrave; attivo</th><th data-t="match">Partita</th></tr>
<tbody id="nm_events"></tbody>
</table>

<div class="nm-h"><span data-t="h_matches">Partite</span> <span class="r" id="nm_matches_n"></span></div>
<div id="nm_matches_wrap" class="nm-scroll">
<table width="100%" border="1" align="center" cellpadding="4" cellspacing="0" bordercolor="#6b8fa3" class="FormTable_table nm-t">
<thead><tr><th data-t="start">Inizio</th><th data-t="duration">Durata</th><th>Server</th><th data-t="avgping">Ping medio</th><th>Min&ndash;Max</th><th>Jitter</th><th data-t="loss">Persi</th><th>Lag</th></tr></thead>
<tbody id="nm_matches"></tbody>
</table>
</div>

<div class="nm-h"><span data-t="h_hist">Storico</span>
	<span class="r" id="nm_rng">
		<input type="button" class="nm-rng" value="1 ora" data-t="r1" onclick="setRange(1, this)">
		<input type="button" class="nm-rng" value="6 ore" data-t="r6" onclick="setRange(6, this)">
		<input type="button" class="nm-rng on" value="24 ore" data-t="r24" onclick="setRange(24, this)">
	</span>
</div>
<div class="nm-empty" id="nm_hist_empty" style="display:none" data-t="hist_empty">Lo storico si riempie un minuto alla volta.</div>
<div class="nm-chart" id="nm_hist"></div>
<div class="nm-legend">
	<span style="cursor:default"><i style="background:#00e1ff"></i><span class="nm-x" data-t="inet_avg">Internet medio</span></span>
	<span style="cursor:default"><i style="background:rgba(0,225,255,.45)"></i><span class="nm-x" data-t="inet_max">Internet massimo</span></span>
	<span style="cursor:default"><i style="background:#90a4ae"></i><span class="nm-x" data-t="gw_avg">Gateway medio</span></span>
	<span style="cursor:default"><i style="background:#ff9f43"></i><span class="nm-x" data-t="srv">Server partita</span></span>
	<span style="cursor:default"><i style="background:#e74c3c;width:3px;height:9px"></i><span class="nm-x" data-t="pct_lost">% persi</span></span>
	<span style="cursor:default"><i style="background:#2ecc71"></i><span class="nm-x" data-t="down_avg">Download medio</span></span>
</div>

<div class="nm-h"><span data-t="h_prof">A che ore la linea va peggio</span>
	<span class="r" id="nm_days">
		<input type="button" class="nm-rng on" value="7 giorni" data-t="d7" onclick="setDays(7, this)">
		<input type="button" class="nm-rng" value="30 giorni" data-t="d30" onclick="setDays(30, this)">
	</span>
</div>
<div class="nm-chart"><canvas id="nm_prof"></canvas></div>
<div id="nm_prof_sum" style="color:var(--ink);margin:4px 0 10px 0"></div>

<div class="nm-h"><span data-t="h_set">Impostazioni</span> <span id="nm_dirty" class="nm-note" style="display:none" data-t="dirty">&#9888; Modifiche non applicate</span></div>
<table width="100%" border="1" align="center" cellpadding="4" cellspacing="0" bordercolor="#6b8fa3" class="FormTable">
<tr>
	<th width="35%" data-t="s_on">Monitoraggio attivo</th>
	<td><input type="checkbox" id="nm_enable" onchange="markDirty();"></td>
</tr>
<tr>
	<th data-t="s_dev">Dispositivo da gioco</th>
	<td><select id="nm_dev_sel" class="input_option" onchange="document.getElementById('nm_dev').value=this.value; markDirty();"></select>
		<input type="text" id="nm_dev" class="input_15_table" maxlength="15" placeholder="192.168.50.x" onchange="markDirty();">
		<div class="nm-legend" data-t="s_dev_h">Serve per riconoscere il server della partita. Se il Geo-Filter &egrave; attivo, viene usato il server che rileva lui.</div></td>
</tr>
<tr>
	<th data-t="s_target">Destinazione Internet</th>
	<td><input type="text" id="nm_target" class="input_15_table" maxlength="15" onchange="markDirty();">
		<div class="nm-legend" data-t="s_target_h">IP sempre raggiungibile per misurare la linea (1.1.1.1 Cloudflare, 8.8.8.8 Google).</div></td>
</tr>
<tr>
	<th data-t="s_gw">Gateway del provider</th>
	<td><input type="text" id="nm_gw" class="input_15_table" maxlength="15" onchange="markDirty();">
		<div class="nm-legend" data-t="s_gw_h"><b>auto</b> = primo salto fuori casa (se il router &egrave; dietro un modem, il salto dopo il modem).</div></td>
</tr>
<tr>
	<th data-t="s_thr">Soglia di lag</th>
	<td>+ <input type="text" id="nm_thr" class="input_6_table" maxlength="3" onchange="markDirty();"> <span data-t="s_thr_u">ms sopra il ping a vuoto</span></td>
</tr>
<tr>
	<th data-t="s_speed">Velocit&agrave; della linea</th>
	<td>&darr; <input type="text" id="nm_down" class="input_6_table" maxlength="5" onchange="markDirty();"> Mbps &nbsp;
		&uarr; <input type="text" id="nm_up" class="input_6_table" maxlength="5" onchange="markDirty();"> Mbps
		<div class="nm-legend" data-t="s_speed_h">0 = stimata dal massimo visto nelle ultime 24 ore. Serve a capire quando la linea &egrave; satura.</div></td>
</tr>
<tr>
	<th data-t="s_ivl">Intervallo dei ping</th>
	<td><select id="nm_ivl" class="input_option" onchange="markDirty();">
			<option value="1" data-t="iv1">ogni secondo</option>
			<option value="5" data-t="iv5">ogni 5 secondi</option>
			<option value="30" data-t="iv30">ogni 30 secondi</option>
			<option value="60" data-t="iv60">ogni minuto</option>
			<option value="120" data-t="iv120">ogni 2 minuti</option>
		</select>
		<div class="nm-legend" data-t="s_ivl_h">Ogni quanto fare il ping a gateway, Internet e server della partita. Con intervalli lunghi il
		router manda meno traffico ma si accorge dei lag pi&ugrave; tardi: un evento di lag inizia dopo 3 ping alti.</div></td>
</tr>
</table>
<div class="apply_gen">
	<input type="button" class="button_gen" value="Applica" data-t="b_apply" onclick="applySettings();">
	<input type="button" class="button_gen" value="Scarica CSV 1h" data-t="b_csv1" onclick="downloadCSV1h();" title="Ultima ora, un dato al secondo" data-t-title="tt_csv1">
	<input type="button" class="button_gen" value="Scarica CSV 24h" data-t="b_csv" onclick="downloadCSV();">
	<input type="button" class="button_gen" value="Azzera storico" data-t="b_clear" onclick="clearHistory();">
</div>
<div class="nm-note" style="margin-top:8px" data-t="note">Il router fa un ping verso gateway, Internet e server della partita con l'intervallo scelto. Molti server di gioco non
rispondono al ping: in quel caso il router misura l'ultimo salto del percorso che risponde (valore con "~", un po' pi&ugrave; basso del ping vero).
Clicca sul riquadro "Server partita" per vedere il percorso (traceroute) verso il server.</div>
<div class="nm-modal" id="nm_trace" style="display:none" onclick="if (event.target === this) closeTrace();">
	<div class="nm-modal-box">
		<div class="nm-h"><span data-t="tr_title">Percorso verso</span> <span id="nm_trace_ip"></span>
			<span class="r"><input type="button" class="nm-rng" value="Chiudi" data-t="tr_close" onclick="closeTrace();"></span></div>
		<table width="100%" border="1" align="center" cellpadding="4" cellspacing="0" bordercolor="#6b8fa3" class="FormTable_table nm-t">
		<tr><th>#</th><th style="text-align:left">IP</th><th>Ping</th></tr>
		<tbody id="nm_trace_body"></tbody>
		</table>
		<div class="nm-legend" id="nm_trace_state" style="margin-top:8px"></div>
	</div>
</div>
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
