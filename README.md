# Router add-ons for ASUS GT-AX11000 Pro (Asuswrt-Merlin)

Three NetDuma-style gaming add-ons for ASUS routers running **Asuswrt-Merlin 3006.102.x**.
Each add-on gets its own page in the router's web interface, under the **Game** menu.

| Add-on | What it does |
|---|---|
| [**Geo-Filter**](geofilter/) | Only lets you play on servers and with players within a set distance of your home |
| [**Line Monitor**](netmon/) | Measures ping, jitter and packet loss every second, records every lag spike and tells you its cause |
| [**Game Mode**](gamemode/) | Sends game packets ahead of downloads, streaming and updates from other devices |

The add-ons work on their own, but they work better together. Line Monitor and Game Mode use the match server that Geo-Filter detects, and Game Mode can use the line speed you set in Line Monitor.

The pages switch language automatically: **Italian** if the router's interface is in Italian, **English** for any other language.

> The screenshots below use **demo data** (made-up devices, documentation IP addresses and a sample home position), and the router menu around each page is simplified.

---

## Geo-Filter

![Geo-Filter](docs/screenshots/geofilter-top.png)

**How it works**

1. Every 2 seconds the router reads the active connections of the devices you selected (for example your console).
2. It looks up the location of each new IP address with ip-api.com.
3. If a game server or player is **outside the circle** on the map, the router blocks traffic to and from it for 1 hour. The game then looks for another match.
4. The **match server** (the one with the most traffic right now) is highlighted on the map with a 🎮 icon, its city, distance and ping.

**Main features**

- **Game profiles**: the filter only touches the traffic of the game you choose. Profiles include Call of Duty / Warzone, Fortnite, Valorant, Apex Legends, EA Sports FC / Battlefield, Rocket League, Overwatch, CS2 / Dota 2 / Steam, PlayStation Network, Xbox Live, all UDP traffic, or your own ports. Login, chat and downloads are never blocked.
- **Interactive map**: drag the house to move your home, drag the white dot (or use the slider) to change the radius, or search for a city.
- **Ping Limit**: if the match server's ping is above a threshold (for example 60 ms), it is blocked for 15 minutes even if it is inside the circle.
- **Ping Assist**: allows servers outside the circle when their ping is low enough.
- **Spectator mode**: shows where servers and players are without blocking anything.
- **Allow / Deny lists**, a **preview** of what changes when you move the radius, and a **CSV export** of all connections.

<details>
<summary>Full page</summary>

![Geo-Filter, full page](docs/screenshots/geofilter.png)
</details>

More details: [geofilter/README.md](geofilter/README.md)

---

## Line Monitor

![Line Monitor](docs/screenshots/netmon-top.png)

**How it works**

1. Every second the router pings three targets: your **ISP gateway**, the **Internet** (1.1.1.1 by default) and the **game server** you are playing on. It also reads how much download and upload the line is using.
2. Every 5 seconds it checks which device in the house is using the line, and how much.
3. When the Internet ping rises more than 30 ms (adjustable) above normal for at least 3 seconds, it records a **lag event** with its cause:

| Cause | Meaning |
|---|---|
| **Line saturated (download / upload)** | The line was at least 60% full. This is *bufferbloat*, and you can fix it at home with Game Mode. |
| **ISP network** | Ping already rises at the provider's gateway while your line is not full. Your ISP's network is congested. |
| **Beyond the ISP** | The gateway is stable but the Internet ping rises. The problem is on the route to the servers. |

**What the page shows**

- Live tiles and a 5-minute chart (ping lines, bandwidth, lost packets, lag threshold).
- The devices using the line right now.
- The lag events, each with its cause, the busiest device at the time and whether you were in a match.
- A diagnosis of the last 24 hours, with a suggested fix.
- Your matches: server, duration, average/min/max ping, jitter, packet loss.
- A 1 / 6 / 24 hour history, plus a "when is the line worst" chart that shows the best and worst hour to play.
- A 24-hour CSV export.

<details>
<summary>Full page</summary>

![Line Monitor, full page](docs/screenshots/netmon.png)
</details>

More details: [netmon/README.md](netmon/README.md)

---

## Game Mode

![Game Mode](docs/screenshots/gamemode-top.png)

**How it works**

1. The router limits the line to 90% (adjustable) of its real speed. The queue then builds up inside the router, which can choose the order of the packets, instead of inside the ISP's modem.
2. Each packet goes into one of four **priority classes**:

| Class | Order | Who goes there |
|---|:---:|---|
| **Game** | 1 | Detected matches, ports of the selected games, the Geo-Filter match server |
| **High** | 2 | Devices you mark as High (e.g. a work laptop), DNS |
| **Normal** | 3 | Everything else |
| **Low** | 4 | Devices you mark as Low (e.g. a TV or a PC that downloads a lot), with a bandwidth cap |

3. **Modes**:
   - **Automatic**: turns on when a match starts and turns off 90 seconds after it ends.
   - **Always on**.
   - **Off**.

**Things to know**

- The router's own **QoS must be off** (QoS → Off). Game Mode replaces it.
- **Enter your real line speed** (from a speed test run with the other devices off), on this page or in Line Monitor.
- While Game Mode is active, **hardware acceleration is turned off**, because accelerated packets skip the queues. The router CPU works harder, and above about 500 Mbps it may not reach full speed. In Automatic mode hardware acceleration turns back on when the match ends.

<details>
<summary>Full page</summary>

![Game Mode, full page](docs/screenshots/gamemode.png)
</details>

More details: [gamemode/README.md](gamemode/README.md)

---

## Installation (Windows Terminal, step by step)

You need:

- an ASUS router with **Asuswrt-Merlin 3006.102.x** (tested on the GT-AX11000 Pro);
- a Windows 10 or 11 PC on the same network. Windows already includes the `ssh` and `scp` commands.

In the commands below, the router is `192.168.50.1` and the user name is `admin`. Replace them with your router's address and the user name you use to log in to its web page. The user name is case-sensitive.

### Step 1: Prepare the router

In the router's web interface, open **Administration → System** and set:

- **Enable JFFS custom scripts and configs** = **Yes**
- **Enable SSH** = **LAN only**

Click **Apply**.

For **Game Mode** only: also open **QoS** and turn it **Off**.

### Step 2: Open Windows Terminal

Press **Start**, type `Terminal` and open **Terminal** (or **Windows PowerShell**). All the following commands go there.

Check that `ssh` is available:

```powershell
ssh -V
```

You should see something like `OpenSSH_for_Windows_9.x`. If the command is not found, open **Settings → System → Optional features**, then add **OpenSSH Client**.

### Step 3: Download the add-ons

**Option A, with Git** (install it once with `winget install Git.Git`, then reopen the Terminal):

```powershell
cd $HOME\Downloads
```

```powershell
git clone https://github.com/Uncle-Disturbo/router-addons.git
```

```powershell
cd router-addons
```

**Option B, without Git**: on the GitHub page click **Code → Download ZIP**, then:

```powershell
cd $HOME\Downloads
```

```powershell
Expand-Archive router-addons-main.zip -DestinationPath .
```

```powershell
cd router-addons-main
```

### Step 4: Set the router address

Run this once in the Terminal window. The next commands use it, so keep the same window open.

```powershell
$router = "admin@192.168.50.1"
```

### Step 5: Copy the add-ons to the router

The first time you connect, `ssh` asks whether you trust the router: type `yes`. Then it asks for the router password: the password does not appear as you type it.

Create the folders on the router:

```powershell
ssh $router "mkdir -p /jffs/addons/geofilter /jffs/addons/netmon /jffs/addons/gamemode"
```

Copy the files. Each add-on needs only its `.sh` and `.asp` files:

```powershell
scp -O geofilter/geofilter.sh geofilter/geofilter.asp netmon/netmon.sh netmon/netmon.asp gamemode/gamemode.sh gamemode/gamemode.asp "${router}:/tmp/"
```

```powershell
ssh $router "cd /tmp && mv -f geofilter.sh geofilter.asp /jffs/addons/geofilter/ && mv -f netmon.sh netmon.asp /jffs/addons/netmon/ && mv -f gamemode.sh gamemode.asp /jffs/addons/gamemode/"
```

> `-O` makes `scp` use the classic copy protocol, which the router's SSH server (Dropbear) needs.

### Step 6: Install

Install them in this order, because each add-on reads data from the one before:

```powershell
ssh $router "sh /jffs/addons/geofilter/geofilter.sh install"
```

```powershell
ssh $router "sh /jffs/addons/netmon/netmon.sh install"
```

```powershell
ssh $router "sh /jffs/addons/gamemode/gamemode.sh install"
```

You only want some of the add-ons? Copy and install just those. Each one also works on its own.

### Step 7: Open the pages

Open the router's web interface and press **Ctrl+F5** to reload it. In the **Game** menu you now find **Geo-Filter**, **Line Monitor** and **Game Mode**. Then set each one up:

1. **Geo-Filter**: tick your console or PC, set your home and the radius on the map, choose the game, tick **Enable Geo-Filter** and click **Apply**.
2. **Line Monitor**: choose the **gaming device**, enter your **line speed** and click **Apply**.
3. **Game Mode**: check the line speed, tick the games and your gaming device, choose **Automatic** and click **Apply**.

Tip: give the console a fixed IP address (**LAN → DHCP Server → Manually assigned IP**), so the add-ons always find it.

### Updating

After downloading a new version (`git pull`, or a new ZIP), run the update script from the add-ons folder:

```powershell
powershell -ExecutionPolicy Bypass -File .\aggiorna-addon.ps1
```

It copies the files, stops the add-ons, reinstalls them and starts them again. Your settings are kept. The script uses `Admin@192.168.50.1`; if your router is different, edit the `$router` line at the top of the script first.

### Uninstalling

```powershell
ssh $router "sh /jffs/addons/gamemode/gamemode.sh uninstall; sh /jffs/addons/netmon/netmon.sh uninstall; sh /jffs/addons/geofilter/geofilter.sh uninstall"
```

```powershell
ssh $router "rm -rf /jffs/addons/gamemode /jffs/addons/netmon /jffs/addons/geofilter"
```

The second command also deletes the Line Monitor history.

### Useful commands

| Command | Effect |
|---|---|
| `ssh $router "sh /jffs/addons/geofilter/geofilter.sh status"` | Geo-Filter status (same for `netmon` and `gamemode`) |
| `... restart` | Restart the add-on |
| `... stop` / `... start` | Stop or start it |
| `... remount` | Reload the web page after copying a new version |
| `ssh $router "grep -E 'GeoFilter\|NetMon\|GameMode' /tmp/syslog.log \| tail -n 30"` | Last log lines of the add-ons |

---

## Limits

- IPv4 only.
- IP geolocation is not perfect: cloud servers (Azure, AWS) are sometimes placed at the company's headquarters instead of the data center.
- Geo-Filter and Line Monitor send the IP addresses of game servers and players to ip-api.com to find their location.
- Game Mode has not yet been tested on real hardware.

## Other files

`geofilter/gui`, `GeoFilter.ps1` and the `GeoFilter-*.bat` files are optional Windows tools for the Geo-Filter of a **NetDuma R2** router (DumaOS). The ASUS add-on does not need them.
