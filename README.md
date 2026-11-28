# Router addons (ASUS GT-AX11000 Pro, Asuswrt-Merlin)

Addon in stile NetDuma per il router, con pagina web integrata nell'interfaccia del router (IT/EN).

| Cartella | Addon | Cosa fa |
|---|---|---|
| [geofilter](geofilter/) | Geo-Filter | Blocca i server di gioco in base alla zona geografica |
| [netmon](netmon/) | Monitor Linea | Ping, jitter e registro degli eventi di lag |
| [gamemode](gamemode/) | Game Mode | Priorità al traffico di gioco (HTB, auto/sempre) |

Ogni cartella ha il suo README con installazione e uso.

## Aggiornare tutti gli addon sul router

```powershell
.\aggiorna-addon.ps1
```

Copia gli script nel router via `scp`, li ferma, li reinstalla e li riavvia senza perdere le impostazioni.
