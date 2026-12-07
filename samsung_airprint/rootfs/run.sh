#!/bin/bash
set -euo pipefail

OPTIONS=/data/options.json
opt() { jq -r --arg k "$1" --arg d "${2-}" 'if has($k) then .[$k] else $d end' "$OPTIONS"; }

PRINTER_URI=$(opt printer_uri)
PRINTER_NAME=$(opt printer_name)
PRINTER_DESC=$(opt printer_description)
PAGE_SIZE=$(opt page_size)
MDNS_HOST=$(opt mdns_hostname)
LOG_LEVEL=$(opt log_level)
SUPPLY_LEVELS=$(opt report_supply_levels true)
RETRY_JOBS=$(opt retry_failed_jobs false)
PPD=/usr/share/cups/model/uld-samsung/Samsung_C410_Series.ppd

if [[ "$PRINTER_URI" == *DRUCKER-IP* ]]; then
    echo "[samsung_airprint] Bitte in den Add-on-Optionen printer_uri setzen, z. B. socket://<IP des Druckers>:9100" >&2
    exit 1
fi

sed -i "s/^LogLevel .*/LogLevel ${LOG_LEVEL}/" /etc/cups/cupsd.conf

# HA's host network carries docker/hassio bridges; announcing on them confuses clients.
IFACE=$(ip -4 route show default | awk '{print $5; exit}')
cat > /etc/avahi/avahi-daemon.conf <<EOF
[server]
host-name=${MDNS_HOST}
use-ipv4=yes
use-ipv6=no
allow-interfaces=${IFACE}
ratelimit-interval-usec=1000000
ratelimit-burst=1000

[publish]
publish-hinfo=no
publish-workstation=no
publish-aaaa-on-ipv4=no

[reflector]
enable-reflector=no
EOF

mkdir -p /run/dbus /run/avahi-daemon /run/cups
rm -f /run/dbus/pid /run/avahi-daemon/pid
dbus-daemon --system --fork
avahi-daemon --daemonize --no-chroot

/usr/sbin/cupsd -f &
CUPSD_PID=$!
for _ in $(seq 30); do
    lpstat -r >/dev/null 2>&1 && break
    sleep 1
done

add_uri_param() {
    [[ "$PRINTER_URI" == *"$1="* ]] && return
    if [[ "$PRINTER_URI" == *\?* ]]; then
        PRINTER_URI="${PRINTER_URI}&$1=$2"
    else
        PRINTER_URI="${PRINTER_URI%/}/?$1=$2"
    fi
}

if [[ "$PRINTER_URI" == socket://* ]]; then
    # If the printer resets the RAW connection instead of closing it, waiteof makes the
    # socket backend report a retryable error and CUPS reprints the whole job.
    add_uri_param waiteof false
    [[ "$SUPPLY_LEVELS" == true ]] || add_uri_param snmp false
fi

[[ "$RETRY_JOBS" == true ]] && ERROR_POLICY=retry-job || ERROR_POLICY=abort-job

lpadmin -x "$PRINTER_NAME" 2>/dev/null || true
lpadmin -p "$PRINTER_NAME" -E \
    -D "$PRINTER_DESC" -L "Home Assistant" \
    -v "$PRINTER_URI" -P "$PPD" \
    -o printer-is-shared=true \
    -o printer-error-policy="$ERROR_POLICY" \
    -o PageSize="$PAGE_SIZE" -o media="$PAGE_SIZE"
lpadmin -d "$PRINTER_NAME"

echo "[samsung_airprint] ${PRINTER_NAME} -> ${PRINTER_URI} (error policy ${ERROR_POLICY}), announced as ${MDNS_HOST}.local on ${IFACE}"
wait "$CUPSD_PID"
