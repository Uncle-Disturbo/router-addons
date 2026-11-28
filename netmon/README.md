# Monitor Linea per Asuswrt-Merlin

Monitor della qualità della connessione per GT-AX11000 Pro (Asuswrt-Merlin 3006.102.x).
Ti dice **quando** il ping sale, **di quanto**, **perché** e **chi** in casa lo sta causando.

## Cosa mostra
- **Riquadri in tempo reale**: ping e jitter verso il gateway del provider, verso Internet
  (1.1.1.1) e verso il server della partita; pacchetti persi nell'ultimo minuto; download e
  upload con la percentuale della linea usata.
- **Grafico degli ultimi 5 minuti**: le tre linee di ping e la banda, i pacchetti persi
  (segni rossi) e la soglia di lag. Clicca sulla legenda per nascondere una linea.
- **Dispositivi che usano la linea adesso**: chi sta scaricando o caricando e a che velocità.
- **Eventi di lag**: ogni volta che il ping verso Internet supera la *base + soglia* per almeno
  3 secondi. Per ogni evento vedi il ping (base → picco), la durata, la banda, il dispositivo più
  attivo nel momento peggiore, se eri in partita e la **causa**:
  | Causa | Significato |
  |---|---|
  | Linea satura in download / upload | La linea era piena (≥ 60%): è **bufferbloat**. Si risolve in casa con un limitatore di banda (QoS/CAKE) o un "Game Mode". |
  | Rete del provider | Il ping sale già al gateway del provider con la linea non piena: è congestione del provider. |
  | Oltre il provider | Il gateway è stabile ma Internet no: il problema è sul percorso verso i server. |
- **Diagnosi delle ultime 24 ore**: riassunto degli eventi con la causa più frequente e un consiglio.
- **Partite**: inizio, durata, server (con città), ping medio/min/max, jitter, pacchetti persi e lag
  durante la partita. Una partita viene salvata se dura almeno 1 minuto.
- **Storico 1/6/24 ore** per minuto: ping medio e massimo, gateway, server partita, % persi, download.
- **A che ore la linea va peggio**: ping medio per ora del giorno negli ultimi 7 o 30 giorni,
  con l'ora migliore e quella peggiore per giocare.
- **Scarica CSV 24h**: i dati minuto per minuto (separatore `;`, si apre in Excel).

## Lingua
La pagina è in **italiano** se l'interfaccia del router è in italiano, altrimenti in **inglese**
(nel menu compare come *Line Monitor*). Se cambi la lingua del router, la voce di menu si aggiorna
con `... remount` o al riavvio successivo. Il CSV in inglese usa `,` come separatore e il punto
decimale. I comandi SSH e i messaggi di log restano in italiano.

## Come funziona
- Ogni secondo il router fa un ping al gateway del provider, a Internet e al server della partita,
  e legge i byte dell'interfaccia WAN (`/sys/class/net/<wan>/statistics`).
- Ogni 5 secondi legge le connessioni (`/proc/net/nf_conntrack`) per calcolare il traffico di ogni
  dispositivo e trovare il server della partita.
- **Server della partita**: se il Geo-Filter è installato e attivo usa quello che rileva lui,
  altrimenti prende il flusso UDP con più traffico (≥ 2 KB/s) del dispositivo da gioco
  verso una porta remota ≥ 1024 (così sono esclusi DNS, NTP, QUIC/443 e gli altri servizi standard).
- **Base**: il ping minimo dell'ultima ora. Un evento di lag inizia dopo 3 ping consecutivi sopra
  *base + soglia* (30 ms di default) e finisce dopo 5 ping normali.
- **Gateway del provider (auto)**: se il router ha un IP pubblico è il gateway WAN; se è dietro un
  modem (IP WAN privato) è il salto successivo al modem nel traceroute.
- Dati in RAM (`/tmp/netmon`): ultime 2 ore al secondo e 24 ore al minuto.
  Su JFFS (`/jffs/addons/netmon/data`), così restano dopo un riavvio: eventi di lag e partite
  (ultimi 300) e aggregati orari (circa 90 giorni). Su JFFS si aggiunge una riga all'ora e una a
  ogni evento o partita; i file vengono riscritti per intero solo quando superano il limite del 10%.

## Installazione
1. Nel router: **Amministrazione → Sistema**, "Enable JFFS custom scripts and configs" = **Sì**
   e "Enable SSH" = **Solo LAN** (già fatto per il Geo-Filter).
2. Dal PC, in PowerShell, nella cartella che contiene `netmon`:
   ```powershell
   scp -O -r netmon Admin@192.168.50.1:/jffs/addons/
   ```
3. Installa:
   ```powershell
   ssh Admin@192.168.50.1 "sh /jffs/addons/netmon/netmon.sh install"
   ```
4. Apri l'interfaccia web del router e premi **Ctrl+F5**. Trovi **Monitor Linea** (o **Line
   Monitor** se il router è in inglese) nel menu *Game*, accanto al Geo-Filter.
5. Controlla il **dispositivo da gioco** (se il Geo-Filter è configurato viene preso da lì) e,
   se la conosci, la **velocità della linea**. Premi **Applica**.

Per aggiornare dopo una modifica: copia di nuovo la cartella con `scp`, poi
`sh /jffs/addons/netmon/netmon.sh restart` e `... remount`.

## Comandi (via SSH)
| Comando | Effetto |
|---|---|
| `sh /jffs/addons/netmon/netmon.sh status` | Mostra lo stato e l'ultimo campione |
| `... restart` | Riavvia il monitor |
| `... stop` / `start` | Ferma o avvia il monitor |
| `... clear` | Cancella lo storico (eventi, partite, profilo orario) |
| `... remount` | Aggiorna la pagina web dopo aver copiato una nuova versione |
| `... uninstall` | Rimuove l'addon (poi `rm -rf /jffs/addons/netmon` per cancellare anche lo storico) |

## Limiti
- Molti server di gioco (per esempio quelli di Warzone su Azure) **bloccano il ping**: se il server
  non risponde nei primi 10 secondi, il router smette di pingarlo e la latenza verso di lui risulta
  "non misurata" (non "persa"). Il riquadro e lo storico partite mostrano "non risponde al ping".
- Il traffico per dispositivo viene dai contatori delle connessioni: con l'accelerazione hardware
  attiva può essere aggiornato in ritardo. I totali di download e upload (interfaccia WAN) sono
  sempre affidabili.
- La velocità "stimata" è il massimo visto nelle ultime 24 ore: finché non hai mai riempito la
  linea, la percentuale d'uso risulta più alta del vero. Meglio inserire la velocità reale.
- Rete LAN letta da `lan_ipaddr`/`lan_netmask`; solo IPv4.
- L'IP del server della partita viene mandato a ip-api.com per sapere la città, solo se il
  Geo-Filter non l'ha già trovata.
- Legge `/tmp/geofilter/hosts` del Geo-Filter (campi: IP, dispositivo, ultima volta visto,
  tipo `match`). Se in futuro cambia quel formato, il monitor usa il proprio rilevamento.
