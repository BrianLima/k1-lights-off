#!/bin/sh
# Run this on the printer, in the same folder as led_idle.cfg.
# CFG and NO_RESTART=1 are for testing on a copy of the config.

CFG=${CFG:-/usr/data/printer_data/config}
NO_RESTART=${NO_RESTART:-}
API=http://127.0.0.1:7125
SRC=$(cd "$(dirname "$0")" && pwd)
STAMP=$(date +%Y%m%d-%H%M%S)

fail() {
    echo "Stopped: $1"
    exit 1
}

CURL=$(command -v curl || echo /usr/data/helper-script/files/fixes/curl)
[ -x "$CURL" ] || fail "curl not found"
[ -f "$SRC/led_idle.cfg" ] || fail "led_idle.cfg is not next to this script"
[ -f "$CFG/printer.cfg" ] || fail "no printer.cfg in $CFG"
find "$CFG" -name '*.cfg' -exec grep -lE '^\[output_pin LED\]' {} \; | grep -q . \
    || fail "no [output_pin LED] in the config"

STATUS=$("$CURL" -s "$API/printer/objects/query?print_stats=state&extruder=target&heater_bed=target&configfile=save_config_pending")
echo "$STATUS" | grep -qE '"state": ?"(standby|complete|cancelled)"' \
    || fail "couldn't confirm that the printer is idle"
[ "$(echo "$STATUS" | grep -oE '"target": ?0(\.0)?[,}]' | wc -l)" -eq 2 ] \
    || fail "a heater is on"
echo "$STATUS" | grep -qE '"save_config_pending": ?false' \
    || fail "there are unsaved config changes that a restart would discard"

[ -f "$CFG/led_idle.cfg" ] && cp "$CFG/led_idle.cfg" "$CFG/led_idle.cfg.bak-$STAMP"
cp "$CFG/printer.cfg" "$CFG/printer.cfg.bak-$STAMP" || fail "backup failed"

restore() {
    cp "$CFG/printer.cfg.bak-$STAMP" "$CFG/printer.cfg"
    if [ -f "$CFG/led_idle.cfg.bak-$STAMP" ]; then
        cp "$CFG/led_idle.cfg.bak-$STAMP" "$CFG/led_idle.cfg"
    else
        rm -f "$CFG/led_idle.cfg"
    fi
}

cp "$SRC/led_idle.cfg" "$CFG/led_idle.cfg" || { restore; fail "copy failed"; }
chmod 644 "$CFG/led_idle.cfg"
if ! grep -qE '^\[include led_idle\.cfg\]' "$CFG/printer.cfg"; then
    awk '/^#\*# <-+ SAVE_CONFIG/ && !done {print "[include led_idle.cfg]\n"; done = 1}
         {print}
         END {if (!done) print "\n[include led_idle.cfg]"}' \
        "$CFG/printer.cfg.bak-$STAMP" > "$CFG/printer.cfg" \
        || { restore; fail "couldn't edit printer.cfg"; }
fi
[ -z "$NO_RESTART" ] || { echo "Files installed, Klipper not restarted"; exit 0; }

restart() {
    "$CURL" -s -X POST "$API/printer/firmware_restart" >/dev/null
    for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do
        sleep 3
        INFO=$("$CURL" -s "$API/printer/info")
        echo "$INFO" | grep -qE '"state": ?"ready"' && return 0
        echo "$INFO" | grep -qE '"state": ?"(error|shutdown)"' && return 1
    done
    return 1
}

if ! restart; then
    restore
    restart
    fail "Klipper did not start with the new config, so the old one was restored"
fi
rm -f "$CFG/printer.cfg.bak-$STAMP"
if [ -f "$CFG/led_idle.cfg.bak-$STAMP" ]; then
    if cmp -s "$CFG/led_idle.cfg.bak-$STAMP" "$CFG/led_idle.cfg"; then
        rm -f "$CFG/led_idle.cfg.bak-$STAMP"
    else
        echo "Your previous led_idle.cfg was different: $CFG/led_idle.cfg.bak-$STAMP"
    fi
fi
echo "Installed. Klipper is ready."
