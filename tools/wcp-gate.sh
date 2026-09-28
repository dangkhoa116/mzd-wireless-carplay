#!/bin/sh
#
# Part of mzd-wireless-carplay v1.0.1
#   https://github.com/dangkhoa116/mzd-wireless-carplay
# Copyright (c) 2026 Dang Khoa (dangkhoa116). MIT License - see LICENSE.
# SPDX-License-Identifier: MIT
#
# wcp-gate.sh - the replacement /jci/scripts/get_board_type.sh for a WCP trial.
#
# Installed by wcp-enable.sh. Four jobs, in order of how much they matter:
#
#   1. NEVER WRITE TO STDOUT.  /usr/bin/autostart calls this script as
#        $(/jci/scripts/get_board_type.sh)
#        if [ $? = '2' ] ; then ...
#      That is a command substitution, so anything this script prints on stdout
#      is EXECUTED AS A COMMAND, AS ROOT, AT BOOT - and $? then belongs to that
#      command, not to this script, so the WCP decision silently breaks. The
#      stock script works only because it prints nothing. Every write here is
#      redirected to a file or to stderr. Do not add an echo for debugging.
#
#   2. Self-expire.  The marker file holds a count of remaining trial boots. A
#      trial boot consumes one. When the count reaches zero the gate returns to
#      stock behaviour on its own. This matters because sm_WCP.conf launches the
#      HMI (jciMMUI) with the "wcp" argument: if the HMI does not come up, the
#      USB-audio debug-terminal route is gone, and with it the ability to delete
#      the marker by hand. A self-expiring marker means the NEXT reboot recovers
#      the unit with no shell and no USB.
#
#   3. Fail closed.  A trial boot is only granted once the spent count has been
#      written AND read back. If /data_persist is not writable at this point in
#      boot, the count could never go down, and a trial that cannot expire is
#      exactly the unrecoverable case above - so in that case the answer is the
#      stock one. Likewise with no boot id there is no way to give every caller
#      in a boot the same answer, so no trial is granted.
#
#   4. Fall through to the real hardware detection, not a hardcoded exit 1, so
#      removing the marker restores true stock behaviour and a factory wireless
#      unit is never mislabelled as wired.
#
# The decision is made once per boot and cached next to the marker, keyed on the
# kernel's boot id, so every caller within a boot gets the same answer and a
# later boot can never inherit a stale one. The cache lives in /data_persist
# rather than /tmp so it is there even if this runs before /tmp is mounted.

MARKER=/data_persist/wcp-trial
CACHE=/data_persist/wcp-trial.boot
BOOTID=/proc/sys/kernel/random/boot_id

ret=1

bid=""
[ -r "$BOOTID" ] && bid=`cat "$BOOTID" 2>/dev/null`

# --- same answer for every caller within one boot --------------------------
if [ -n "$bid" ] && [ -r "$CACHE" ]; then
    cached_bid=`sed -n 1p "$CACHE" 2>/dev/null`
    cached_ret=`sed -n 2p "$CACHE" 2>/dev/null`
    if [ "$cached_bid" = "$bid" ]; then
        case "$cached_ret" in
            1|2) exit "$cached_ret" ;;
        esac
    fi
fi

# --- trial marker: spend one boot, only if the spend sticks ----------------
if [ -n "$bid" ] && [ -f "$MARKER" ]; then
    n=`cat "$MARKER" 2>/dev/null`
    # An empty or non-numeric marker means "one trial boot", so a plain
    # touch'ed marker from the earlier procedure still behaves sensibly.
    case "$n" in
        ''|*[!0-9]*) n=1 ;;
    esac
    if [ "$n" -gt 0 ]; then
        left=`expr "$n" - 1 2>/dev/null`
        [ -n "$left" ] || left=0
        # Record the decision first, then spend the boot. Either write failing
        # leaves ret=1, which is the stock answer and always safe.
        { echo "$bid"; echo 2; } 2>/dev/null > "$CACHE"
        if [ "`sed -n 1p "$CACHE" 2>/dev/null`" = "$bid" ] && \
           [ "`sed -n 2p "$CACHE" 2>/dev/null`" = 2 ]; then
            echo "$left" 2>/dev/null > "$MARKER"
            if [ "`cat "$MARKER" 2>/dev/null`" = "$left" ]; then
                ret=2
            fi
        fi
        if [ "$ret" != 2 ]; then
            rm -f "$CACHE" 2>/dev/null
        fi
    fi
fi

# --- no trial: the stock GPIO detection, unchanged -------------------------
if [ "$ret" != 2 ]; then
    DI_TP1056=/sys/class/gpio/DI_TP1056/value
    DI_TP1029=/sys/class/gpio/DI_TP1029/value
    if [ -e "$DI_TP1056" ] && [ -e "$DI_TP1029" ]; then
        for cnt in 0 1 2; do
            value1=$(cat $DI_TP1056 2>/dev/null)
            if [ $? = '0' ] && [ -n "$value1" ]; then
                if [ "$value1" = '0' ] || [ "$value1" = '1' ]; then
                    value2=$(cat $DI_TP1029 2>/dev/null)
                    if [ $? = '0' ] && [ -n "$value2" ]; then
                        if [ "$value2" = '0' ] || [ "$value2" = '1' ]; then
                            if [ "$value1" = '1' ] || [ "$value2" = '1' ]; then
                                ret=2
                            fi
                            break
                        fi
                    fi
                fi
            fi
            sleep 1
        done
    fi
fi

# --- cache the decision for the rest of this boot -------------------------
# Only while a trial marker exists: without one the answer comes from the GPIO
# pins alone and is the same every time, so there is nothing to keep consistent
# and no reason to write to flash on every boot.
if [ -n "$bid" ] && [ -f "$MARKER" ]; then
    { echo "$bid"; echo "$ret"; } 2>/dev/null > "$CACHE"
fi

exit "$ret"
