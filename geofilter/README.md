# Geo-Filter per Asuswrt-Merlin

Filtro geografico in stile NetDuma per GT-AX11000 Pro (Asuswrt-Merlin 3006.102.x).
Limita le partite online ai server e ai giocatori che si trovano entro un raggio
dalla tua posizione.

## Funzioni
- **Selezione gioco**: il filtro agisce solo sul traffico del gioco scelto.
  - *Call of Duty / Warzone*: porte UDP 3074-3079. Chat vocali, app video, login e download non vengono toccati.
  - Gli stessi giochi del Game Mode, filtrati sulle porte UDP dei loro server: *Fortnite* (9000-9100),
    *Valorant* (7000-8000, 8180-8181), *Apex Legends* (37000-40000), *EA Sports FC / Battlefield*
    (3659, 9000-9999), *Rocket League* (7000-9000), *Overwatch* (26400-27000),
    *CS2 / Dota 2 / Steam* (27031-27200), *PlayStation Network* (3658), *Xbox Live* (3074).
    Le porte dei servizi di piattaforma (client Steam 27015-27030, test NAT Sony 3478-3479,
    Teredo Xbox 3544) non sono filtrate, altrimenti verrebbero bloccate come server lontani.
    Valorant, EA FC e Rocket League usano intervalli ampi: anche altre app UDP del dispositivo su
    quelle porte (es. Zoom 8801-8810) possono essere bloccate se il server è fuori raggio.
    Per i giochi con server dedicati conta solo la porta remota, così le altre app del dispositivo
    che usano per caso una porta locale in quell'intervallo non vengono toccate.
  - *Tutti i giochi*: tutto il traffico UDP del dispositivo, come nella prima versione.
  - Con ogni profilo i servizi online Activision/Demonware (185.34.106.0/23) non vengono mai bloccati.
  - *Personalizzato*: inserisci tu le porte UDP del gioco (es. `3074-3079,9000`, max 15).
- **Mappa interattiva** nell'interfaccia web del router. Trascini la casa per spostare
  il centro, trascini il pallino sul bordo (o la barra) per cambiare il raggio, oppure
  cerchi una città.
- **Server della partita sulla mappa**: solo il server dove si gioca la partita viene evidenziato
  con un'icona, una linea dalla casa e un riquadro con città, distanza e ping. Gli altri server
  (quelli che Warzone "sonda" dal menu) e i giocatori restano punti colorati. Il router lo
  riconosce perché ha traffico in corso e il maggior numero di byte scambiati.
- **Tabella**: mostra le ultime 10 connessioni; il CSV contiene tutte quelle degli ultimi 10 minuti.
- **Autolocalizza**: posiziona la casa con il GPS/Wi-Fi del browser (solo se apri l'interfaccia
  del router in HTTPS), altrimenti usa la posizione stimata della tua connessione Internet.
- **Scarica CSV**: esporta le connessioni rilevate (separatore `;`, si apre direttamente in Excel).
- **Modalità Filtro**: blocca gli host fuori dal raggio.
- **Modalità Spettatore**: mostra sulla mappa dove si trovano server e giocatori, senza bloccare nulla.
- **Ping Assist**: consente host fuori dal raggio se il loro ping è sotto una soglia.
- **Ping Limit**: appena riconosce il server della partita il router ne misura la latenza
  (ping; se il server non risponde, come quelli Azure di Call of Duty, usa traceroute e prende
  l'ultimo router del data center, mostrato con `~`). Se supera la soglia (es. 60 ms) il server
  viene bloccato per 15 minuti anche se è dentro il raggio: la partita si interrompe e il gioco ne
  cerca un'altra. Le misure restano valide 15 minuti. In modalità Spettatore il server viene
  solo segnalato.
- **Liste Consentiti/Negati**: con i pulsanti nella tabella o sui punti della mappa.
- **Più dispositivi**: filtra solo le console/PC scelti, il resto della rete non viene toccato.
- **Anteprima**: quando cambi il raggio, vedi subito quali host entrerebbero o uscirebbero.
- **Sblocca tutti**: rimuove in un colpo tutti i blocchi temporanei.
- **Italiano / inglese**: la pagina è in italiano se l'interfaccia del router è in italiano,
  in inglese con qualsiasi altra lingua (CSV compreso, con la virgola come separatore).

## Come funziona
1. Ogni 2 secondi il router legge le connessioni attive (`/proc/net/nf_conntrack`)
   dei dispositivi filtrati.
2. Gli IP nuovi vengono geolocalizzati con ip-api.com (a gruppi di 100, max 15 richieste al minuto).
3. Se un host è fuori dal raggio, finisce nell'ipset `GeoFilterBlock` per 1 ora. Una regola
   `iptables` (catena `GEOFILTER` in cima a `FORWARD`) scarta il suo traffico verso e dalla console.
4. Dopo un nuovo blocco si svuota la flow cache Broadcom (`fc flush`), così anche le connessioni
   accelerate in hardware vengono bloccate.

Viene filtrato solo **UDP**, e con un profilo gioco solo sulle porte di quel gioco:
una connessione conta se la porta locale **o** quella remota è nell'elenco. Lo stesso host
resta raggiungibile su tutte le altre porte. L'opzione "Filtra anche TCP" esiste solo
nel profilo "Tutti i giochi".

## Installazione
1. Nel router: **Amministrazione → Sistema**
   - "Enable JFFS custom scripts and configs" = **Sì**
   - "Enable SSH" = **Solo LAN**
2. Dal PC (PowerShell), nella cartella che contiene `geofilter`, crea la cartella sul router
   e copia solo i due file dell'addon (gli altri file della cartella servono solo sul PC):
   ```powershell
   ssh Admin@192.168.50.1 "mkdir -p /jffs/addons/geofilter"
   scp -O geofilter/geofilter.sh geofilter/geofilter.asp Admin@192.168.50.1:/jffs/addons/geofilter/
   ```
   (sostituisci `Admin` e l'IP con i dati del tuo router)
3. Installa:
   ```powershell
   ssh Admin@192.168.50.1 "sh /jffs/addons/geofilter/geofilter.sh install"
   ```
4. Apri l'interfaccia web e premi **Ctrl+F5**. Trovi **Geo-Filter** nel menu
   *Game* (o *System Info*).
5. Imposta la posizione, il raggio e la console, attiva il filtro e premi **Applica**.

Consiglio: assegna alla console un **IP fisso** (LAN → DHCP → prenotazione manuale).

## Comandi (via SSH)
| Comando | Effetto |
|---|---|
| `sh /jffs/addons/geofilter/geofilter.sh status` | Mostra lo stato |
| `... restart` | Ricarica le impostazioni e azzera i blocchi |
| `... flush` | Sblocca tutti gli host |
| `... stop` / `start` | Ferma o avvia il filtro |
| `... remount` | Aggiorna la pagina web dopo aver copiato una nuova versione |
| `... uninstall` | Rimuove l'addon (poi `rm -rf /jffs/addons/geofilter`) |

## Limiti
- La geolocalizzazione degli IP non è perfetta: i server cloud (Azure, AWS) a volte
  risultano nella sede dell'azienda invece che nel data center.
- I primissimi pacchetti verso un nuovo host passano, finché non arriva la geolocalizzazione (1-5 s).
- Ping Limit agisce sul server già scelto dal gioco: la prima partita su un server lento
  viene interrotta (dopo pochi secondi), non evitata. La stima con traceroute è di
  pochi ms inferiore al ping reale, quindi lascia un margine nella soglia.
- Solo IPv4. Se la console usa IPv6 per giocare, disattiva IPv6 per la console o sulla LAN.
- Gli IP dei giocatori vengono inviati a ip-api.com per la geolocalizzazione.
- Se un gioco ti disconnette o non trova partite, aggiungi il server di matchmaking ai
  **Consentiti** oppure aumenta il raggio.
