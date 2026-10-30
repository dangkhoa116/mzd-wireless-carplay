#!/bin/sh
# wcp-menu.sh - Wireless CarPlay touch menu (USB autorun method).
#
#   https://github.com/dangkhoa116/mzd-wireless-carplay
#   Copyright (c) 2026 Dang Khoa (dangkhoa116). MIT License.
#
# Started by tweaks.sh when the head unit's USB autorun runs it, or by hand from
# a root terminal (sh /tmp/mnt/sda1/run.sh). Shows the status, then:
#   Screen 1: CAI DAT (install) / GO BO (rollback) / HUY (cancel)
#   Screen 2: CHAY THU (trial) / VINH VIEN (permanent) / HUY
# and runs the tested wcp-enable.sh / wcp-rollback.sh. Log: wcp-touch.log on USB.
#
# BusyBox ash. Read it before you run it.

set -u

HERE=$(cd "$(dirname "$0")" 2>/dev/null && pwd) || HERE=$(dirname "$0")

DIALOG=/jci/tools/jci-dialog
WDOG="/sys/class/gpio/Watchdog Disable/value"
VERINI=/jci/version.ini
GBT=/jci/scripts/get_board_type.sh
SIG="wcp-gate.sh"

ENABLE="$HERE/wcp-enable.sh"
ROLLBACK="$HERE/wcp-rollback.sh"
GATE="$HERE/wcp-gate.sh"

# Log to the USB when it will take a write; otherwise the console.
mount -o rw,remount "$HERE" 2>/dev/null || true
if : >> "$HERE/wcp-touch.log" 2>/dev/null; then
    exec >> "$HERE/wcp-touch.log" 2>&1
fi
log() { printf '%s\n' "[wcp-touch] $1"; }

popup() {            # info box, no cancel button
    [ -x "$DIALOG" ] || return 0
    killall -q jci-dialog 2>/dev/null || true
    "$DIALOG" --info --title="Wireless CarPlay" --text="$1" --no-cancel >/dev/null 2>&1 &
}

log "=== wireless carplay touch installer ==="

[ -d /jci ] || { log "no /jci - not a Mazda CMU"; exit 1; }

FW=$(grep '^JCI_SW_VER=' "$VERINI" 2>/dev/null | cut -d'"' -f2 | tr -d '\r')
log "firmware: ${FW:-unknown}"

# The kit files this payload drives must be present next to it.
if [ ! -f "$ENABLE" ] || [ ! -f "$GATE" ] || [ ! -f "$ROLLBACK" ]; then
    log "missing kit scripts in $HERE (need wcp-enable.sh, wcp-gate.sh, wcp-rollback.sh)"
    popup "USB thieu tep CarPlay.\nChep ca bo kit vao USB roi thu lai.\n\nUSB is missing the CarPlay files.\nCopy the whole kit to the USB root."
    exit 1
fi

# Decide the action by touch - two steps:
#   Screen 1: CAI DAT (install) / GO BO (rollback) / HUY (cancel)
#   Screen 2 (only after CAI DAT): CHAY THU (trial) / VINH VIEN (permanent) / HUY (back)
installed=0
grep -q "$SIG" "$GBT" 2>/dev/null && installed=1
log "installed=$installed"

# Read the live gate status so it shows on screen 1 (same info as go.sh status).
# A tech can just insert the USB, read the status, and tap HUY to check only.
MARKER=/data_persist/wcp-trial
if [ "$installed" = 1 ]; then
    if [ -f "$MARKER" ]; then
        m=`cat "$MARKER" 2>/dev/null`
        # The gate spends one per boot even when permanent (999999 counts
        # down), so anything this large is the permanent setting.
        case "$m" in
            ''|*[!0-9]*) m=1 ;;
        esac
        if [ "$m" -ge 900000 ]; then
            ST="DA CAI - VINH VIEN / ON (permanent)"
        elif [ "$m" -eq 0 ]; then
            ST="DA CAI - het chay thu, lan sau CO DAY / ON, trial used: next boot wired"
        else
            ST="DA CAI - CHAY THU, con $m lan / ON (trial, $m left)"
        fi
    else
        ST="DA CAI - lan sau ve CO DAY / ON but next boot = wired"
    fi
else
    ST="CHUA CAI - dang zin, co day / OFF (stock, wired)"
fi
log "status: $ST"

action=""
if [ -x "$DIALOG" ]; then
    killall -q jci-dialog 2>/dev/null || true
    # --- Screen 1: status + Install or Rollback ---
    "$DIALOG" --3-button-dialog --title="Wireless CarPlay" \
        --text="Trang thai / Status:\n$ST\n\nCAI DAT = Install.  GO BO = Rollback.  HUY = Cancel.\n\n- by dangkhoa116 -" \
        --ok-label="CAI DAT" --cancel-label="GO BO" --button3-label="HUY" \
        >/dev/null 2>&1
    case "$?" in
        0) choice=install ;;
        1) action=remove ;;
        *) log "cancelled at screen 1"; exit 0 ;;
    esac
    # --- Screen 2: Trial or Permanent (only when installing) ---
    if [ "${choice:-}" = install ]; then
        killall -q jci-dialog 2>/dev/null || true
        "$DIALOG" --3-button-dialog --title="Wireless CarPlay" \
            --text="Chon kieu cai dat:\nCHAY THU = thu 1 lan (nen chon truoc). VINH VIEN = giu luon.\n\nTrial or Permanent.\n\n- by dangkhoa116 -" \
            --ok-label="CHAY THU" --cancel-label="VINH VIEN" --button3-label="HUY" \
            >/dev/null 2>&1
        case "$?" in
            0) action=install ;;
            1) action=perm ;;
            *) log "cancelled at screen 2"; exit 0 ;;
        esac
    fi
else
    log "jci-dialog not found; defaulting to trial install"
    action=install
fi
log "action=$action"

# Disable the watchdog so a long write cannot trigger a reset mid-way.
wd=0
if [ -e "$WDOG" ]; then
    echo 1 > "$WDOG" 2>/dev/null && wd=1
    log "watchdog disabled=$wd"
fi

rc=0
case "$action" in
    install) popup "Dang cai dat (chay thu)... Dung rut USB.\nInstalling (trial)... do not remove the USB."; sh "$ENABLE" "$HERE" --yes --trials 1; rc=$? ;;
    perm)    popup "Dang dat vinh vien... Dung rut USB.\nMaking permanent... do not remove the USB.";        sh "$ENABLE" "$HERE" --yes --permanent;  rc=$? ;;
    remove)  popup "Dang go... Dung rut USB.\nRemoving... do not remove the USB.";                           sh "$ROLLBACK" --no-reboot;              rc=$? ;;
    *)       log "invalid action"; rc=1 ;;
esac
log "exit code from action: $rc"

# Restore watchdog and the read-only root.
[ "$wd" = 1 ] && { echo 0 > "$WDOG" 2>/dev/null; log "watchdog re-enabled"; }
mount -o ro,remount / 2>/dev/null || true
sync

if [ "$rc" != 0 ]; then
    popup "Chua hoan tat (ma $rc). Chua khoi dong lai.\nDid not complete (code $rc). Nothing was rebooted.\nGiu USB va xem wcp-touch.log."
    exit "$rc"
fi

case "$action" in
    install) popup "Da cai dat (chay thu). Rut USB. Dang khoi dong lai...\nInstalled (trial). Remove the USB. Restarting...\n\n- by dangkhoa116 -" ;;
    perm)    popup "Da dat vinh vien. Rut USB. Dang khoi dong lai...\nNow permanent. Remove the USB. Restarting...\n\n- by dangkhoa116 -" ;;
    remove)  popup "Da go. Rut USB. Dang khoi dong lai...\nRemoved. Remove the USB. Restarting..." ;;
esac

# Mazda managed reboot; fall back to plain reboot only if it is unavailable.
if [ -x /usr/bin/dbus-send ]; then
    dbus-send --address=unix:path=/tmp/dbus_service_socket --print-reply --reply-timeout=5000 \
        --type=method_call --dest=com.jci.blm.system /com/jci/blm/system \
        com.jci.blmsystem.Interface.SafeReboot >/dev/null 2>&1 || { log "SafeReboot failed; plain reboot"; sync; reboot; }
else
    sync; reboot
fi
exit 0
