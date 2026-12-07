# Samsung Xpress C410W → AirPrint (Home Assistant Add-on)

Macht den Samsung Xpress C410W für iPhone, iPad und Mac per AirPrint nutzbar. Ein
Home-Assistant-Add-on stellt eine CUPS-Queue mit AirPrint-Ankündigung (Bonjour) bereit und
übersetzt Druckjobs mit dem originalen Samsung-Linux-Treiber (ULD) in die Druckersprache SPL.

## Warum so

- Der Drucker meldet `image/urf` (Apple Raster), druckt es aber nicht – Jobs werden still
  verworfen. Ein reiner mDNS-Proxy reicht deshalb nicht.
- Der Samsung ULD (`rastertospl`) existiert nur als x86_64-Binary. Im Container läuft er auf
  dem Raspberry Pi über `qemu-x86_64-static` (User-Mode-Emulation, kein binfmt auf dem Host
  nötig). Eine A4-Seite braucht ca. 1–3 s.
- Der ULD wird beim Image-Build direkt von HP geladen (SHA-256-geprüft) und nicht im Repo
  mitgeliefert.

```
iPhone/Mac ──AirPrint (IPP, PDF/URF)──▶ HA-Add-on: CUPS ─▶ pdftoraster ─▶ rastertospl (qemu) ──RAW :9100──▶ C410W
```

## Installation in Home Assistant

1. **Einstellungen → Add-ons → Add-on-Store → ⋮ → Repositories** und die URL dieses
   Repos hinzufügen. Alternativ den Ordner `samsung_airprint/` per Samba-/SSH-Add-on nach
   `/addons/` kopieren; dann erscheint es unter „Lokale Add-ons“ (ggf. ⋮ → „Nach Updates
   suchen“).
2. Add-on **Samsung AirPrint** installieren. Der erste Build auf dem Pi dauert einige
   Minuten.
3. Optionen prüfen (siehe unten) und starten.
4. Auf dem iPhone: Teilen → Drucken → **Samsung Xpress C410W @ homeassistant-print**.

## Optionen

| Option | Default | Bedeutung |
|---|---|---|
| `printer_uri` | `socket://DRUCKER-IP:9100` | **Pflicht:** IP des Druckers eintragen. Am besten feste IP per DHCP-Reservierung. |
| `printer_name` | `Samsung_C410` | CUPS-Queue-Name |
| `printer_description` | `Samsung Xpress C410W` | Anzeigename bei AirPrint |
| `page_size` | `A4` | Standardformat |
| `mdns_hostname` | `homeassistant-print` | Eigener mDNS-Hostname, kollidiert so nicht mit `homeassistant.local` |
| `log_level` | `warn` | CUPS-Loglevel (`info`/`debug` zur Fehlersuche) |
| `report_supply_levels` | `true` | Tonerstände per SNMP an iPhone/CUPS melden. `false` hängt `snmp=false` an die URI, z. B. bei falschen „Toner leer“-Warnungen durch Fremd- oder nachgefüllten Toner. |
| `retry_failed_jobs` | `false` | `true`: CUPS wiederholt fehlgeschlagene Jobs (`retry-job`, Achtung Mehrfachdrucke). `false`: Job wird abgebrochen (`abort-job`). |

CUPS-Weboberfläche (nur lesend, Jobs ansehen): `http://homeassistant.local:631/`.

## Lokal testen (Docker, arm64)

`DRUCKER-IP` durch die IP des Druckers ersetzen.

```sh
cd samsung_airprint
docker build --platform linux/arm64 -t samsung-airprint:test .
mkdir -p /tmp/sap && echo '{"printer_uri":"socket://DRUCKER-IP:9100","printer_name":"Samsung_C410","printer_description":"Samsung Xpress C410W","page_size":"A4","mdns_hostname":"homeassistant-print","log_level":"info"}' > /tmp/sap/options.json
docker run --rm -v /tmp/sap:/data samsung-airprint:test
```

## Troubleshooting

- **Drucker taucht auf dem iPhone nicht auf:** Add-on-Log prüfen. Die Zeile
  `announced as … on <iface>` muss das LAN-Interface nennen. Vom Mac aus:
  `dns-sd -B _universal._sub._ipp._tcp local.`
- **Job hängt / Fehler im Filter:** `log_level: debug` setzen und das Add-on-Log prüfen.
- **Kurze „Toner leer“-Meldung am iPhone:** kommt aus den SNMP-Füllständen des Druckers. Sie ist bei
  nachgefülltem Toner oft falsch und kann mit `report_supply_levels: false` abgeschaltet werden.
- **`toner-empty-error`:** Der Drucker meldet das per IPP, druckt per RAW/9100 aber trotzdem.
  Die Queue geht direkt über Port 9100 und ist davon nicht betroffen.
- Ränder: Der Drucker hat ca. 4 mm unbedruckbaren Rand.
- **Mehrfachdrucke:** Bei `socket://`-URIs hängt das Add-on automatisch `waiteof=false` an, und die
  Queue bricht fehlgeschlagene Jobs ab, statt sie zu wiederholen (`retry_failed_jobs: false`). Ein Verbindungsfehler
  am Jobende führt so nicht mehr zu bis zu 6 identischen Ausdrucken. Der Jobverlauf bleibt 1 Tag
  erhalten (`http://homeassistant.local:631/jobs?which_jobs=all`).


## Lizenz & Hinweise

Der Code in diesem Repository steht unter der [MIT-Lizenz](LICENSE).

**Samsung Unified Linux Driver (ULD):** Der Treiber ist proprietäre Software von Samsung/HP und
unterliegt deren Endbenutzer-Lizenzvertrag (EULA). Er ist **nicht** Teil dieses Repositories und
fällt nicht unter die MIT-Lizenz. Beim Bauen des Images wird er direkt von HP heruntergeladen.
Wer das Add-on baut, muss die EULA selbst akzeptieren und einhalten. Sie liegt im ULD-Archiv
unter `uld/noarch/license/eula.txt`.

Die EULA verbietet die Weitergabe des Treibers. **Bitte keine vorgebauten Images mit dem
Treiber veröffentlichen** (z. B. auf Docker Hub oder ghcr.io). Home Assistant baut das Add-on
lokal auf dem eigenen Gerät.

**Marken:** Samsung ist eine Marke der Samsung Electronics Co., Ltd., AirPrint eine Marke der
Apple Inc. Dieses Projekt ist nicht mit Samsung, HP oder Apple verbunden und wird von ihnen
weder unterstützt noch geprüft.
