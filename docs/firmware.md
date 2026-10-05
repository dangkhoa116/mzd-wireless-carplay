# Firmware compatibility

## Verified builds

The mod depends on five files. These are their md5 sums:

| File | 74.00.331 4A N | 74.00.333A |
| --- | --- | --- |
| `/usr/bin/autostart` | `90dd7122d11f6f2a279c306193a13810` | same |
| `/jci/scripts/get_board_type.sh` | `89e4842bc3911d360d1b89ff3001e5ec` | same |
| `/jci/sm/sm_WCP.conf` | `030e918f5d6edcd62d196ee37b86fe99` | same |
| `/jci/sm/sm.conf` | `74d9fc389b74fb01d0cfc2615a82c782` | same |
| `/jci/scripts/jci-fw.sh` | `d667c2ab61b32516cae9d108d75a8791` | same |

All five are byte-identical, so the gate works on 74.00.333 unchanged. **It has
not yet been run on a car on 74.00.333** — only the files it depends on have
been compared.

The whole `/jci` tree is 5834 files in both builds, the same set, with six
files changed: `gracenote/gracenote_server`,
`gui/resources/js/system/systemAppDict_mn_TW.js`, `lib/libjcireflashua.so`,
`settings/svcjciblmsettings.so`, `version.ini` and
`videoctrl/svcjcivideoctrl.so`. None of them touch CarPlay, the service
manager, networking or Bluetooth.

## What a dealer update does to the mod

74.00.333A is `UPType = "Reinstall"`, `SubUPType = "Mass"` — a full reflash,
not the incremental `rootfs1upd` that 74.00.324A ships.

Erased:

- **`/` (`/dev/ffx01p1`)** — repartitioned, formatted, stock rootfs extracted.
  The gate is gone and the unit is un-rooted.
- `/tmp/mnt/data` (`/dev/ffx01p4`) — formatted. This holds the car's
  Bluetooth state (`bt_addr_secondary.dat`, `bt_connect_info_at_last_time.dat`,
  per-phone favourites), so the car forgets its paired phones while the phones
  still remember the car.
- `/dev/mtd4` (`nv-config`) — `flash_erase`
- `/resources` (`/dev/mmcblk0p1`) — contents removed, then rewritten
- the `cmu` password hash and `authorized_keys` in `/config-mfg`

Kept:

- **`/data_persist` (`/dev/mmcblk0p2`)** — a different device from the `ffx01`
  the updater formats, so `/data_persist/wcp-trial` and
  `/data_persist/wcp-mod/backup` survive. This package has no
  `cleandatapersist` step (74.00.324A had one), and `pre_load_data_partition.sh`
  only deletes `sirius-xm`, behind a check for the NA flavor.

## After an update

1. Pair the phone again, starting clean. Seen on the car after the 74.00.333
   update: Bluetooth pairing fails with **Unable to Pair Device / Invalid Code
   Entry**. The car pairs by numeric comparison (`ioCap="DISPLAY_YES_NO"` in
   `BdsConfiguration.xml`), and the message comes from `bds` reporting
   `PairingFailed`. On the iPhone, forget the car under Bluetooth **and** under
   General → CarPlay; delete the iPhone on the car; then pair, confirming the
   6-digit code on both screens.
2. Re-root with [mzd-evo/mzd-connect-1-root](https://github.com/mzd-evo/mzd-connect-1-root).
   Its surface in `/jci/gui` is unchanged between the two builds — the only
   file that differs there is a language dictionary.
3. Run the install again from step 2 of [`../INSTALL.md`](../INSTALL.md).

`wcp-enable.sh` never overwrites an existing backup, so the originals kept in
`/data_persist/wcp-mod/backup` before the update are reused. On 74.00.333 that
is still correct, because all three files it holds are identical in both builds.

## How to check a future build yourself

A `.up` file is a ZIP. The root filesystem is `rootfs1/e0000000001.dat.gz`
(or `rootfs1upd/…` for an incremental package), which is **double**-gzipped and
unpacks to a tar of the whole rootfs. Compare the five files above against the
car's own `cmu-collect.sh --full-backup` output (`jci-full.tar`), and read
`main_instructions.ini` for `UPType` to see whether the package is a reinstall
or an incremental update.

---

mzd-wireless-carplay v1.0.3 · © 2026 Đăng Khoa ([@dangkhoa116](https://github.com/dangkhoa116)) · MIT License · https://github.com/dangkhoa116/mzd-wireless-carplay
