#!/bin/sh
#
# Part of mzd-wireless-carplay v1.0.3
#   https://github.com/dangkhoa116/mzd-wireless-carplay
# Copyright (c) 2026 Dang Khoa (dangkhoa116). MIT License - see LICENSE.
# SPDX-License-Identifier: MIT
#
# wcp-enable.sh - one-shot, guarded enable of wireless CarPlay via the marker gate.
#
# Does the whole override in one run, with the safety checks built in so there is
# nothing to mistype in the car:
#   1. reads get_board_type.sh (aborts unless it returns 1 = gated, wired)
#   2. backs up the 3 files it will touch, to the USB and to /data_persist
#   3. disables reset_board on every service in sm_WCP.conf, verifies 0 remain
#   4. installs wcp-gate.sh as get_board_type.sh and arms a self-expiring marker
#   5. verifies the gate now returns 2, remounts read-only
#
# The marker is a COUNT of trial boots, not a flag. Each WCP boot consumes one,
# and when it runs out the gate reverts to stock hardware detection by itself.
# That is the difference between a bad boot costing you a reboot and a bad boot
# costing you the head unit: sm_WCP.conf launches the HMI with the "wcp" arg, so
# if the HMI does not come up, the USB-audio debug terminal is gone and there is
# no shell in which to delete a marker. Default is one trial boot.
#
# Running it again once the gate is installed is safe and is how you re-arm:
# it skips the board-type check (the gate would answer for itself), never
# overwrites the original backups, and just re-installs the gate and resets the
# count. That is how --permanent is applied after a good trial boot.
#
# DRY-RUN BY DEFAULT. It changes nothing until you pass --yes.
#
# Usage:
#   sh wcp-enable.sh [/usb/path]            # dry run: show the plan, touch nothing
#   sh wcp-enable.sh /tmp/mnt/sdb1 --yes    # do it (1 trial boot, no reboot)
#   sh wcp-enable.sh /tmp/mnt/sdb1 --yes --reboot
#   sh wcp-enable.sh /tmp/mnt/sdb1 --yes --trials 3   # three trial boots
#   sh wcp-enable.sh /tmp/mnt/sdb1 --yes --permanent  # no auto-expiry (see below)
#   sh wcp-enable.sh /tmp/mnt/sdb1 --yes --force      # proceed even if gate != 1
#
# --permanent removes the safety net. Only use it after a trial boot has proved
# the HMI comes up in WCP mode.
#
# Undo: tools/wcp-rollback.sh  (or: rm -f /data_persist/wcp-trial ; reboot)
# Written for BusyBox ash. READ IT before running.

GBT=/jci/scripts/get_board_type.sh
SMW=/jci/sm/sm_WCP.conf
SM=/jci/sm/sm.conf
MARKER=/data_persist/wcp-trial
CACHE=/data_persist/wcp-trial.boot
BOOTID=/proc/sys/kernel/random/boot_id
PBACKUP=/data_persist/wcp-mod/backup
SIG="wcp-gate.sh"      # appears in the installed gate, never in the stock script

HERE=`dirname "$0"`
GATE_SRC="$HERE/wcp-gate.sh"

USB=""
GO=0
DO_REBOOT=0
FORCE=0
TRIALS=1
WANT_TRIALS=""
for a in "$@"; do
    if [ -n "$WANT_TRIALS" ]; then
        TRIALS="$a"
        WANT_TRIALS=""
        continue
    fi
    case "$a" in
        --yes)    GO=1 ;;
        --reboot) DO_REBOOT=1 ;;
        --force)  FORCE=1 ;;
        --trials) WANT_TRIALS=1 ;;
        --permanent) TRIALS=999999 ;;
        --help|-h) sed -n '2,41p' "$0" | sed 's/^#//; s/^ //'; exit 0 ;;
        -*) echo "unknown option: $a" >&2; exit 2 ;;
        *)  USB="$a" ;;
    esac
done

case "$TRIALS" in
    ''|*[!0-9]*) echo "!! --trials needs a whole number, got '$TRIALS'" >&2; exit 2 ;;
esac
[ "$TRIALS" -ge 1 ] || { echo "!! --trials must be at least 1" >&2; exit 2; }

echo "=== wcp-enable (dry-run=$([ $GO = 0 ] && echo yes || echo no)) ==="
echo "mzd-wireless-carplay v1.0.3 - Dang Khoa (dangkhoa116) - github.com/dangkhoa116/mzd-wireless-carplay"

# --- preflight: read-only checks -------------------------------------------
[ -f "$GBT" ] || { echo "!! $GBT missing - wrong unit or bad root" >&2; exit 1; }
[ -f "$SMW" ] || { echo "!! $SMW missing - this build has no WCP config" >&2; exit 1; }
# The gate must come from the reviewed file next to this script. There is no
# inline fallback on purpose: a gate that prints to stdout, or that hardcodes a
# result instead of falling through to the GPIO check, is worse than no gate.
[ -f "$GATE_SRC" ] || {
    echo "!! $GATE_SRC not found - copy the whole kit to the USB root" >&2
    exit 1
}
# A file saved by a Windows editor gets CRLF line endings, which BusyBox sh
# reads as part of each command. Refuse rather than install a broken gate.
CR=`printf '\r'`
if grep -q "$CR" "$GATE_SRC" 2>/dev/null; then
    echo "!! $GATE_SRC has Windows line endings (was it saved in Notepad?)." >&2
    echo "   Re-copy it from the kit zip without opening it." >&2
    exit 1
fi
grep -q "$SIG" "$GATE_SRC" || { echo "!! $GATE_SRC is not the kit's gate" >&2; exit 1; }

BID=""
[ -r "$BOOTID" ] && BID=`cat "$BOOTID" 2>/dev/null`
[ -n "$BID" ] || {
    echo "!! cannot read $BOOTID - the gate needs it to expire safely. STOP." >&2
    exit 1
}

if grep -q "$SIG" "$GBT" 2>/dev/null; then
    MODE=rearm
    # Do not run the installed gate to "check" it: it would answer from its own
    # marker, not from the hardware, and could spend a trial boot doing so.
    echo "gate already installed -> RE-ARM mode"
    echo "   marker now : `cat "$MARKER" 2>/dev/null || echo none`"
    THIS=unknown
    [ "`sed -n 1p "$CACHE" 2>/dev/null`" = "$BID" ] && THIS=`sed -n 2p "$CACHE" 2>/dev/null`
    echo "   this boot  : $THIS  (2 = booted wireless)"
    if [ ! -f "$PBACKUP/get_board_type.sh" ] || grep -q "$SIG" "$PBACKUP/get_board_type.sh"; then
        echo "   !! no original get_board_type.sh in $PBACKUP - rollback can only"
        echo "   !! remove the marker, not restore files. Marker removal is enough."
    fi
else
    MODE=fresh
    # The stock script keeps no state, so running it is harmless.
    "$GBT" >/dev/null 2>&1; CODE=$?
    echo "get_board_type.sh currently returns: $CODE"
    if [ "$CODE" = 2 ]; then
        echo "   -> already WCP hardware. Wireless should already work; override not needed."
        echo "   -> stopping. (Nothing changed.)"
        exit 0
    fi
    if [ "$CODE" != 1 ] && [ "$FORCE" != 1 ]; then
        echo "!! expected 1 (gated/wired); got $CODE. Use --force only if you know why." >&2
        exit 1
    fi
fi

# --- USB (for backup) ------------------------------------------------------
# The CMU mounts sticks read-only; one remount,rw (of the stick only) first.
usb_writable() {
    touch "$1/.w" 2>/dev/null && { rm -f "$1/.w"; return 0; }
    [ "$GO" = 1 ] || return 1
    mount -o remount,rw "$1" 2>/dev/null && touch "$1/.w" 2>/dev/null && { rm -f "$1/.w"; return 0; }
    return 1
}
if [ -n "$USB" ]; then
    usb_writable "$USB" || { echo "   (USB $USB is read-only - backup goes to /data_persist only)"; USB=""; }
else
    # Only real USB sticks (sda1, sdb1, ...), never the navigation SD card
    # (/tmp/mnt/sd_nav), which a plain sd* pattern would try first.
    for c in /tmp/mnt/sd[a-z][0-9]* /mnt/sd[a-z][0-9]* /media/sd[a-z][0-9]*; do
        [ -d "$c" ] && usb_writable "$c" && { USB="$c"; break; }
    done
fi
echo "USB backup target: ${USB:-<none - will back up to /data_persist only>}"

echo ""
echo "PLAN ($MODE):"
if [ "$MODE" = fresh ]; then
    echo "  1. back up $GBT, $SM, $SMW  ->  $PBACKUP ${USB:+and $USB/wcp-backup}"
    echo "     (only files not already backed up - an existing backup is never overwritten)"
else
    echo "  1. backups: left as they are (they hold the originals)"
fi
echo "  2. sed reset_board yes->no in $SMW, verify 0 remain"
echo "  3. install $GATE_SRC as $GBT"
echo "  4. verify gate returns 2 with empty stdout ; arm $MARKER with $TRIALS trial boot(s) ; remount ro"
if [ "$TRIALS" -ge 999999 ]; then
    echo ""
    echo "  !! --permanent: the gate will NOT expire on its own. If the HMI does"
    echo "  !! not come up in WCP mode you will need a shell to recover, and the"
    echo "  !! debug terminal needs the HMI. Prove it boots with a trial first."
fi
echo ""

if [ "$GO" != 1 ]; then
    echo "DRY RUN - nothing changed. Re-run with --yes to apply."
    exit 0
fi

# --- 1. backup (never overwrite: the first copy is the original) -----------
if [ "$MODE" = fresh ]; then
    mkdir -p "$PBACKUP" || { echo "!! cannot create $PBACKUP" >&2; exit 1; }
    for f in "$GBT" "$SM" "$SMW"; do
        b="$PBACKUP/`basename "$f"`"
        if [ -f "$b" ]; then
            echo "  kept existing backup $b"
        else
            cp "$f" "$b" || { echo "!! backup of $f failed - STOP" >&2; exit 1; }
        fi
    done
    if [ -n "$USB" ]; then
        mkdir -p "$USB/wcp-backup"
        for f in "$GBT" "$SM" "$SMW"; do
            b="$USB/wcp-backup/`basename "$f"`"
            [ -f "$b" ] || cp "$PBACKUP/`basename "$f"`" "$b" 2>/dev/null
        done
        echo "backed up to $USB/wcp-backup/ (keep this)"
    fi
    echo "backup done. (For belt-and-suspenders also run: cmu-collect.sh --full-backup)"
fi

# --- 2. make rootfs writable + disable reset_board -------------------------
mount -o remount,rw / || { echo "!! remount,rw failed - STOP" >&2; exit 1; }

sed -i -e 's/reset_board[ ]*=[ ]*"yes"/reset_board="no"/g' \
       -e "s/reset_board[ ]*=[ ]*'yes'/reset_board='no'/g" "$SMW"
LEFT=`grep -ci "reset_board[ ]*=[ ]*[\"']*yes" "$SMW" 2>/dev/null`
if [ "$LEFT" != 0 ]; then
    echo "!! ${LEFT:-?} reset_board=yes still in $SMW - reverting, STOP" >&2
    [ -f "$PBACKUP/sm_WCP.conf" ] && cp "$PBACKUP/sm_WCP.conf" "$SMW"
    sync; mount -o remount,ro /
    exit 1
fi
echo "reset_board disabled on all services (boot-loop trigger removed)"

# --- 3. install the reviewed, self-expiring gate ----------------------------
restore_gate() {
    if [ -f "$PBACKUP/get_board_type.sh" ] && ! grep -q "$SIG" "$PBACKUP/get_board_type.sh"; then
        cp "$PBACKUP/get_board_type.sh" "$GBT" && chmod 755 "$GBT"
    fi
}
cp "$GATE_SRC" "$GBT" || {
    echo "!! could not install gate - reverting" >&2
    restore_gate
    sync; mount -o remount,ro /
    exit 1
}
chmod 755 "$GBT"

# --- 4. verify: one invocation, checked two ways ---------------------------
# Property A: exit code 2, so autostart picks sm_WCP.conf.
# Property B: nothing on stdout. autostart calls the gate inside $( ), so any
# output would be executed as a command at boot and $? would belong to that
# command instead of to the gate.
#
# The gate caches one answer per boot. Set that cache aside so the check makes
# a real decision, then put back the answer for THIS boot - otherwise anything
# that asks the board type before you reboot would get "2" and spend the trial.
SAVED=""
[ "`sed -n 1p "$CACHE" 2>/dev/null`" = "$BID" ] && SAVED=`sed -n 2p "$CACHE" 2>/dev/null`
case "$SAVED" in 1|2) ;; *) SAVED=1 ;; esac
rm -f "$CACHE"
echo 1 > "$MARKER"
VOUT=/tmp/.wcp-verify.out
"$GBT" > "$VOUT" 2>/dev/null
NOW=$?
NOISE=`wc -c < "$VOUT" 2>/dev/null`
rm -f "$VOUT"
[ -n "$NOISE" ] || NOISE=0

revert_and_stop() {
    echo "!! $1 - reverting" >&2
    restore_gate
    rm -f "$MARKER" "$CACHE"
    sync
    mount -o remount,ro /
    echo "   gate and marker reverted; the unit boots wired as before." >&2
    echo "   reset_board is left disabled in sm_WCP.conf on purpose - it has no" >&2
    echo "   effect in wired mode and re-enabling it would re-arm the boot loop." >&2
    echo "   To restore it byte-for-byte: $PBACKUP/sm_WCP.conf" >&2
    exit 1
}

[ "$NOISE" = 0 ] || revert_and_stop "gate wrote $NOISE bytes to stdout; autostart would execute that"
[ "$NOW" = 2 ]   || revert_and_stop "gate returned $NOW, expected 2"

# The check spent a trial and recorded "2" for this boot. Write the intended
# count, and put back what this boot really is, so the next REAL boot decides.
echo "$TRIALS" > "$MARKER"
{ echo "$BID"; echo "$SAVED"; } > "$CACHE"
if [ "`cat "$MARKER" 2>/dev/null`" != "$TRIALS" ] || \
   [ "`sed -n 2p "$CACHE" 2>/dev/null`" != "$SAVED" ]; then
    revert_and_stop "could not write $MARKER / $CACHE"
fi
sync
mount -o remount,ro /

echo ""
echo "DONE. Gate returns 2 -> next boot launches sm_WCP.conf (wireless)."
echo "Trial boots armed: $TRIALS  (marker: $MARKER)"
if [ "$TRIALS" -ge 999999 ]; then
    echo "NO AUTO-EXPIRY - you asked for --permanent. Recovery needs a shell."
else
    echo "If the unit does NOT come up in WCP mode, just reboot it again:"
    echo "the trial expires by itself and the following boot is wired again."
fi
echo "After reboot, on the iPhone: forget the car + forget Bluetooth, then re-pair,"
echo "and accept the 'Use Wireless CarPlay?' prompt."
echo "To stop early: run wcp-rollback.sh, or rm -f $MARKER and reboot."

if [ "$DO_REBOOT" = 1 ]; then
    echo "rebooting..."; sync; reboot
else
    echo "reboot when ready:  reboot"
fi
