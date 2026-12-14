#!/bin/sh
# Run this on the printer.
# CFG and NO_RESTART=1 are for testing on a copy of the config.

CFG=${CFG:-/usr/data/printer_data/config}
NO_RESTART=${NO_RESTART:-}
API=${API:-http://127.0.0.1:7125}
SRC=$(cd "$(dirname "$0")" && pwd)
INCLUDE='^\[include led_idle\.cfg\]'

fail() {
    echo "Stopped: $1"
    exit 1
}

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

CURL=$(command -v curl || echo /usr/data/helper-script/files/fixes/curl)
[ -f "$CFG/printer.cfg" ] || fail "no printer.cfg in $CFG"

if grep -qE "$INCLUDE" "$CFG/printer.cfg" || [ -f "$CFG/led_idle.cfg" ]; then
    [ -x "$CURL" ] || fail "curl not found"
    STATUS=$("$CURL" -s "$API/printer/objects/query?print_stats=state&extruder=target&heater_bed=target&configfile=save_config_pending")
    echo "$STATUS" | grep -qE '"state": ?"(standby|complete|cancelled)"' \
        || fail "couldn't confirm that the printer is idle"
    [ "$(echo "$STATUS" | grep -oE '"target": ?0(\.0)?[,}]' | wc -l)" -eq 2 ] \
        || fail "a heater is on"
    echo "$STATUS" | grep -qE '"save_config_pending": ?false' \
        || fail "there are unsaved config changes that a restart would discard"

    # The saved timeout is in the [save_variables] file.
    VARS=$(find "$CFG" -name '*.cfg' -exec grep -l '^led_idle_minutes *=' {} \; | head -n 1)
    TMP=$(mktemp -d) || fail "no temporary folder"
    trap 'rm -rf "$TMP"' EXIT
    # Finish even if the SSH connection drops.
    trap '' HUP INT PIPE TERM
    cp "$CFG/printer.cfg" "$TMP/printer.cfg" || fail "backup failed"
    if [ -n "$VARS" ]; then
        cp "$VARS" "$TMP/variables.cfg" || fail "backup failed"
    fi

    restore() {
        cat "$TMP/printer.cfg" > "$CFG/printer.cfg"
        [ -z "$VARS" ] || cat "$TMP/variables.cfg" > "$VARS"
    }

    # Also removes the empty line that the installer added next to the include.
    awk '
        index($0, "[include led_idle.cfg]") == 1 {gone = 1; next}
        gone && /^$/ {gone = 0; next}
        {gone = 0; if (held) print line; line = $0; held = 1}
        END {if (held && !(gone && line == "")) print line}' \
        "$TMP/printer.cfg" > "$TMP/new.cfg" && [ -s "$TMP/new.cfg" ] \
        || fail "couldn't edit printer.cfg"
    cat "$TMP/new.cfg" > "$CFG/printer.cfg" \
        || { restore; fail "couldn't write printer.cfg"; }
    if [ -n "$VARS" ]; then
        grep -v '^led_idle_minutes *=' "$TMP/variables.cfg" > "$VARS"
    fi

    if [ -z "$NO_RESTART" ] && ! restart; then
        restore
        restart
        fail "Klipper did not start, so the old config was restored"
    fi
    rm -f "$CFG/led_idle.cfg"
    echo "Removed the light timer from the config."
else
    echo "The light timer is not in the config."
fi

rm -f "$CFG"/led_idle.cfg.bak-*
if [ "$SRC" = /usr/data/k1-lights-off ]; then
    rm -f "$SRC/led_idle.cfg" "$SRC/install.sh" "$SRC/uninstall.sh"
    rmdir "$SRC" 2>/dev/null || echo "Kept $SRC: it has other files in it"
fi
echo "Uninstalled."

OLD=$(ls "$CFG" | grep -E '^printer\.cfg\.bak-[0-9]{8}-[0-9]{6}$')
if [ -n "$OLD" ]; then
    echo "These backups in $CFG may come from an earlier version of the"
    echo "installer or from something else. Delete them if you don't need them:"
    echo "$OLD" | sed 's/^/  /'
fi
