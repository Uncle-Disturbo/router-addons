# Line Monitor for Asuswrt-Merlin

Connection quality monitor for the GT-AX11000 Pro (Asuswrt-Merlin 3006.102.x).
It tells you **when** ping rises, **by how much**, **why** and **who** in the house is causing it.

![Line Monitor](../docs/screenshots/netmon-top.png)

## What it shows
- **Live tiles**: ping and jitter to the ISP gateway, to the Internet
  (1.1.1.1) and to the game server; packets lost in the last minute; download and
  upload with the share of the line in use.
- **Chart of the last 5 minutes**: the three ping lines and the bandwidth, lost packets
  (red marks) and the lag threshold. Click the legend to hide a line.
- **Devices using the line now**: who is downloading or uploading and at what speed.
- **Lag events**: every time the Internet ping goes above *baseline + threshold* for at least
  3 seconds. For each event you see the ping (baseline → peak), the duration, the bandwidth, the most
  active device at the worst moment, whether you were in a match, and the **cause**:
  | Cause | Meaning |
  |---|---|
  | Line saturated (download / upload) | The line was full (≥ 60%): this is **bufferbloat**. Fix it at home with a bandwidth limiter (QoS/CAKE) or Game Mode. |
  | ISP network | Ping already rises at the ISP gateway while the line is not full: the ISP is congested. |
  | Beyond the ISP | The gateway is stable but the Internet is not: the problem is on the route to the servers. |
- **Diagnosis of the last 24 hours**: summary of the events with the most frequent cause and a suggestion.
- **Matches**: start, duration, server (with city), average/min/max ping, jitter, lost packets and lag
  during the match. A match is saved if it lasts at least 1 minute.
- **1/6/24 hour history** per minute: average and max ping, gateway, match server, % lost, download.
- **When the line is worst**: average ping per hour of the day over the last 7 or 30 days,
  with the best and worst hour to play.
- **Download 24h CSV**: minute-by-minute data, opens in Excel.
- **Download 1h CSV**: the last hour, one row per second: gateway, Internet and match ping
  (`lost` / `perso` when a packet is lost, empty when not measured), download and upload in kbps,
  and a `lag` column (1 during a lag event). The file name includes date and time
  (`line-monitor-1h-YYYYMMDD-HHMM.csv`), so several downloads do not overwrite each other.
  The router refreshes these data every minute (in RAM, no flash writes); the page adds the most recent seconds.

## Language
The page is in **Italian** if the router interface is in Italian, otherwise in **English**
(the menu entry is *Line Monitor*). If you change the router language, the menu entry updates
with `... remount` or at the next reboot. The English CSV uses `,` as separator and a decimal
point. SSH commands and log messages stay in Italian.

## How it works
- Every second the router pings the ISP gateway, the Internet and the match server,
  and reads the bytes of the WAN interface (`/sys/class/net/<wan>/statistics`).
- Every 5 seconds it reads the connections (`/proc/net/nf_conntrack`) to compute each
  device's traffic and find the match server.
- **Match server**: if Geo-Filter is installed and active, it uses the one Geo-Filter detects;
  otherwise it takes the UDP flow with the most traffic (≥ 2 KB/s) from the gaming device
  to a remote port ≥ 1024 (this excludes DNS, NTP, QUIC/443 and other standard services).
- **Baseline**: the lowest ping of the last hour. A lag event starts after 3 consecutive pings above
  *baseline + threshold* (30 ms by default) and ends after 5 normal pings.
- **ISP gateway (auto)**: if the router has a public IP it is the WAN gateway; if it is behind a
  modem (private WAN IP) it is the hop after the modem in the traceroute.
- Data in RAM (`/tmp/netmon`): last 2 hours per second and 24 hours per minute.
  On JFFS (`/jffs/addons/netmon/data`), so they survive a reboot: lag events and matches
  (last 300) and hourly aggregates (about 90 days). On JFFS one line is appended per hour and one
  per event or match; files are rewritten in full only when they exceed the limit by 10%.

## Installation
See the step-by-step guide in the [main README](../README.md#installation-windows-terminal-step-by-step).
After installing, set the **gaming device** (taken from Geo-Filter if it is configured) and,
if you know it, the **line speed**, then click **Apply**.

## Commands (via SSH)
| Command | Effect |
|---|---|
| `sh /jffs/addons/netmon/netmon.sh status` | Shows the status and the last sample |
| `... restart` | Restarts the monitor |
| `... stop` / `start` | Stops or starts the monitor |
| `... clear` | Deletes the history (events, matches, hourly profile) |
| `... remount` | Updates the web page after copying a new version |
| `... uninstall` | Removes the add-on (then `rm -rf /jffs/addons/netmon` to delete the history too) |

## Limits
- Many game servers (for example Warzone's on Azure) **block ping**: if the server does not
  answer in the first 10 seconds, the router stops pinging it and its latency is shown as
  "not measured" (not "lost"). The tile and the match history show "does not answer ping".
- Per-device traffic comes from the connection counters: with hardware acceleration on it can
  be updated late. Download and upload totals (WAN interface) are always reliable.
- The "estimated" speed is the maximum seen in the last 24 hours: until you have filled the
  line, the usage percentage looks higher than it really is. Better to enter the real speed.
- LAN read from `lan_ipaddr`/`lan_netmask`; IPv4 only.
- The match server's IP is sent to ip-api.com to find its city, only if
  Geo-Filter has not already found it.
- It reads Geo-Filter's `/tmp/geofilter/hosts` (fields: IP, device, last seen,
  type `match`). If that format changes in the future, the monitor uses its own detection.
