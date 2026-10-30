#!/bin/sh
#
# Part of mzd-wireless-carplay v1.0.3
#   https://github.com/dangkhoa116/mzd-wireless-carplay
# Copyright (c) 2026 Dang Khoa (dangkhoa116). MIT License - see LICENSE.
# SPDX-License-Identifier: MIT
#
# build-kit.sh - build the release zip that goes on the USB stick.
#
# Usage: sh tools/build-kit.sh [version]
#   -> dist/mzd-wireless-carplay-<version>.zip              (terminal kit)
#   -> dist/mzd-wireless-carplay-<version>-usb-autorun.zip  (touch menu, for a
#      head unit that is already rooted with USB autorun - see tools/autorun/)
#
# The root payload (mzd-evo/mzd-connect-1-root) is deliberately not included:
# users download it from its own repository.

set -e
VERSION="${1:-v1.0.3}"
ROOT=`cd "\`dirname "$0"\`/.." && pwd`
OUT="$ROOT/dist"
STAGE="$OUT/stage"
ZIP="$OUT/mzd-wireless-carplay-$VERSION.zip"

rm -rf "$STAGE"
mkdir -p "$STAGE"
for f in wcp-enable.sh wcp-gate.sh wcp-rollback.sh cmu-collect.sh go.sh IN-CAR-STEPS.txt IN-CAR-STEPS.vi.txt; do
    cp "$ROOT/tools/$f" "$STAGE/"
done
cp "$ROOT/INSTALL.md" "$STAGE/INSTALL.txt"
cp "$ROOT/INSTALL.vi.md" "$STAGE/INSTALL-VI.txt"
cp "$ROOT/DISCLAIMER.md" "$STAGE/DISCLAIMER.txt"
cp "$ROOT/CREDITS.md" "$STAGE/CREDITS.txt"

# The head unit's shell chokes on CRLF; refuse to ship one.
if grep -l "`printf '\r'`" "$STAGE"/* >/dev/null 2>&1; then
    echo "CRLF line endings found in the kit - fix before release" >&2
    exit 1
fi
for f in "$STAGE"/*.sh; do sh -n "$f"; done

rm -f "$ZIP"
(cd "$STAGE" && zip -q -X "$ZIP" *)
rm -rf "$STAGE"
echo "built $ZIP"

# --- USB-autorun kit: same scripts, opened from a touch menu ---------------
AZIP="$OUT/mzd-wireless-carplay-$VERSION-usb-autorun.zip"
mkdir -p "$STAGE"
for f in wcp-enable.sh wcp-gate.sh wcp-rollback.sh cmu-collect.sh go.sh; do
    cp "$ROOT/tools/$f" "$STAGE/"
done
for f in tweaks.sh run.sh wcp-menu.sh dataRetrieval_config.txt HUONG-DAN.txt; do
    cp "$ROOT/tools/autorun/$f" "$STAGE/"
done
: > "$STAGE/jci-autoupdate"
if grep -l "`printf '\r'`" "$STAGE"/* >/dev/null 2>&1; then
    echo "CRLF line endings found in the autorun kit - fix before release" >&2
    exit 1
fi
for f in "$STAGE"/*.sh; do sh -n "$f"; done
rm -f "$AZIP"
(cd "$STAGE" && zip -q -X "$AZIP" *)
rm -rf "$STAGE"
echo "built $AZIP"
echo "mzd-wireless-carplay $VERSION - Dang Khoa (dangkhoa116) - github.com/dangkhoa116/mzd-wireless-carplay"
