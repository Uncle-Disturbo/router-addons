# Aggiorna Geo-Filter, Monitor Linea e Game Mode sul router (GT-AX11000 Pro).
# Uso (dalla cartella degli addon):  .\aggiorna-addon.ps1 -Router User@192.168.50.1
# Sostituisci User con il nome utente del router e l'IP con quello del tuo router.
# La password del router viene chiesta due volte (scp e ssh).
# Le impostazioni restano: "install" non sovrascrive i valori gia' salvati
# e non duplica gli hook in /jffs/scripts.
param([string]$Router = "User@192.168.50.1")

$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot
$router = $Router

$files = @(
    "geofilter/geofilter.sh", "geofilter/geofilter.asp",
    "netmon/netmon.sh",       "netmon/netmon.asp",
    "gamemode/gamemode.sh",   "gamemode/gamemode.asp"
)
foreach ($f in $files) { if (-not (Test-Path $f)) { throw "Manca $f" } }

Write-Host "1/2 Copio i file nel router..."
scp -O @files "${router}:/tmp/"
if ($LASTEXITCODE -ne 0) { throw "scp fallito" }

# Ordine: Geo-Filter -> Monitor Linea -> Game Mode (ognuno legge dati del precedente)
$remote = @(
    "mkdir -p /jffs/addons/geofilter /jffs/addons/netmon /jffs/addons/gamemode",
    "for a in gamemode netmon geofilter; do [ -f /jffs/addons/`$a/`$a.sh ] && sh /jffs/addons/`$a/`$a.sh stop; true; done",
    "cd /tmp",
    "mv -f geofilter.sh geofilter.asp /jffs/addons/geofilter/",
    "mv -f netmon.sh netmon.asp /jffs/addons/netmon/",
    "mv -f gamemode.sh gamemode.asp /jffs/addons/gamemode/",
    "for a in geofilter netmon gamemode; do echo; echo == `$a; sh /jffs/addons/`$a/`$a.sh install; true; done",
    "echo",
    "echo AGGIORNAMENTO_OK"
) -join " && "

Write-Host "2/2 Fermo, aggiorno e riavvio gli addon..."
$out = ssh $router $remote
$out | ForEach-Object { Write-Host $_ }
if (-not ($out -match "AGGIORNAMENTO_OK")) { throw "aggiornamento non completato sul router" }

Write-Host ""
Write-Host "Fatto. Ricarica la pagina del router con Ctrl+F5."
