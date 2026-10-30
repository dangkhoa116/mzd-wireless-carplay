#!/bin/sh
# Open the CarPlay touch menu from a root terminal: sh /tmp/mnt/sda1/run.sh
HERE=$(CDPATH= cd "$(dirname "$0")" && pwd) || exit 1
exec sh "$HERE/tweaks.sh" "$@"
