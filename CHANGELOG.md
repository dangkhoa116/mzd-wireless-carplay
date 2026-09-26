# Changelog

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

mzd-wireless-carplay v1.0.0 · © 2026 Đăng Khoa ([@dangkhoa116](https://github.com/dangkhoa116)) · MIT License · https://github.com/dangkhoa116/mzd-wireless-carplay
