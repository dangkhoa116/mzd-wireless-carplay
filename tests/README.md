# Simulated head-unit tests

Runs the USB-autorun kit through install / boot / rollback on a fake CMU root:
BusyBox ash, a scripted `jci-dialog`, synthetic `sm.conf` / `sm_WCP.conf`, and
`mount` / `reboot` stubs that only log. Nothing touches the host.

Needs Linux, root (for `unshare` + `chroot`) and a BusyBox build that does
**not** prefer applets over `$PATH` (Debian/Ubuntu `busybox`, not
`busybox-static`), otherwise the real `mount`/`reboot` applets bypass the stubs.

```sh
sh tools/build-kit.sh                    # or assemble a USB tree by hand
K=/path/to/usb-tree                      # kit + tools/autorun/* + empty jci-autoupdate
R=$(mktemp -d)/root
sh tests/fakecmu-mkroot.sh "$R" "$K" /usr/bin/busybox
cp tests/fakecmu-tests.sh "$R/test.sh"
mkdir -p "$R/pristine" && cp "$R"/jci/sm/*.conf "$R"/jci/scripts/get_board_type.sh "$R/pristine/"
unshare -m -p -f --mount-proc="$R/proc" chroot "$R" /bin/sh /test.sh
```

It checks the menu flow, trial expiry, permanent mode, byte-exact rollback,
the single-menu lock and the missing-files warning. It does not test the real
Mazda `jci-dialog`, USB autorun, boot chain, CarPlay or Wi-Fi.
