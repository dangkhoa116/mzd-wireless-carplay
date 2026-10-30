# Mazda Connect — Native Wireless CarPlay (no adapter)

Turns on Mazda's **own, built-in wireless Apple CarPlay** on a Mazda Connect head
unit that shipped **wired-only** — no dongle, no hardware change, no firmware flash.

**Status: working.** Tested on a 2025 Mazda CX-5 (Vietnam), CMU150, firmware
**74.00.331 4A N**: wireless CarPlay, music, GPS and phone calls all work, and
every service starts normally in wireless mode. **74.00.333** carries the same
files byte for byte ([`docs/firmware.md`](docs/firmware.md)).

> Read [`DISCLAIMER.md`](DISCLAIMER.md) first. This modifies your car's head unit.
> The default install is a **one-boot trial that undoes itself**; only make it
> permanent after the trial works on your car.

## How it works (short version)

Mazda's firmware already contains wireless CarPlay. At every boot,
`/usr/bin/autostart` asks one script — `/jci/scripts/get_board_type.sh` — what
kind of board this is. That script reads two hardware pins:

- answer **2** ("new hardware") → the unit starts with `sm_WCP.conf` → **wireless CarPlay**
- anything else → `sm.conf` → **wired only**

The two configs run the same programs; the wireless one just adds a `wcp`
argument to CarPlay, Bluetooth, USB, networking and the screen. This project
replaces that one script with a gate that answers **2** while a trial counter
says so, and otherwise falls back to the original pin check.

Full explanation: [`docs/how-it-works.md`](docs/how-it-works.md).

## Which cars this works on

This only **switches on wireless CarPlay that Mazda already built into the
firmware and left disabled**. That code (`/jci/sm/sm_WCP.conf`) exists only on
the newer **Mazda Connect (CMU150)** generation, so that is the only generation
this applies to.

| Head unit | Example cars | Firmware | Works? |
| --- | --- | --- | --- |
| **New Mazda Connect (CMU150)** | Mazda3 / CX-30 (2019+ new gen), **CX-5 2023+**, CX-60 / CX-90 | **v74** (74.00.xxx) | ✅ Yes — the target of this project |
| **Old Mazda Connect (CMU1)** | CX-5 2014–2021, older Mazda 3 / 6, CX-8 | v56 / v59 / v70 | ❌ No — the firmware has no wireless CarPlay to unlock |

**Don't judge by model year — check the unit itself:**

- Firmware (Settings → About / System) starts with **`74.`** → new generation.
- Or just run the installer: it checks for `/jci/sm/sm_WCP.conf` and stops safely
  if your unit doesn't have it.

Swapping the wired-CarPlay USB hub does **not** add wireless — wireless needs the
firmware's own support, which only the new generation has. Exact model/year
boundaries vary by market, so always verify by firmware + `sm_WCP.conf`, not by year.

## What you need

- A Mazda Connect unit on v74 firmware that has `/jci/sm/sm_WCP.conf`
  (tested: 74.00.331; 74.00.333 has identical files — the script checks this for you)
- A USB stick formatted **FAT32** (Windows: use Rufus → "Large FAT32" for sticks over 32 GB)
- A **USB keyboard** (a USB mouse helps if the touchscreen doesn't respond in the diagnostic menu)
- The root kit **[mzd-evo/mzd-connect-1-root](https://github.com/mzd-evo/mzd-connect-1-root)**
  (green **Code** button → **Download ZIP**). It's a separate project with no
  license, so it isn't bundled here — its `css`, `js`, `mp3` and `dev.html` go
  on the stick next to this kit.
- An iPhone

## Install

Step by step: **[INSTALL.md](INSTALL.md)** (English) · **[INSTALL.vi.md](INSTALL.vi.md)** (Tiếng Việt).

**The USB stick needs both downloads** — this kit and the root kit — all at
the top level of the stick. INSTALL.md step 1 shows the exact layout, and how
to do it on a computer without internet.

The short version, at the head unit's root terminal:

```sh
sh /tmp/mnt/sda1/cmu-collect.sh --full-backup           # 1. full backup of /jci to the stick
sh /tmp/mnt/sda1/wcp-enable.sh /tmp/mnt/sda1            # 2. dry run - shows the plan, changes nothing
sh /tmp/mnt/sda1/wcp-enable.sh /tmp/mnt/sda1 --yes      # 3. enable ONE trial boot
reboot                                                   # 4. boots wireless; pair the iPhone
reboot                                                   # 5. back to wired by itself (safety net check)
sh /tmp/mnt/sda1/wcp-enable.sh /tmp/mnt/sda1 --yes --permanent   # 6. keep it
reboot
```

### Already rooted with USB autorun? Touch menu, no typing

If the head unit is already rooted and runs scripts from USB (the same way as
FMOnOff / KhoangCachHUD), use `mzd-wireless-carplay-<version>-usb-autorun.zip`
instead: extract it to the root of a FAT32 stick, insert it, and pick from the
on-screen menu (status, then **CAI DAT** = install, **GO BO** = rollback,
**HUY** = cancel; then **CHAY THU** = trial, **VINH VIEN** = permanent). It runs
the same installer with the same trial safety net. It does not root the unit.
No menu? From a root terminal: `sh /tmp/mnt/sda1/run.sh`. Use a stick of its
own: its `tweaks.sh` / `dataRetrieval_config.txt` share names with other kits.
Guide: `tools/autorun/HUONG-DAN.txt`.

## Undo

```sh
sh /tmp/mnt/sda1/wcp-rollback.sh
```

Removes the trial marker and restores the original files from the backup, then
reboots wired. Run it **before any dealer software update**.

If a trial boot ever leaves the screen black: force a real reboot (engine off,
lock, wait ~10 minutes, start). The trial expires by itself and the next boot is
wired — no terminal needed.

## What's in the kit

| File | What it does |
| --- | --- |
| `wcp-enable.sh` | Guarded installer. Dry-run unless `--yes`. Backs up, disables the reboot-loop trigger, installs the gate, verifies it, arms the trial. Re-run with `--permanent` to keep it. |
| `wcp-gate.sh` | The replacement `get_board_type.sh` — silent, self-expiring, falls back to the real pin check. |
| `wcp-rollback.sh` | Full undo. |
| `cmu-collect.sh` | Read-only backup + diagnostics (`--full-backup` copies all of `/jci` to the stick). |
| `IN-CAR-STEPS.txt` | The in-car checklist. |

Build the release zips yourself with `sh tools/build-kit.sh` (terminal kit + USB-autorun kit).

## Known limitations

- **Wi-Fi runs on 2.4 GHz.** On the tested unit the Wi-Fi chip (TI WL128x) has
  5 GHz disabled in its calibration, so Mazda's software opens its CarPlay
  network on 2.4 GHz channel 6 by itself. It works; heavy 2.4 GHz interference
  could affect it more than a 5 GHz factory unit.
- **Android Auto** is untested in wireless mode (the wireless config changes its
  arguments).
- **Firmware updates** wipe the mod: the gate is removed and the unit is
  un-rooted. Roll back before an update; after it, re-root and install again.
  Your backup in `/data_persist` survives. Details: [`docs/firmware.md`](docs/firmware.md).
- The debug terminal keyboard on this unit cannot type `_` or `|`, and `Ctrl+C`
  does not stop a running command. The commands in this project avoid both.

## Credits

- Root access: [mzd-evo/mzd-connect-1-root](https://github.com/mzd-evo/mzd-connect-1-root).
- Trademark notice: [CREDITS.md](CREDITS.md).
- Everything else: Đăng Khoa ([@dangkhoa116](https://github.com/dangkhoa116)). MIT licensed.
