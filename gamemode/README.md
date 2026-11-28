# Game Mode (Asuswrt-Merlin)

Priorità del traffico di gioco sulle altre connessioni, come la *Traffic Prioritisation* del NetDuma.
Per GT-AX11000 Pro con Asuswrt-Merlin 3006.102.x.

## Come funziona

1. Il router **limita la linea** al 90% (regolabile) della sua velocità reale. Così la coda si forma nel router e non nel modem del provider, e il router può decidere l'ordine dei pacchetti.
2. Ogni pacchetto finisce in una delle 4 **classi** (HTB + fq_codel): download sull'interfaccia LAN `br0`, upload su quella WAN (`eth0`, o `ppp0` con PPPoE).

| Classe  | Ordine | Garantita | Massimo | Chi ci finisce |
|---------|:------:|:---------:|:-------:|----------------|
| Gioco   | 0 | 15% | tutta | partite rilevate, porte dei giochi scelti |
| Alta    | 1 | 25% | tutta | dispositivi ad alta priorità, DNS |
| Normale | 2 | 50% | tutta | tutto il resto |
| Bassa   | 3 | 10% | tetto impostato (50%) | dispositivi a bassa priorità |

3. **Modi**
   - **Automatico**: il daemon guarda le connessioni ogni 4 s. Quando vede una partita accende le code; le spegne 90 s dopo l'ultimo traffico di gioco.
   - **Sempre attivo**: code sempre accese.
   - **Spento**.

### Come riconosce una partita
- **Porte dei giochi** scelti (profili: CoD/Warzone, Fortnite, Valorant, Apex, EA FC, Rocket League, Overwatch, CS2/Steam, PSN, Xbox) e porte personalizzate (`r:` porta del server, `l:` porta locale). Queste hanno priorità dal primo pacchetto.
- **Rilevamento automatico**: un flusso UDP verso Internet con porta remota ≥ 1024, traffico nei due sensi e tra 1,5 e 150 KB/s. VPN, STUN, Zoom e Meet sono esclusi. Il server trovato entra nella lista `gm_flow` (ipset, 10 minuti dall'ultimo pacchetto).
- **Geo-Filter**: se è installato, il server della partita che rileva lui ha sempre priorità.

Se scegli uno o più **dispositivi da gioco**, controlla solo quelli. Se non ne scegli nessuno, anche i flussi sulle porte dei giochi devono avere traffico vero nei due sensi (≥ 1,5 KB/s), così una videochiamata sulla porta STUN 3478 non accende il Game Mode.

Se l'accelerazione hardware nasconde il traffico di una connessione (byte fermi ma connessione viva), la pagina lo segnala. Con un dispositivo da gioco scelto, una connessione così sulle porte dei giochi conta comunque come partita.

## Cose da sapere
- **La QoS del router deve essere spenta** (QoS > Off). Il Game Mode la sostituisce.
- **Serve la velocità della linea**, impostata nella pagina o nel Monitor Linea. La stima automatica del Monitor Linea (il massimo visto in 24 ore) **non basta**: può essere molto più bassa della linea vera, quindi in quel caso il Game Mode non limita nulla e mostra un avviso.
- Mentre lavora **spegne l'accelerazione hardware** (`fc` / `runner`), perché i pacchetti accelerati saltano le code. La CPU lavora di più: oltre i ~500 Mbps potrebbe non arrivare al limite. In modo Automatico l'accelerazione torna accesa a fine partita. Non viene riaccesa se l'avevi spenta tu (`fc_disable` / `runner_disable`).
- I pacchetti sono marcati nei bit `0x7` (gli stessi della QoS tradizionale ASUS), catena `GAMEMODE` in `mangle FORWARD`.
- Solo IPv4: il traffico IPv6 va nella classe Normale (ma rientra comunque nel limite della linea).
- Le reti ospiti (`br1`, `br2`…) non sono limitate in download.
- Se il firewall o la WAN si riavviano, il daemon rimette regole e code entro 30 s. Se non ci riesce si mette in pausa e riprova ogni minuto.
- Se un comando iptables/ipset/tc fallisce, la pagina mostra un avviso con il comando; i dettagli sono nel log.

## Installazione

```sh
scp -O -r gamemode Admin@192.168.50.1:/jffs/addons/
ssh Admin@192.168.50.1
sh /jffs/addons/gamemode/gamemode.sh install
```

La pagina **Game Mode** compare accanto al Geo-Filter (menu Game). Ricarica il browser con Ctrl+F5.

## Comandi

```sh
gamemode.sh status      # stato, code, partite in corso, statistiche upload
gamemode.sh on          # modo "sempre attivo"
gamemode.sh auto        # modo automatico
gamemode.sh off         # spento
gamemode.sh restart
gamemode.sh remount     # ricarica la pagina web dopo un aggiornamento
gamemode.sh uninstall
```

Per controllare a mano: `tc -s class show dev eth0`, `tc -s class show dev br0`, `iptables -t mangle -L GAMEMODE -v -n`, `ipset list gm_flow`.
Log: `grep GameMode /tmp/syslog.log`.
