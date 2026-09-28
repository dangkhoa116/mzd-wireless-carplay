# Disclaimer

This project modifies the Mazda Connect (CMU) infotainment system. It is shared
for owners working on **their own** vehicles, at their own risk.

- **It changes system files.** The installer backs up every file it touches,
  disables the service manager's reboot-on-failure setting for the wireless
  config, and by default arms a single self-expiring trial boot. Even so, a
  write to the head unit can go wrong in ways not seen on the tested car.
- **Tested on one configuration.** 2025 Mazda CX-5 (Vietnam), CMU150, firmware
  74.00.331 4A N. Other models, regions or firmware builds may differ.
- **Firmware 74 cannot be reflashed** with a public package on some builds
  (74.00.331 among them). The full backup step is not optional.
- **No warranty, no liability.** The author accepts no responsibility for damage
  to your vehicle, data loss, or any other consequence.
- **Warranty and compliance.** Modifying the head unit may void your vehicle
  warranty and may be regulated where you live. You are responsible for that.
- **Third-party payload.** Root access uses
  [mzd-evo/mzd-connect-1-root](https://github.com/mzd-evo/mzd-connect-1-root),
  which is not part of this project. Read it before you run it.
- **Never operate the head unit or run these steps while driving.**

By using anything in this repository you accept these terms.

---

mzd-wireless-carplay v1.0.1 · © 2026 Đăng Khoa ([@dangkhoa116](https://github.com/dangkhoa116)) · MIT License · https://github.com/dangkhoa116/mzd-wireless-carplay
