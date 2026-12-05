# Game Mode (Asuswrt-Merlin)

Gives game traffic priority over the other connections, like NetDuma's *Traffic Prioritisation*.
Tested on the GT-AX11000 Pro with Asuswrt-Merlin 3006.102.x. On other routers run `gamemode.sh check` first: see [Compatibility](../README.md#compatibility).

![Game Mode](../docs/screenshots/gamemode-top.png)

## How it works

1. The router **limits the line** to 90% (adjustable) of its real speed. This way the queue builds up in the router and not in the ISP modem, and the router can decide the order of the packets.
2. Each packet goes into one of 4 **classes** (HTB + fq_codel): download on the LAN interface `br0`, upload on the WAN interface (`eth0`, or `ppp0` with PPPoE).

| Class  | Order | Guaranteed | Max | Who goes there |
|--------|:-----:|:----------:|:---:|----------------|
| Game   | 0 | 15% | all | detected matches, ports of the selected games |
| High   | 1 | 25% | all | high-priority devices, DNS |
| Normal | 2 | 50% | all | everything else |
| Low    | 3 | 10% | the set cap (50%) | low-priority devices |

3. **Modes**
   - **Automatic**: the daemon checks the connections every 4 s. When it sees a match it turns the queues on; it turns them off 90 s after the last game traffic.
   - **Always on**: queues always on.
   - **Off**.

### How it recognises a match
- **Ports of the selected games** (profiles: CoD/Warzone, Fortnite, Valorant, Apex, EA FC, Rocket League, Overwatch, CS2/Steam, PSN, Xbox) and custom ports (`r:` server port, `l:` local port). These get priority from the first packet.
- **Automatic detection**: a UDP flow to the Internet with remote port ≥ 1024, traffic in both directions and between 1.5 and 150 KB/s. VPN, STUN, Zoom and Meet are excluded. The server found goes into the `gm_flow` list (ipset, 10 minutes after the last packet).
- **Geo-Filter**: if it is installed, the match server it detects always has priority.

If you choose one or more **gaming devices**, only those are checked. If you choose none, flows on game ports also need real traffic in both directions (≥ 1.5 KB/s), so a video call on STUN port 3478 does not turn Game Mode on.

If hardware acceleration hides the traffic of a connection (bytes not moving but connection alive), the page reports it. With a gaming device selected, such a connection on game ports still counts as a match.

## Things to know
- **The router's QoS must be off** (QoS > Off). Game Mode replaces it.
- **It needs the line speed**, set on this page or in Line Monitor. Line Monitor's automatic estimate (the maximum seen in 24 hours) **is not enough**: it can be much lower than the real line, so in that case Game Mode does not limit anything and shows a warning.
- While it works it **turns off hardware acceleration** (`fc` / `runner`), because accelerated packets skip the queues. The CPU works harder: above ~500 Mbps it may not reach the limit. In Automatic mode acceleration turns back on at the end of the match. It is not turned back on if you had turned it off yourself (`fc_disable` / `runner_disable`).
- Packets are marked in bits `0x7` (the same as ASUS traditional QoS), chain `GAMEMODE` in `mangle FORWARD`.
- IPv4 only: IPv6 traffic goes into the Normal class (but still counts toward the line limit).
- Guest networks (`br1`, `br2`…) are not limited in download.
- If the firewall or the WAN restarts, the daemon puts rules and queues back within 30 s. If it cannot, it pauses and retries every minute.
- If an iptables/ipset/tc command fails, the page shows a warning with the command; details are in the log.
## Installation
See the step-by-step guide in the [main README](../README.md#installation-windows-terminal-step-by-step).
The **Game Mode** page appears next to Geo-Filter (Game menu). Reload the browser with Ctrl+F5.

## Commands (via SSH)

```sh
sh /jffs/addons/gamemode/gamemode.sh status      # status, queues, matches in progress, upload statistics
sh /jffs/addons/gamemode/gamemode.sh check       # checks that the router has what Game Mode needs (changes no settings)
sh /jffs/addons/gamemode/gamemode.sh on          # "always on" mode
sh /jffs/addons/gamemode/gamemode.sh auto        # automatic mode
sh /jffs/addons/gamemode/gamemode.sh off         # off
sh /jffs/addons/gamemode/gamemode.sh restart
sh /jffs/addons/gamemode/gamemode.sh remount     # reloads the web page after an update
sh /jffs/addons/gamemode/gamemode.sh uninstall
```

To check by hand: `tc -s class show dev eth0`, `tc -s class show dev br0`, `iptables -t mangle -L GAMEMODE -v -n`, `ipset list gm_flow`.
Log: `grep GameMode /tmp/syslog.log`.
