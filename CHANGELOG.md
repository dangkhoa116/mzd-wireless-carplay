# Changelog

## v1.0.2: one-command menu (go.sh)

- `go.sh` — a short, number-menu wrapper for the terminal method. The whole flow
  becomes one short typed line (`sh /mnt/sda1/go.sh`) plus a single digit:
  install (trial), make permanent, status, or rollback. It calls the same tested
  `wcp-enable.sh` / `wcp-rollback.sh`; the gate and its self-expiring safety net
  are unchanged. Every action is also written to `wcp-go.log` on the USB, so a
  failed install can be read back without photographing the screen.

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

mzd-wireless-carplay v1.0.2 · © 2026 Đăng Khoa ([@dangkhoa116](https://github.com/dangkhoa116)) · MIT License · https://github.com/dangkhoa116/mzd-wireless-carplay
