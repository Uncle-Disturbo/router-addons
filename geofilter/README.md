# Geo-Filter for Asuswrt-Merlin

NetDuma-style geo-filter, tested on the GT-AX11000 Pro (Asuswrt-Merlin 3006.102.x). On other routers run `geofilter.sh check` first: see [Compatibility](../README.md#compatibility).
It limits online matches to servers and players within a radius of your home.

![Geo-Filter](../docs/screenshots/geofilter-top.png)

## Features
- **Game selection**: the filter only acts on the traffic of the chosen game.
  - *Call of Duty / Warzone*: UDP ports 3074-3079. Voice chat, video apps, login and downloads are not touched.
  - The same games as Game Mode, filtered on the UDP ports of their servers: *Fortnite* (9000-9100),
    *Valorant* (7000-8000, 8180-8181), *Apex Legends* (37000-40000), *EA Sports FC / Battlefield*
    (3659, 9000-9999), *Rocket League* (7000-9000), *Overwatch* (26400-27000),
    *CS2 / Dota 2 / Steam* (27031-27200), *PlayStation Network* (3658), *Xbox Live* (3074).
    Platform service ports (Steam client 27015-27030, Sony NAT test 3478-3479,
    Xbox Teredo 3544) are not filtered, otherwise they would be blocked as distant servers.
    Valorant, EA FC and Rocket League use wide ranges, so other UDP apps on the device that use
    those ports (e.g. Zoom 8801-8810) can be blocked if their server is out of range.
    For games with dedicated servers only the remote port counts, so other apps on the device
    that happen to use a local port in that range are not touched.
  - *All games*: all UDP traffic of the device, as in the first version.
  - With every profile, the Activision/Demonware online services (185.34.106.0/23) are never blocked.
  - *Custom*: enter the game's UDP ports yourself (e.g. `3074-3079,9000`, max 15).
- **Interactive map** in the router's web interface. Drag the house to move the center,
  drag the dot on the edge (or the slider) to change the radius, or search for a city.
- **Match server on the map**: only the server where the match is being played is highlighted,
  with an icon, a line from home and a box with city, distance and ping. The other servers
  (the ones Warzone "probes" from the menu) and the players stay as colored dots. The router
  recognises it because it has ongoing traffic and the most bytes exchanged.
- **Table**: shows the last 10 connections; the CSV contains all of the last 10 minutes.
- **Locate me**: places the house using the browser's GPS/Wi-Fi (only if you open the router
  interface over HTTPS), otherwise uses the estimated position of your Internet connection.
- **Download CSV**: exports the detected connections and opens directly in Excel.
- **Filter mode**: blocks hosts outside the radius.
- **Spectator mode**: shows on the map where servers and players are, without blocking anything.
- **Ping Assist**: allows hosts outside the radius if their ping is below a threshold.
- **Ping Limit**: as soon as it recognises the match server the router measures its latency
  (ping; if the server does not answer, like Call of Duty's Azure servers, it uses traceroute and takes
  the last router of the data center, shown with `~`). If it exceeds the threshold (e.g. 60 ms) the server
  is blocked for 15 minutes even if it is inside the radius: the match stops and the game looks for
  another one. Measurements stay valid for 15 minutes. In Spectator mode the server is only flagged.
- **Allow/Deny lists**: with the buttons in the table or on the map dots.
- **Multiple devices**: filters only the chosen consoles/PCs; the rest of the network is not touched.
- **Preview**: when you change the radius you immediately see which hosts would enter or leave.
- **Unblock all**: removes all temporary blocks at once and saves the settings.
  **Apply** (and the Allow/Deny buttons) also unblocks all servers: with the filter on,
  out-of-range servers are blocked again as soon as the game contacts them.
- **Italian / English**: the page is in Italian if the router interface is in Italian,
  in English with any other language (CSV included, with a comma as separator).

## How it works
1. Every 2 seconds the router reads the active connections (`/proc/net/nf_conntrack`)
   of the filtered devices.
2. New IPs are geolocated with ip-api.com (in batches of 100, max 15 requests per minute).
3. If a host is out of range, it goes into the `GeoFilterBlock` ipset for 1 hour. An `iptables`
   rule (chain `GEOFILTER` at the top of `FORWARD`) drops its traffic to and from the console.
4. After a new block the Broadcom flow cache is flushed (`fc flush`), so hardware-accelerated
   connections are blocked too.

Only **UDP** is filtered, and with a game profile only on that game's ports:
a connection counts if the local **or** remote port is in the list. The same host
stays reachable on all other ports. The "Filter TCP too" option exists only
in the "All games" profile.

## Installation
See the step-by-step guide in the [main README](../README.md#installation-windows-terminal-step-by-step).
Only `geofilter.sh` and `geofilter.asp` go on the router.

## Commands (via SSH)
| Command | Effect |
|---|---|
| `sh /jffs/addons/geofilter/geofilter.sh status` | Shows the status |
| `... check` | Checks that the router has what Geo-Filter needs (changes no settings) |
| `... restart` | Reloads the settings and clears the blocks |
| `... flush` | Unblocks all hosts |
| `... stop` / `start` | Stops or starts the filter |
| `... remount` | Updates the web page after copying a new version |
| `... uninstall` | Removes the add-on (then `rm -rf /jffs/addons/geofilter`) |

## Limits
- IP geolocation is not perfect: cloud servers (Azure, AWS) sometimes
  appear at the company's headquarters instead of the data center.
- The very first packets to a new host get through until the geolocation arrives (1-5 s).
- Ping Limit acts on the server the game has already chosen: the first match on a slow server
  is interrupted (after a few seconds), not avoided. The traceroute estimate is a few ms
  lower than the real ping, so leave some margin in the threshold.
- IPv4 only. If the console uses IPv6 to play, disable IPv6 for the console or on the LAN.
- Player IPs are sent to ip-api.com for geolocation.
- If a game disconnects you or cannot find matches, add the matchmaking server to the
  **Allow list** or increase the radius.
