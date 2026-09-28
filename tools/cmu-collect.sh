#!/bin/sh
#
# Part of mzd-wireless-carplay v1.0.1
#   https://github.com/dangkhoa116/mzd-wireless-carplay
# Copyright (c) 2026 Dang Khoa (dangkhoa116). MIT License - see LICENSE.
# SPDX-License-Identifier: MIT
#
# cmu-collect.sh - back up and diagnose a rooted Mazda Connect CMU (v74) for
# the wireless CarPlay mod, redact what it collects, and write it to a USB stick.
#
# Run this at the v74 debug terminal after rooting. It is READ-ONLY against the
# head unit: it copies sm.conf to the USB as a backup and writes its own output
# there, and it never modifies, deletes or moves anything on the CMU.
#
# The one exception is opt-in: with --ap it runs Mazda's own jci-wifiap.sh to
# bring up the debug access point. That changes runtime state only - a reboot
# undoes it. Without --ap nothing on the unit is touched at all.
#
# Usage:
#   sh cmu-collect.sh [/path/to/usb] [--ap] [--full-backup] [--sources]
#   sh cmu-collect.sh --help
#
# --sources adds the whole-/jci text search (05-grep-refs, 09-sources). On the
# car it takes ~15 minutes and cannot be interrupted (the debug terminal does
# not pass Ctrl+C), so it is off unless asked for.
#
# --full-backup tars the whole /jci tree to the stick. On build 74.00.331 there
# is no public firmware package to reflash, so this may be the only complete
# copy of the system that exists. Slow, needs the space, worth it.
#
# Written for BusyBox ash: POSIX sh, basic regular expressions, no bashisms.
# READ IT BEFORE YOU RUN IT. It has not been tested against a real CMU.

VERSION=1

usage() {
    sed -n '2,20p' "$0" | sed 's/^#//; s/^ //'
    exit 0
}

USB=""
START_AP=0
FULL=0
SOURCES=0

for arg in "$@"; do
    case "$arg" in
        --help|-h) usage ;;
        --ap)      START_AP=1 ;;
        --full-backup) FULL=1 ;;
        --sources) SOURCES=1 ;;
        -*)        echo "unknown option: $arg" >&2; exit 2 ;;
        *)         USB="$arg" ;;
    esac
done

# ---------------------------------------------------------------- USB target

# The CMU mounts USB sticks read-only (they are music sources to it), so a
# stick that fails the write test gets one remount,rw before it is rejected.
# That only changes how the stick is mounted, nothing on the head unit.
usb_writable() {
    touch "$1/.cmu-write-test" 2>/dev/null && { rm -f "$1/.cmu-write-test"; return 0; }
    mount -o remount,rw "$1" 2>/dev/null || return 1
    touch "$1/.cmu-write-test" 2>/dev/null && { rm -f "$1/.cmu-write-test"; return 0; }
    return 1
}

if [ -n "$USB" ]; then
    usb_writable "$USB" || USB_RO="$USB"
    [ -n "$USB_RO" ] && USB=""
else
    # Only real USB sticks (sda1, sdb1, ...), never the navigation SD card
    # (/tmp/mnt/sd_nav), which a plain sd* pattern would try first.
    for cand in /tmp/mnt/sd[a-z][0-9]* /mnt/sd[a-z][0-9]* /media/sd[a-z][0-9]*; do
        [ -d "$cand" ] || continue
        if usb_writable "$cand"; then
            USB="$cand"
            break
        fi
    done
fi

if [ -z "$USB" ] || [ ! -d "$USB" ]; then
    echo "No writable USB directory found${USB_RO:+ ($USB_RO would not remount read-write)}." >&2
    echo "Pass the stick's path, e.g.: sh $0 /tmp/mnt/sda1" >&2
    echo "Candidates seen:" >&2
    ls -d /tmp/mnt/* /mnt/* >&2 2>/dev/null
    exit 1
fi

STAMP=`date +%Y%m%d-%H%M%S 2>/dev/null` || STAMP=unknown-time
OUT="$USB/cmu-collect-$STAMP"
mkdir -p "$OUT" || { echo "Cannot create $OUT" >&2; exit 1; }

LOG="$OUT/00-run.log"
say() { echo "$@"; echo "$@" >> "$LOG"; }

say "cmu-collect.sh v$VERSION"
say "mzd-wireless-carplay v1.0.1 - Dang Khoa (dangkhoa116) - github.com/dangkhoa116/mzd-wireless-carplay"
say "output: $OUT"
say ""

# ---------------------------------------------------------------- redaction
#
# Strips the things that identify the car or the unit before anything is
# written: MAC addresses, long hex blobs (keys), the AP SSID suffix, and the
# value side of any serial/key/secret/password/token/IMEI/ICCID/VIN setting.
# Local IPv4 addresses are deliberately KEPT - 192.168.53.1 is the useful bit.
#
# Case-insensitive matching is spelled out as character classes on purpose:
# BusyBox sed's /I flag is not portable, plain BREs are.

redact() {
    # NAME, or NAME_suffix, followed by = or : . A letter straight after NAME
    # does not count, so keyboard=, passthrough= and vinyl= are left alone.
    sed \
      -e 's/[0-9A-Fa-f][0-9A-Fa-f]\(:[0-9A-Fa-f][0-9A-Fa-f]\)\{5\}/[MAC-REDACTED]/g' \
      -e 's/[0-9A-Fa-f]\{16,\}/[HEX-REDACTED]/g' \
      -e 's/CMU-[0-9A-Za-z][0-9A-Za-z][0-9A-Za-z][0-9A-Za-z]/CMU-XXXX/g' \
      -e 's/Mazda-[0-9A-Za-z]\{6\}/Mazda-XXXXXX/g' \
      -e 's/\([Ss][Ee][Rr][Ii][Aa][Ll]\([Nn][Oo]\)*\([Nn][Uu][Mm][Bb][Ee][Rr]\)*\(_[A-Za-z_]*\)*[ ]*[=:][ ]*\).*/\1[REDACTED]/' \
      -e 's/\([Kk][Ee][Yy]\(_[A-Za-z_]*\)*[ ]*[=:][ ]*\).*/\1[REDACTED]/' \
      -e 's/\([Pp][Ss][Kk]\(_[A-Za-z_]*\)*[ ]*[=:][ ]*\).*/\1[REDACTED]/' \
      -e 's/\([Ss][Ee][Cc][Rr][Ee][Tt]\(_[A-Za-z_]*\)*[ ]*[=:][ ]*\).*/\1[REDACTED]/' \
      -e 's/\([Pp][Aa][Ss][Ss]\([Ww][Oo][Rr][Dd]\)*\([Ww][Dd]\)*\([Pp][Hh][Rr][Aa][Ss][Ee]\)*\(_[A-Za-z_]*\)*[ ]*[=:][ ]*\).*/\1[REDACTED]/' \
      -e 's/\([Tt][Oo][Kk][Ee][Nn]\(_[A-Za-z_]*\)*[ ]*[=:][ ]*\).*/\1[REDACTED]/' \
      -e 's/\([Ii][Mm][Ee][Ii]\(_[A-Za-z_]*\)*[ ]*[=:][ ]*\).*/\1[REDACTED]/' \
      -e 's/\([Ii][Cc][Cc][Ii][Dd]\(_[A-Za-z_]*\)*[ ]*[=:][ ]*\).*/\1[REDACTED]/' \
      -e 's/\([Vv][Ii][Nn]\(_[A-Za-z_]*\)*[ ]*[=:][ ]*\).*/\1[REDACTED]/'
}

# run <output-file> <label> <command...> - runs a command, redacts, records it
run() {
    dest="$OUT/$1"; shift
    label="$1"; shift
    tmp="$OUT/.run.tmp"
    "$@" > "$tmp" 2>&1
    st=$?
    {
        echo "### $label"
        echo "### \$ $*"
        echo
        redact < "$tmp"
        echo
        echo "### exit: $st"
    } >> "$dest"
    rm -f "$tmp"
    if [ "$st" = 0 ]; then
        say "  - $label"
    else
        say "  - $label (exit $st)"
    fi
}

# ---------------------------------------------------- stage 0: what is this

say "Stage 0: unit identification"
run 01-system.txt "uname" uname -a
for f in /jci/version.txt /jci/sm/version.txt /etc/version /etc/issue; do
    [ -f "$f" ] && run 01-system.txt "$f" cat "$f"
done
run 01-system.txt "mounts" mount
say ""

# ------------------------------------------- stage 1: configs, backup, radio

say "Stage 1: locate configs and back up sm.conf"

CONFLIST="$OUT/02-conf-paths.txt"
: > "$CONFLIST"
if [ -d /jci ]; then
    find /jci -name 'sm*conf' 2>/dev/null >> "$CONFLIST"
fi
# Fall back to a whole-rootfs sweep, skipping the virtual filesystems.
if [ ! -s "$CONFLIST" ]; then
    say "  (nothing under /jci - sweeping / )"
    find / -xdev \( -path /proc -o -path /sys -o -path /dev \) -prune -o \
        -name 'sm*conf' -print 2>/dev/null >> "$CONFLIST"
fi
say "  found `wc -l < "$CONFLIST"` candidate config file(s)"

SM_CONF=`grep '/sm\.conf$' "$CONFLIST" 2>/dev/null | head -n 1`
SM_WCP=`grep '/sm_WCP\.conf$' "$CONFLIST" 2>/dev/null | head -n 1`
say "  sm.conf     : ${SM_CONF:-NOT FOUND}"
say "  sm_WCP.conf : ${SM_WCP:-NOT FOUND}"

# The safety backup. Deliberately NOT redacted - this is what you restore from
# if an attempt goes wrong. Keep it on the USB (.gitignore
# already excludes *.bak).
if [ -n "$SM_CONF" ] && [ -f "$SM_CONF" ]; then
    if cp "$SM_CONF" "$OUT/sm.conf.bak" 2>/dev/null; then
        say "  BACKED UP   : $SM_CONF -> $OUT/sm.conf.bak (raw)"
    else
        say "  !! BACKUP FAILED - stop here and sort this out before changing anything"
    fi
fi

# A single-file backup is not enough. Take the whole config directory, plus a
# manifest of /jci, so that (a) there is something real to restore from and
# (b) a later before/after comparison can name every file that changed.

say ""
say "Stage 1: full config backup + change-detection manifest"

SM_DIR=""
[ -n "$SM_CONF" ] && SM_DIR=`dirname "$SM_CONF" 2>/dev/null`
if [ -n "$SM_DIR" ] && [ -d "$SM_DIR" ]; then
    if tar cf "$OUT/sm-dir.tar" -C "$SM_DIR" . 2>/dev/null; then
        say "  BACKED UP   : $SM_DIR -> sm-dir.tar (raw)"
    else
        say "  !! could not tar $SM_DIR - copying files individually"
        mkdir -p "$OUT/sm-dir"
        cp "$SM_DIR"/* "$OUT/sm-dir/" 2>/dev/null && say "  copied $SM_DIR/* -> sm-dir/"
    fi
fi

# On a build with no public reflash package, the only copy of a working system
# is the one you make yourself, while you still have a working system.
if [ "$FULL" = 1 ] && [ -d /jci ]; then
    say "  --full-backup given: copying the whole /jci tree"
    NEED=`du -sk /jci 2>/dev/null | awk '{print $1}'`
    FREE=`df -k "$USB" 2>/dev/null | awk 'NR==2 {print $4}'`
    say "  need ~${NEED:-?} KB, free ${FREE:-?} KB on the stick"
    if [ -n "$NEED" ] && [ -n "$FREE" ] && [ "$FREE" -lt "$NEED" ]; then
        say "  !! NOT ENOUGH SPACE - skipping the full backup."
        say "  !! Use a bigger stick. Do not attempt any write without this."
    else
        say "  working... (minutes, not seconds - do not turn the car off)"
        # FAT32 cannot hold a file larger than 4 GiB. A single tar of a big /jci
        # would fail part-way and can leave a TRUNCATED archive that still looks
        # like an archive - the worst possible outcome for a backup. Above a
        # safe threshold, write one archive per top-level directory instead.
        if [ -n "$NEED" ] && [ "$NEED" -gt 3500000 ]; then
            say "  /jci is large; FAT32 caps a file at 4 GiB, so splitting by directory"
            SPLIT_OK=1
            for sub in /jci/*; do
                [ -e "$sub" ] || continue
                base=`basename "$sub"`
                if tar cf "$OUT/jci-$base.tar" -C /jci "$base" 2>/dev/null && \
                   tar tf "$OUT/jci-$base.tar" > /dev/null 2>&1; then
                    say "    jci-$base.tar (`du -sk "$OUT/jci-$base.tar" 2>/dev/null | awk '{print $1}'` KB, verified)"
                else
                    say "    !! FAILED on $base"
                    SPLIT_OK=0
                fi
            done
            if [ "$SPLIT_OK" = 1 ]; then
                say "  FULL BACKUP : split into per-directory archives. Keep all of them."
            else
                say "  !! BACKUP INCOMPLETE - at least one directory failed."
                say "  !! Do not write to this unit until you have a complete backup."
            fi
        elif tar cf "$OUT/jci-full.tar" /jci 2>/dev/null; then
            GOT=`du -sk "$OUT/jci-full.tar" 2>/dev/null | awk '{print $1}'`
            say "  FULL BACKUP : $OUT/jci-full.tar ($GOT KB)"
            # A tar that stopped early still exists and still opens. Verify it
            # lists cleanly rather than trusting that cp returned 0.
            if tar tf "$OUT/jci-full.tar" > /dev/null 2>&1; then
                say "  verified: archive lists cleanly"
                say "  Keep this. On .331 it is your only way back."
            else
                say "  !! ARCHIVE IS CORRUPT OR TRUNCATED - do not rely on it"
            fi
        else
            say "  !! FULL BACKUP FAILED - do not write to this unit"
        fi
    fi
fi

# Manifest: path, size and mtime for everything under /jci (fast), and md5 for
# the configs and any carplay binary (slow, so kept to what matters). Run this
# again after any change and diff the two files to see exactly what moved.
if [ -d /jci ]; then
    say "  building /jci manifest (this takes a moment)"
    ls -laR /jci 2>/dev/null | redact > "$OUT/08-manifest.txt"
    say "  manifest: `grep -c '^-' "$OUT/08-manifest.txt"` files"
    # NOT piped through redact: an md5 is 32 hex characters, so the long-hex
    # rule would blank exactly the values this section exists to record. A
    # checksum of a config file is not a secret; the file's contents are, and
    # those are not here.
    {
        echo "### md5 of configs and carplay binaries"
        find /jci -name 'sm*conf' -o -iname '*carplay*' 2>/dev/null | while read f; do
            [ -f "$f" ] || continue
            md5sum "$f" 2>/dev/null || cksum "$f" 2>/dev/null
        done
    } >> "$OUT/08-manifest.txt" 2>/dev/null
fi

say ""
say "Stage 1: Wi-Fi radio"
run 03-radio.txt "network interfaces" ls /sys/class/net
if [ -e /sys/class/net/wlan0 ]; then
    say "  wlan0 IS PRESENT"
    echo "wlan0: present" >> "$OUT/03-radio.txt"
else
    say "  wlan0 NOT present yet - this is a lead, not a dead end."
    say "  A combo chip only shows an interface once its module is loaded and"
    say "  its firmware blob is found. Stage 1b works out which is missing."
    echo "wlan0: absent before AP start" >> "$OUT/03-radio.txt"
fi
run 03-radio.txt "ifconfig -a" ifconfig -a
run 03-radio.txt "kernel view of interfaces" cat /proc/net/dev

# --- Stage 1b: is the radio there but unbound? -------------------------------
# Cheap, read-only, and the whole ballgame if wlan0 is missing: distinguish
# "no hardware" from "hardware present, driver not loaded" from "driver loaded,
# firmware blob missing".

say ""
say "Stage 1b: driver / firmware evidence"
run 07-driver.txt "loaded modules" lsmod
run 07-driver.txt "kernel ring buffer (wifi-related)" \
    sh -c 'dmesg 2>/dev/null | grep -i -e wlan -e wifi -e 80211 -e sdio -e brcm -e bcm43 -e mrvl -e marvell -e ath6 -e ath9 -e firmware'
run 07-driver.txt "wifi modules on disk" \
    sh -c 'find /lib/modules -name "*.ko" 2>/dev/null | grep -i -e wlan -e wifi -e 80211 -e brcm -e bcm43 -e mrvl -e ath'
run 07-driver.txt "firmware blobs on disk" \
    sh -c 'ls -la /lib/firmware 2>/dev/null; find /lib/firmware -iname "*brcm*" -o -iname "*bcm*" -o -iname "*mrvl*" -o -iname "*sd8*" 2>/dev/null'
run 07-driver.txt "sdio bus devices" sh -c 'ls -la /sys/bus/sdio/devices 2>/dev/null'
run 07-driver.txt "usb bus devices" sh -c 'lsusb 2>/dev/null || ls /sys/bus/usb/devices 2>/dev/null'
run 07-driver.txt "mmc hosts" sh -c 'ls -la /sys/class/mmc_host 2>/dev/null'
run 07-driver.txt "supplicant / hostapd present?" \
    sh -c 'ls -la /usr/sbin/wpa_supplicant /usr/sbin/hostapd /jci/bin/hostapd 2>/dev/null; find / -xdev -name "hostapd*" -o -name "wpa_supplicant*" 2>/dev/null | head -n 40'
run 07-driver.txt "mazda wifi scripts" sh -c 'ls -la /jci/bin/*wifi* /jci/bin/*ap* 2>/dev/null'

if [ "$START_AP" = 1 ]; then
    say "  --ap given: starting Mazda's debug AP (reboot undoes this)"
    if [ -f /jci/bin/jci-wifiap.sh ]; then
        run 03-radio.txt "jci-wifiap.sh" sh /jci/bin/jci-wifiap.sh
        run 03-radio.txt "ifconfig wlan0 (after AP)" ifconfig wlan0
        run 03-radio.txt "iwconfig (after AP)" iwconfig
        say ""
        say "  >>> CHECKPOINT: try to join SSID CMU-XXXX from your phone now."
        say "  >>> Joined     = the radio can run an access point."
        say "  >>> Not joined = read 07-driver.txt: module loaded? firmware blob found?"
    else
        say "  !! /jci/bin/jci-wifiap.sh not found - record that, it matters"
        echo "jci-wifiap.sh: MISSING" >> "$OUT/03-radio.txt"
    fi
else
    say "  (skipped - re-run with --ap to bring the access point up)"
fi
say ""

# ------------------------------------------- stage 2: configs and launcher

say "Stage 2: wired vs wireless configs and the launcher"

if [ -n "$SM_CONF" ] && [ -n "$SM_WCP" ]; then
    # Not redacted: these are stock service configs, identical on every unit
    # of this build, and a redaction here once hid the jciMMUI difference.
    {
        echo "### diff $SM_CONF $SM_WCP"; echo
        diff "$SM_CONF" "$SM_WCP"; dst=$?
        echo; echo "### exit: $dst  (1 = the files differ, which is expected)"
    } > "$OUT/04-smconf-diff.txt" 2>&1
    say "  - diff sm.conf sm_WCP.conf (unredacted)"
else
    say "  - diff SKIPPED (one or both configs missing - see 02-conf-paths.txt)"
    echo "diff skipped: sm.conf=${SM_CONF:-missing} sm_WCP.conf=${SM_WCP:-missing}" \
        >> "$OUT/04-smconf-diff.txt"
fi

# The launcher that picks the config lives outside /jci.
[ -f /usr/bin/autostart ] && run 11-autostart.txt "/usr/bin/autostart" cat /usr/bin/autostart
if [ "$SOURCES" = 1 ]; then
    run 05-grep-refs.txt "who references sm_WCP" grep -r "sm_WCP" /jci
    run 05-grep-refs.txt "who references sm.conf" grep -r "sm\.conf" /jci
fi
run 05-grep-refs.txt "carplay binaries on disk" find /jci -iname '*carplay*'
run 06-processes.txt "running carplay processes" sh -c 'ps | grep -i -e carplay -e L_jciCARPLAY | grep -v grep'
run 06-processes.txt "full process list" ps
say ""

# --- Stage 2c: the actual text of the files that decide this ----------------
# A grep shows matching lines; designing the change needs whole files. The
# launcher that picks between sm.conf and sm_WCP.conf is the switch, if one
# exists, and it is almost certainly a small shell script. Collect every text
# file that references either config or carplay, plus both configs in full.
# Redacted, size-capped, binaries skipped by content rather than by name.

# --- Stage 2b: THE GATE ------------------------------------------------------
# /usr/bin/autostart runs sm_WCP.conf when get_board_type.sh exits 2 (factory
# wireless hardware) and sm.conf otherwise. A wired-only unit returns 1; with
# the kit's gate installed and a trial armed it returns 2.

say "Stage 2b: the board-type gate (exit code 2 = WCP hardware)"

if grep -q "wcp-gate.sh" /jci/scripts/get_board_type.sh 2>/dev/null; then
    # The kit's gate is installed. Running it would answer from the trial
    # marker, not the hardware, and could spend a trial boot - so read state.
    say "  kit gate INSTALLED - not running it (it would answer from its marker)"
    {
        echo "### get_board_type.sh is the kit's wcp-gate.sh"
        echo "### trial boots left : `cat /data_persist/wcp-trial 2>/dev/null || echo 'none (disabled)'`"
        echo "### this boot decision: `sed -n 2p /data_persist/wcp-trial.boot 2>/dev/null` (2 = wireless)"
        echo "### original backed up: `ls /data_persist/wcp-mod/backup/ 2>/dev/null | tr '\n' ' '`"
    } > "$OUT/10-board-type.txt"
elif [ -x /jci/scripts/get_board_type.sh ]; then
    /jci/scripts/get_board_type.sh > "$OUT/.bt.tmp" 2>&1
    BT=$?
    rm -f "$OUT/.bt.tmp"
    say "  get_board_type.sh exit code: $BT"
    {
        echo "### get_board_type.sh exit code: $BT"
        if [ "$BT" = "2" ]; then
            echo "### 2 = THIS UNIT IS WCP HARDWARE by the OEM's own test."
        else
            echo "### not 2 - the OEM stack treats this unit as non-WCP."
            echo "### What the script actually tests is the next question; its"
            echo "### full text is below."
        fi
        echo
        echo "### --- /jci/scripts/get_board_type.sh ---"
        cat /jci/scripts/get_board_type.sh 2>/dev/null
    } 2>/dev/null | redact > "$OUT/10-board-type.txt"
    if [ "$BT" = "2" ]; then
        say "  >>> 2 = WCP HARDWARE. The OEM already considers this unit wireless-capable."
    else
        say "  >>> not 2. Read 10-board-type.txt: what does the script key on?"
    fi
else
    say "  get_board_type.sh NOT FOUND or not executable"
    echo "get_board_type.sh: absent" > "$OUT/10-board-type.txt"
    ls -la /jci/scripts 2>/dev/null | redact >> "$OUT/10-board-type.txt"
fi

# Related: where persistent mods live, and the reboot-on-failure setting that
# turns a bad CarPlay config into a boot loop.
run 10-board-type.txt "board type helpers" sh -c 'ls -la /jci/scripts/ 2>/dev/null | grep -i -e board -e type -e model -e variant'
run 10-board-type.txt "data_persist (writable, survives reboot)" sh -c 'ls -la /data_persist 2>/dev/null'
run 10-board-type.txt "reset_board setting (yes = reboot loop on failure)" sh -c 'grep -rn "reset_board" /jci 2>/dev/null'
run 10-board-type.txt "mount flags (is / read-only?)" sh -c 'mount | grep -E " / | /jci "'
say ""

if [ "$SOURCES" = 1 ]; then
say "Stage 2c: full text of the deciding files"

REFS="$OUT/.refs.tmp"
{
    [ -n "$SM_CONF" ] && echo "$SM_CONF"
    [ -n "$SM_WCP" ] && echo "$SM_WCP"
    grep -rl "sm_WCP" /jci 2>/dev/null
    grep -rl "sm\.conf" /jci 2>/dev/null
    grep -rli "carplay" /jci 2>/dev/null
    ls /jci/scripts/get_board_type.sh 2>/dev/null
    grep -rl "get_board_type" /jci 2>/dev/null
} 2>/dev/null | sort -u > "$REFS"

NFILES=0
NSKIP=0
while read -r f; do
    [ -n "$f" ] || continue
    [ -f "$f" ] || continue
    SZ=`wc -c < "$f" 2>/dev/null`
    [ -n "$SZ" ] || continue
    if [ "$SZ" -gt 65536 ]; then
        echo "### SKIPPED (too big, $SZ bytes): $f" >> "$OUT/09-sources.txt"
        NSKIP=`expr $NSKIP + 1`
        continue
    fi
    # Binary check by content: any non-printable, non-whitespace byte in the
    # first 4 KB. Extension-based guessing would miss the OEM binaries.
    if head -c 4096 "$f" 2>/dev/null | LC_ALL=C grep -q '[^[:print:][:space:]]' 2>/dev/null; then
        echo "### SKIPPED (binary): $f" >> "$OUT/09-sources.txt"
        NSKIP=`expr $NSKIP + 1`
        continue
    fi
    {
        echo "################################################################"
        echo "### FILE: $f  ($SZ bytes)"
        echo "################################################################"
        redact < "$f"
        echo
    } >> "$OUT/09-sources.txt"
    NFILES=`expr $NFILES + 1`
done < "$REFS"
rm -f "$REFS"
say "  collected $NFILES text file(s), skipped $NSKIP (binary or oversized)"
say ""
else
say "Stage 2c: skipped (add --sources for the slow whole-/jci text search)"
say ""
fi

# --- Stage 3: can THIS board's radio do what sm_WCP.conf asks of it? ---------
# The first run on the car showed a TI WiLink 7 (wl12xx driver, firmware
# 7.3.x, WL128x Bluetooth init) running as a Wi-Fi CLIENT under sm.conf's
# args="UCP". sm_WCP.conf drops "UCP", so the Wi-Fi scripts decide what the
# radio does instead - their text is the answer. Wireless CarPlay also wants
# 5 GHz, which is a property of the chip and its NVS/firmware.
#
# The other question is whether any binary checks the board-type GPIOs itself
# instead of trusting the gate. A targeted search, not all of /usr: the CarPlay,
# Bluetooth, USB, network and HMI services named in the sm.conf diff.
# Fast (well under a minute) and read-only.

say "Stage 3: Wi-Fi mode, band, and hidden hardware checks"
for f in /jci/scripts/start_wifi.sh /jci/scripts/stage_wifi.sh \
         /jci/scripts/jci-wifiap.sh /jci/scripts/start_network.sh \
         /etc/hostapd.conf; do
    [ -f "$f" ] && run 12-wifi.txt "$f" cat "$f"
done
run 12-wifi.txt "TI firmware / NVS files" ls -laR /lib/firmware/ti-connectivity
run 12-wifi.txt "all kernel modules" find /lib/modules -name '*.ko'
run 12-wifi.txt "wiphy bands (iw list)" sh -c 'iw list 2>&1 || iw phy 2>&1'
run 12-wifi.txt "ieee80211 phys" sh -c 'ls -la /sys/class/ieee80211/ 2>&1'
run 12-wifi.txt "current link (frequency)" sh -c 'iw dev wlan0 link 2>&1; cat /proc/net/wireless 2>&1'

HW_DIRS=""
for d in /usr/bin /usr/sbin /usr/lib /jci/carplay /jci/lib /jci/bds /jci/usbmgr \
         /jci/mmui /jci/nms /jci/bca /jci/aapa /jci/navi /jci/lds /jci/cdrp \
         /jci/devicemanager /jci/scripts /jci/bin; do
    [ -d "$d" ] && HW_DIRS="$HW_DIRS $d"
done
# One pass over the directories (the CMU's flash is slow, and Ctrl+C does not
# reach the debug terminal), then sort the few hits by which name they carry.
HITS="$OUT/.hw.tmp"
grep -rl -e TP1056 -e TP1029 -e get_board_type -e ublox.txt $HW_DIRS /etc \
    > "$HITS" 2>/dev/null
for pat in TP1056 TP1029 get_board_type ublox.txt; do
    {
        echo "### files containing $pat"
        while read -r f; do grep -l -e "$pat" "$f" 2>/dev/null; done < "$HITS"
        echo
    } >> "$OUT/13-hwcheck.txt"
done
rm -f "$HITS"
say "  - hidden hardware checks (13-hwcheck.txt)"
run 13-hwcheck.txt "gpio names exported" sh -c 'ls /sys/class/gpio 2>&1'
say ""

# --- Stage 4: live state - what is actually running on THIS boot ------------
# Run during a WCP trial boot, this is the result of the experiment: did the
# unit bring up an access point, on which band/channel, did the CarPlay/iAP
# daemons start, which services did the service manager fail. The board has
# a WL128x whose NVS enables 2.4 GHz only (iw shows band 2 with no channels),
# so whether the WCP software settles for 2.4 GHz is decided here, not on paper.

say "Stage 4: live Wi-Fi / CarPlay state (this boot)"
run 14-live.txt "board-type decision this boot" \
    sh -c 'echo "trial left: `cat /data_persist/wcp-trial 2>&1`"; echo "this boot: `cat /data_persist/wcp-trial.boot 2>&1`"; ls -la /data_persist/ublox.txt 2>&1'
run 14-live.txt "which sm config is running" sh -c 'ps | grep "/jci/sm/sm " | grep -v grep'
run 14-live.txt "wlan0 mode / channel" sh -c 'iw dev 2>&1; iw dev wlan0 info 2>&1; iw dev wlan0 link 2>&1; ifconfig wlan0 2>&1'
run 14-live.txt "wifi / carplay daemons" \
    sh -c 'ps | grep -i -e hostapd -e udhcp -e wpa_supp -e carplay -e mdns -e iap -e bds -e nms | grep -v grep'
run 14-live.txt "generated AP / DHCP / supplicant configs" \
    sh -c 'for f in /tmp/*hostapd* /tmp/*udhcp* /tmp/*wpa* /var/run/*hostapd* /var/run/*wpa* /var/run/*udhcp*; do case "$f" in *.leases) continue ;; esac; [ -f "$f" ] && { echo "== $f"; cat "$f"; echo; }; done'
run 14-live.txt "firewall (WCP chain active?)" sh -c 'iptables -L -n 2>&1'
run 14-live.txt "service manager events (failed services)" sh -c 'tail -n 300 /tmp/smevents.txt 2>&1'
run 14-live.txt "kernel log, last 150 lines" sh -c 'dmesg 2>&1 | tail -n 150'
say ""

# ---------------------------------------------------------------- wrap up

say "Done."
say ""
say "On the USB: $OUT"
say "  00-run.log          this transcript"
say "  01-system.txt       firmware / kernel"
say "  02-conf-paths.txt   where the configs live"
say "  03-radio.txt        wlan0 + AP result"
say "  04-smconf-diff.txt  wired vs wireless config"
say "  05-grep-refs.txt    carplay files (+ who reads which config, --sources)"
say "  06-processes.txt    is jciCARPLAY running"
say "  07-driver.txt       radio present but unbound? <- if wlan0 was missing"
say "  11-autostart.txt    the launcher that picks sm.conf or sm_WCP.conf"
say "  12-wifi.txt         Wi-Fi scripts, AP config, firmware, bands"
say "  13-hwcheck.txt      binaries that check the board-type pins themselves"
say "  14-live.txt         what is running NOW: AP, channel, daemons, failures"
say "  10-board-type.txt   get_board_type.sh result: 1 = wired, 2 = wireless"
say "  09-sources.txt      full text of files naming the configs (--sources)"
say "  08-manifest.txt     every file under /jci + checksums <- run again after"
say "                      any change and diff, to see what moved"
say "  sm-dir.tar          RAW backup of the whole config dir"
[ "$FULL" = 1 ] && say "  jci-full.tar        RAW full system copy - keep it somewhere safe"
say "  sm.conf.bak         RAW backup of sm.conf"
say ""
say "Text reports are redacted (MACs, keys, serials). The .tar and .bak files are"
say "raw backups - keep them private."
