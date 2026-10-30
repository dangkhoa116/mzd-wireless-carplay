#!/bin/sh
#
# go.sh - one short command for the whole wireless-CarPlay flow.
#
# Part of mzd-wireless-carplay v1.0.3
#   https://github.com/dangkhoa116/mzd-wireless-carplay
# Copyright (c) 2026 Dang Khoa (dangkhoa116). MIT License - see LICENSE.
# SPDX-License-Identifier: MIT
#
# Type this once the terminal is open:
#
#     sh /mnt/sda1/go.sh
#
# Then press a single number. It wraps the tested scripts (wcp-enable.sh,
# wcp-rollback.sh) so there is nothing long to type in the car. It takes no
# character the diag keyboard cannot produce (no "_", no "|").
#
# Everything an action prints is also saved to wcp-go.log on the USB, so a
# failed install on a customer car can be read back later (pull the USB, open
# wcp-go.log) instead of photographing the screen.
#
# Non-interactive shortcuts (optional):
#     sh /mnt/sda1/go.sh on     trial install (1 boot) + reboot
#     sh /mnt/sda1/go.sh perm   make permanent + reboot
#     sh /mnt/sda1/go.sh off    undo (rollback) + reboot
#     sh /mnt/sda1/go.sh ?      status, change nothing
#     sh /mnt/sda1/go.sh try    dry-run, change nothing
#
# Written for BusyBox ash. Read it before running.

HERE=`dirname "$0"`
case "$HERE" in
    .|"") HERE=`pwd` ;;
esac
# If launched by a bare name, fall back to the usual mount points.
if [ ! -f "$HERE/wcp-enable.sh" ]; then
    for d in /mnt/sda1 /mnt/sdb1 /tmp/mnt/sda1 /tmp/mnt/sdb1; do
        [ -f "$d/wcp-enable.sh" ] && { HERE="$d"; break; }
    done
fi

ENABLE="$HERE/wcp-enable.sh"
ROLLBACK="$HERE/wcp-rollback.sh"

GBT=/jci/scripts/get_board_type.sh
MARKER=/data_persist/wcp-trial
SIG="wcp-gate.sh"

say() { echo "$@"; }
line() { echo "------------------------------------------"; }

# --- logging ---------------------------------------------------------------
# Keep a transcript on the USB so a failed install can be read back later.
LOG="$HERE/wcp-go.log"
mount -o remount,rw "$HERE" 2>/dev/null || true
if : >> "$LOG" 2>/dev/null; then
    { echo ""; echo "===== go.sh run: `date 2>/dev/null` ====="; } >> "$LOG" 2>/dev/null
    say "Log: $LOG"
else
    LOG=""        # USB not writable - fall back to screen only
fi

# Run a command, show it on screen AND append it to the log, and still return
# the command's own exit code (not tee's). POSIX fd trick; works on BusyBox.
runlog() {
    if [ -n "$LOG" ]; then
        exec 3>&1
        __rc=`{ { "$@" 2>&1; echo $? >&4; } | tee -a "$LOG" >&3; } 4>&1`
        exec 3>&-
        sync 2>/dev/null
        return ${__rc:-1}
    fi
    "$@"
}

need() {
    if [ ! -f "$ENABLE" ] || [ ! -f "$ROLLBACK" ]; then
        say "!! Cannot find the kit scripts next to go.sh."
        say "   Expected wcp-enable.sh and wcp-rollback.sh in: $HERE"
        say "   Copy the WHOLE kit to the USB root and try again."
        exit 1
    fi
}

status() {
    line
    say "STATUS / TINH TRANG"
    line
    if grep -q "$SIG" "$GBT" 2>/dev/null; then
        say "Gate / Cong:     INSTALLED (wireless gate is in place)"
    else
        say "Gate / Cong:     stock (wired only - not installed yet)"
    fi
    if [ -f "$MARKER" ]; then
        n=`cat "$MARKER" 2>/dev/null`
        # The gate spends one per boot even when permanent (999999 counts
        # down), so anything this large is the permanent setting.
        case "$n" in
            ''|*[!0-9]*) say "Marker / The:    TRIAL, 1 boot left" ;;
            *) if [ "$n" -ge 900000 ]; then
                   say "Marker / The:    PERMANENT (no auto-expiry)"
               elif [ "$n" -eq 0 ]; then
                   say "Marker / The:    trial used up -> next boot is WIRED"
               else
                   say "Marker / The:    TRIAL, $n boot(s) left"
               fi ;;
        esac
    else
        say "Marker / The:    none -> next boot is WIRED"
    fi
    line
}

do_trial() { need; say ">> Trial install (1 boot) + reboot"; runlog sh "$ENABLE" "$HERE" --yes --reboot; }
do_perm()  { need; say ">> Make permanent + reboot";        runlog sh "$ENABLE" "$HERE" --yes --permanent --reboot; }
do_off()   { need; say ">> Undo / rollback + reboot";        runlog sh "$ROLLBACK"; }
do_try()   { need; say ">> Dry-run (shows the plan, changes nothing)"; runlog sh "$ENABLE" "$HERE"; }

# --- non-interactive shortcuts ---------------------------------------------
case "$1" in
    on|trial)   do_trial; exit $? ;;
    perm|yes)   do_perm;  exit $? ;;
    off|undo)   do_off;   exit $? ;;
    "?"|status) status;   exit 0  ;;
    try|dry)    do_try;   exit $? ;;
    "" ) : ;;                       # no arg -> menu below
    *)  say "unknown: $1 (use: on | perm | off | ? | try)"; exit 2 ;;
esac

# --- menu ------------------------------------------------------------------
while :; do
    echo ""
    line
    say "  WIRELESS CARPLAY  -  github.com/dangkhoa116/mzd-wireless-carplay"
    line
    say "  1   Install trial (1 boot) + reboot     <- do this first"
    say "  2   Make permanent + reboot             <- after trial is OK"
    say "  3   Status / tinh trang"
    say "  4   Undo / rollback + reboot"
    say "  5   Dry-run (show plan, change nothing)"
    say "  0   Quit"
    line
    printf "  Choose / Chon [0-5]: "
    read ans
    case "$ans" in
        1) do_trial ;;
        2) do_perm ;;
        3) status ;;
        4) do_off ;;
        5) do_try ;;
        0|q|Q) say "bye"; exit 0 ;;
        *) say "  -> press 0,1,2,3,4 or 5" ;;
    esac
done
