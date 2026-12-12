# Changelog

## Unreleased

- New: `wcp-enable.sh` checks the rest of the wireless-CarPlay chain, not just
  the gate. Seen on a car rooted by someone else earlier: the gate installed
  and the screen offered "Wi-Fi: Apple CarPlay", but it never connected. It now
  checks that `start_network.sh` still runs `jci-fw.sh start WCP`, `jci-fw.sh`
  still has the `wcp_packets` chain, `autostart` still launches `sm_WCP.conf`,
  and that `developer_mode_on_flag` / `testmode.conf` are absent. The dry run
  (go.sh option "dry-run") shows the result. Flags are removed; a broken file is
  replaced only by a stock copy you put in `stock/` on the USB, and only if its
  md5 is a known stock one (the kit ships no Mazda files). Old copies go to
  `/data_persist/wcp-mod/repair`, and `wcp-rollback.sh` puts them back.
- New: SSH is kept when `jci-fw.sh` is repaired. A root that swapped in its own
  `jci-fw.sh` (SSH on 22/24000/36000, no `wcp_packets` chain, no `wcpset`)
  blocks every wireless-CarPlay port, so the phone joins the car's Wi-Fi but
  CarPlay never starts (seen in a field log). The fix puts back the stock file
  and adds two ACCEPT lines for ports 22 and 24000, so CarPlay and SSH both
  work. Automatic only if the old file (or an old copy from this kit or the
  "usb-wcp-restore" kit) opened port 22; `--keep-ssh` / `--no-ssh` override.
  The `jci-fw.sh` check now also requires `wcpset`.

- New: USB-autorun kit (`tools/autorun/`, built as
  `mzd-wireless-carplay-<version>-usb-autorun.zip`). For a head unit that is
  already rooted with USB autorun (as used by FMOnOff / KhoangCachHUD): insert
  the stick and a touch menu opens with the current status, then
  CAI DAT / GO BO / HUY and CHAY THU / VINH VIEN. It runs the same
  `wcp-enable.sh` / `wcp-rollback.sh`; no root kit, keyboard or third-party
  trigger needed. Without autorun: `sh /tmp/mnt/sda1/run.sh` from a root terminal.
- New: simulated head-unit tests (`tests/`) covering the menu, trial expiry,
  permanent mode, byte-exact rollback and the single-menu lock.
- Fix: `go.sh` status (option 3) showed a permanent install as
  "TRIAL, 999996 boot(s) left" after the first few boots. The gate counts the
  permanent marker (999999) down by one each boot, so status now treats any
  value of 900000 or more as permanent, and a used-up trial (0) as "next boot
  is WIRED". Display only: the gate's boot decision was always correct.
  Found by running the full install / boot / rollback cycle on a simulated
  head unit (BusyBox ash, fake `jci-dialog`, synthetic `sm*.conf`).

## v1.0.3: firmware 74.00.333, Vietnamese in-car steps, per-install log

- `docs/firmware.md` — 74.00.333 verified compatible: `autostart`,
  `get_board_type.sh`, `sm_WCP.conf`, `sm.conf` and `jci-fw.sh` are
  byte-identical to 74.00.331, and only six unrelated files in `/jci` changed.
  No script changes needed. Not yet run on a car on 74.00.333.
- Documents what a dealer update does: the 74.00.333 package is a full
  reinstall that reformats `/` (removing the gate and root access) but leaves
  `/data_persist` and its backups in place. README, INSTALL.md and INSTALL.vi.md
  now say to re-root and install again afterwards.
- The same update erases the car's Bluetooth pairings (`/data`); seen on the car
  as "Unable to Pair Device / Invalid Code Entry". Both install guides now list
  the clean re-pair steps (forget the car on the iPhone, Bluetooth and CarPlay).
- `.gitattributes` checks every text file out with LF. On Windows, Git's default
  `core.autocrlf=true` checked the scripts out as CRLF, and `tools/build-kit.sh`
  refused to build from that checkout.
- `go.sh` now writes a transcript of each action (stdout and stderr, errors
  included) to `wcp-go.log` on the USB while still showing it on screen, so a
  failed install can be read back later without photographing the terminal.
- `IN-CAR-STEPS.vi.txt` — a Vietnamese translation of the in-car terminal steps,
  now included in the release kit.

## v1.0.2: one-command menu (go.sh)

- `go.sh` — a short, number-menu wrapper for the terminal method. The whole flow
  becomes one short typed line (`sh /mnt/sda1/go.sh`) plus a single digit:
  install (trial), make permanent, status, or rollback. It calls the same tested
  `wcp-enable.sh` / `wcp-rollback.sh`; the gate and its self-expiring safety net
  are unchanged.

## v1.0.1: never write to the navigation SD card

- `wcp-enable.sh` and `cmu-collect.sh`: when no stick path is given, the
  automatic stick search matched the navigation SD card (`/tmp/mnt/sd_nav`)
  before the USB stick. On a car with a map card, the backup copy
  (`wcp-enable.sh`) or the full backup of about 345 MB (`cmu-collect.sh
  --full-backup`) could go to the map card. The search now only matches USB
  sticks (`sda1`, `sdb1`, ...). Cars without a map card are not affected.
  Giving the stick path, as the guides do, was always safe.

## v1.0.0 — first release

Native wireless CarPlay on a wired-only Mazda Connect unit, confirmed working on
a 2025 Mazda CX-5 (Vietnam), CMU150, firmware 74.00.331 4A N: wireless CarPlay,
music, GPS and phone calls.

- `wcp-enable.sh` — guarded installer: dry-run by default, backups that are never
  overwritten, `reset_board` disabled in `sm_WCP.conf`, gate verified (exit 2,
  silent) before anything is armed, one self-expiring trial boot by default,
  `--permanent` to keep it, re-arm mode when already installed.
- `wcp-gate.sh` — replacement `get_board_type.sh`: silent, self-expiring,
  fail-closed, one cached answer per boot, falls back to the stock GPIO check.
- `wcp-rollback.sh` — full undo.
- `cmu-collect.sh` — read-only full backup of `/jci` and diagnostics.
- Handles the unit's read-only USB mount, and no command needs `_` or `|`.

---

mzd-wireless-carplay v1.0.3 · © 2026 Đăng Khoa ([@dangkhoa116](https://github.com/dangkhoa116)) · MIT License · https://github.com/dangkhoa116/mzd-wireless-carplay
