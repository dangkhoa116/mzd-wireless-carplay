#!/bin/sh
#
# Part of mzd-wireless-carplay v1.0.3
#   https://github.com/dangkhoa116/mzd-wireless-carplay
# Copyright (c) 2026 Dang Khoa (dangkhoa116). MIT License - see LICENSE.
# SPDX-License-Identifier: MIT
#
# wcp-rollback.sh - the emergency "undo" for the wireless-CarPlay override.
#
# Run this at the debug terminal (or have the debug-terminal entry run it) from
# a USB stick if a WCP-mode boot goes wrong. Its primary job is a single,
# rootfs-free action: delete the trial marker so the next boot returns to wired
# mode. It then optionally restores the original files if backups are present.
#
# Because the override is marker-gated, removing /data_persist/wcp-trial is
# enough to disable WCP without touching the read-only rootfs.
#
# But be clear about what this script CANNOT do: it needs a shell, and the
# debug terminal is reached through the HMI's USB-audio player. sm_WCP.conf
# launches the HMI (jciMMUI) with the "wcp" argument, so the very failure you
# would most want to recover from - the HMI not coming up - is the one where
# you cannot run this at all.
#
# That case is covered by the gate itself, not by this script: the marker holds
# a COUNT of trial boots (see wcp-gate.sh), each WCP boot spends one, and when
# it runs out the gate reverts to stock hardware detection. If the screen stays
# dead, power-cycle the car and the following boot is wired again.
#
# So: this script is the tidy, deliberate undo while you still have a terminal.
# The self-expiring marker is the actual safety net.
#
# Usage:
#   sh wcp-rollback.sh              # remove marker, restore if backups found, reboot
#   sh wcp-rollback.sh --no-reboot  # do the work but don't reboot (inspect first)
#   sh wcp-rollback.sh --marker-only# only remove the marker, nothing else
#
# Written for BusyBox ash. Read it before you need it.

MARKER=/data_persist/wcp-trial
CACHE=/data_persist/wcp-trial.boot
BACKUP=/data_persist/wcp-mod/backup

REBOOT=1
MARKER_ONLY=0
for a in "$@"; do
    case "$a" in
        --no-reboot)   REBOOT=0 ;;
        --marker-only) MARKER_ONLY=1 ;;
        --help|-h)     sed -n '2,20p' "$0" | sed 's/^#//; s/^ //'; exit 0 ;;
        *) echo "unknown option: $a" >&2; exit 2 ;;
    esac
done

echo "=== wcp-rollback ==="
echo "mzd-wireless-carplay v1.0.3 - Dang Khoa (dangkhoa116) - github.com/dangkhoa116/mzd-wireless-carplay"

# --- 1. The primary cure: remove the trial marker (no rootfs write needed) ---
if [ -f "$MARKER" ]; then
    if rm -f "$MARKER"; then
        echo "removed marker $MARKER -> next boot is WIRED"
    else
        echo "!! could not remove $MARKER - try: rm -f $MARKER" >&2
    fi
else
    echo "marker $MARKER not present (already disabled, or never set)"
fi
rm -f "$CACHE" 2>/dev/null

if [ "$MARKER_ONLY" = 1 ]; then
    [ "$REBOOT" = 1 ] && { echo "rebooting..."; sync; reboot; }
    exit 0
fi

# --- 2. Optional: restore the original files byte-for-byte -------------------
# Look for backups on /data_persist first, then next to this script on the USB.
SRC=""
# A backup that contains the kit's own gate is not an original - skip it.
is_orig() { [ -f "$1/get_board_type.sh" ] && ! grep -q "wcp-gate.sh" "$1/get_board_type.sh"; }
HERE=`dirname "$0"`
for d in "$BACKUP" "$HERE/wcp-backup" "$HERE/backup"; do
    if is_orig "$d"; then SRC="$d"; break; fi
done

if [ -n "$SRC" ]; then
    echo "restoring original files from $SRC"
    if mount -o remount,rw / 2>/dev/null; then
        for f in get_board_type.sh; do
            [ -f "$SRC/$f" ] && cp "$SRC/$f" "/jci/scripts/$f" && \
                chmod 755 "/jci/scripts/$f" && echo "  restored /jci/scripts/$f"
        done
        for f in sm.conf sm_WCP.conf; do
            [ -f "$SRC/$f" ] && cp "$SRC/$f" "/jci/sm/$f" && \
                echo "  restored /jci/sm/$f"
        done
        sync
        mount -o remount,ro / 2>/dev/null
        echo "files restored, rootfs back to read-only"
    else
        echo "!! remount,rw failed - marker removal above is still in effect" >&2
        echo "   (that alone returns the unit to wired mode on reboot)"
    fi
else
    echo "no backup files found - marker removal is the rollback (sufficient)"
fi

# --- 3. Undo wcp-enable.sh's WCP-chain repair, if it made one ----------------
# Puts back exactly what was there before (even if that was broken), so the
# unit is as it was before the kit. None of it matters for a wired boot.
REPAIR=/data_persist/wcp-mod/repair
if [ -d "$REPAIR" ] && [ -n "`ls "$REPAIR" 2>/dev/null`" ]; then
    echo "undoing WCP-chain repair from $REPAIR"
    if mount -o remount,rw / 2>/dev/null; then
        # /data may sit on the root filesystem, so the flags go back while rw.
        for f in developer_mode_on_flag testmode.conf; do
            case "$f" in
                developer_mode_on_flag) dst=/data/integration/$f ;;
                *)                      dst=/data_persist/$f ;;
            esac
            [ -f "$REPAIR/$f" ] && cp -p "$REPAIR/$f" "$dst" && rm -f "$REPAIR/$f" && \
                echo "  put back $dst"
        done
        for f in start_network.sh jci-fw.sh autostart; do
            case "$f" in
                autostart) dst=/usr/bin/$f ;;
                *)         dst=/jci/scripts/$f ;;
            esac
            if [ -f "$REPAIR/$f" ]; then
                cp -p "$REPAIR/$f" "$dst" && rm -f "$REPAIR/$f" && echo "  put back $dst"
            elif [ -f "$REPAIR/$f.absent" ]; then
                rm -f "$dst" "$REPAIR/$f.absent" && echo "  removed $dst (was absent)"
            fi
        done
        sync
        mount -o remount,ro / 2>/dev/null
    else
        echo "!! remount,rw failed - repaired files left in place" >&2
    fi
fi

if [ "$REBOOT" = 1 ]; then
    echo "rebooting..."
    sync
    reboot
else
    echo "done (not rebooting; reboot yourself to apply)"
fi
