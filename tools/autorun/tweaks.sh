#!/bin/sh
# tweaks.sh - USB autorun entry for mzd-wireless-carplay.
#   https://github.com/dangkhoa116/mzd-wireless-carplay
#   Copyright (c) 2026 Dang Khoa (dangkhoa116). MIT License.
#
# Run by the head unit's USB autorun (dataRetrieval_config.txt CMD_LINE) on a
# CMU that is already rooted with USB autorun, the same way as FMOnOff /
# KhoangCachHUD. Changes nothing by itself: it only opens the touch menu.
HERE=$(CDPATH= cd "$(dirname "$0")" && pwd) || exit 1
LOCK=/tmp/wcp-menu.lock
export PATH="${PATH:-/bin}:/bin:/sbin:/usr/bin:/usr/sbin:/jci/tools"

[ "$(id -u)" = 0 ] || { echo 'STOP: root required' >&2; exit 1; }
if [ ! -f "$HERE/wcp-menu.sh" ] || [ ! -f "$HERE/wcp-enable.sh" ]; then
  echo 'STOP: kit files missing; extract the whole ZIP to the USB root.' >&2
  [ -x /jci/tools/jci-dialog ] && /jci/tools/jci-dialog --info --title='Wireless CarPlay' \
    --text='Thieu tep CarPlay.\nGiai nen TOAN BO ZIP vao goc USB.' --no-cancel &
  exit 1
fi

# Detach from the short-lived autorun parent so the menu is not killed with it.
if [ "${WCP_MENU_CHILD:-0}" != 1 ]; then
  export WCP_MENU_CHILD=1
  if command -v setsid >/dev/null 2>&1; then
    setsid sh "$HERE/tweaks.sh" "$@" </dev/null >/tmp/wcp-menu-launch.log 2>&1 &
    exit 0
  elif command -v nohup >/dev/null 2>&1; then
    nohup sh "$HERE/tweaks.sh" "$@" </dev/null >/tmp/wcp-menu-launch.log 2>&1 &
    exit 0
  fi
fi
trap '' HUP

# One menu at a time (autorun can fire more than once per insert).
if ! mkdir "$LOCK" 2>/dev/null; then
  old=$(cat "$LOCK/pid" 2>/dev/null)
  case "$old" in ''|*[!0-9]*) exit 0;; *) kill -0 "$old" 2>/dev/null && exit 0;; esac
  rm -f "$LOCK/pid"; rmdir "$LOCK" 2>/dev/null; mkdir "$LOCK" 2>/dev/null || exit 0
fi
echo $$ > "$LOCK/pid"
trap 'rm -f "$LOCK/pid"; rmdir "$LOCK" 2>/dev/null' EXIT

sh "$HERE/wcp-menu.sh"
