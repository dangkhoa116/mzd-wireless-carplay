# Install guide

Plan on two short sessions in the car: one to back up and try, one to make it
permanent (you can do both in one sitting). Park, engine running. **Never do
this while driving.**

## 1. Prepare the USB stick (at home)

You need **two downloads**, and both go on the stick:

| Download | From | Why |
| --- | --- | --- |
| This kit | `mzd-wireless-carplay-v1.0.2.zip` on the [Releases](https://github.com/dangkhoa116/mzd-wireless-carplay/releases) page | the scripts that switch on wireless CarPlay |
| The root kit | [mzd-evo/mzd-connect-1-root](https://github.com/mzd-evo/mzd-connect-1-root) → green **Code** button → **Download ZIP** | the MP3s that open the root terminal in the car |

The root kit is a separate project with no license, so it can't be bundled
here — download it from its own page.

**No internet on the computer you'll use?** Download both ZIPs on any other
computer or phone first, and copy them over. Nothing needs internet after
this step — the car never goes online.

### Steps

1. **Format the stick FAT32.** Windows won't offer FAT32 above 32 GB — use
   [Rufus](https://rufus.ie): Boot selection **Non bootable**, File system
   **Large FAT32**, then **START**. Afterwards delete the `autorun.inf` and
   `autorun.ico` Rufus leaves on the stick.
2. **Unzip this kit** and copy its files to the **root** of the stick.
3. **Unzip the root kit.** It unzips to a folder called
   `mzd-connect-1-root-main`. Open that folder and copy `css`, `js`, `mp3`
   and `dev.html` to the **root** of the stick — not the folder itself.
4. **Check the layout.** The stick must look like this, with nothing inside
   an extra folder:

   ```
   USB stick (for example D:\)
   ├── css\                ← root kit
   ├── js\                 ← root kit (js\run.js)
   ├── mp3\                ← root kit (a.mp3 ... d.mp3)
   ├── dev.html            ← root kit
   ├── wcp-enable.sh       ← this kit
   ├── wcp-gate.sh
   ├── wcp-rollback.sh
   ├── cmu-collect.sh
   ├── IN-CAR-STEPS.txt
   ├── INSTALL.txt
   ├── INSTALL-VI.txt
   ├── CREDITS.txt
   └── DISCLAIMER.txt
   ```

   Why it matters: the root kit's MP3s load `js/run.js` from a fixed path at
   the top of the stick, and the commands in this guide expect the scripts
   there too.
5. **Don't open and save the `.sh` files in Notepad** — Windows line endings
   break them (the installer refuses a damaged file).
6. **Eject safely** before unplugging.

The two most common mistakes, and what the car shows:

- Only this kit on the stick → **"No Playable Files"**
- Files left inside `mzd-connect-1-root-main\` or `mzd-wireless-carplay-v1.0.2\`
  → music plays but no **^** menu, or `can't open` in the terminal

## 2. Get a root terminal (in the car)

1. Stick in one USB port, keyboard in the other. **No hub.** Don't plug the
   iPhone in by cable.
2. Select the USB stick as the audio source and play the tracks. A small **^**
   menu appears. Tap **Open terminal** and wait ~20 s. Don't tap
   "Set UI region: EU".
3. At the `/ #` prompt:
   ```sh
   id              # must show uid=0
   ls /tmp/mnt     # your stick: sda1 (use sdb1 below if that's what you see)
   ```

Terminal quirks on this unit: the keyboard can't type `_` or `|`, and `Ctrl+C`
doesn't stop a running command — let it finish. Nothing below needs those keys.

## 3. Back up (read-only)

```sh
sh /tmp/mnt/sda1/cmu-collect.sh --full-backup
```

Takes several minutes. It must report **"verified: archive lists cleanly"** and
**`get_board_type.sh exit code: 1`**. Keep the `cmu-collect-…` folder it creates
somewhere safe — it's a full copy of `/jci`.

## 4. Learn how to force a reboot

While the screen still works, find out how to make the unit reboot without the
terminal — this is your recovery if a trial boot ends on a black screen.
Engine off, open and close the door, lock, wait ~10 minutes, start: you should
see the Mazda logo.

## 5. Enable one trial boot

```sh
sh /tmp/mnt/sda1/wcp-enable.sh /tmp/mnt/sda1          # dry run: read the PLAN
sh /tmp/mnt/sda1/wcp-enable.sh /tmp/mnt/sda1 --yes    # do it
```

It must end with **DONE** and **Trial boots armed: 1**. If you see `!!`
anywhere, stop and don't reboot.

```sh
sync
reboot
```

## 6. Try wireless CarPlay

Give the first boot up to 5 minutes. Then on the iPhone:

- Settings → General → CarPlay → forget this car
- Settings → Bluetooth → forget this car
- Pair Bluetooth again from the car
- Accept **"Use Wireless CarPlay?"**

Check music, phone calls and navigation while you're there.

## 7. Check the safety net

```sh
reboot
```

The trial was used up, so this boot must come back **wired**. Plug in the iPhone
and confirm wired CarPlay works. This proves the automatic undo works on your car.

## 8. Make it permanent

Open the terminal again (step 2), then:

```sh
sh /tmp/mnt/sda1/wcp-enable.sh /tmp/mnt/sda1 --yes --permanent
sync
reboot
```

The installer sees the gate is already installed and only resets the count. Every
boot is wireless from now on.

## Undo

```sh
sh /tmp/mnt/sda1/wcp-rollback.sh
```

Do this before any dealer software update. Keep the USB stick and the
`cmu-collect-…` backup.

An update removes the mod and un-roots the unit. To get wireless CarPlay back
afterwards, root it again and repeat this guide from step 2. 74.00.333 works the
same as 74.00.331 — see [`docs/firmware.md`](docs/firmware.md).

## If something goes wrong

| Symptom | What to do |
| --- | --- |
| "No Playable Files" on the USB source | The root kit is missing: copy `css`, `js`, `mp3` and `dev.html` from mzd-connect-1-root to the root of the stick. |
| USB plays but no **^** menu appears | The root kit is in a subfolder - move `css`, `js`, `mp3`, `dev.html` to the root. |
| Black screen after the trial reboot | Wait 5 min, then force a real reboot (step 4). Next boot is wired. |
| "Unable to Pair Device" / "Invalid Code Entry" after a dealer update | The update erased the car's Bluetooth pairings, but the iPhone still remembers the car. On the iPhone: Settings → Bluetooth → ⓘ → Forget This Device, and Settings → General → CarPlay → the car → Forget This Car. Delete the iPhone on the car too, then pair again and confirm the 6-digit code on both screens. |
| `No writable USB directory found` | `mount -o remount,rw /tmp/mnt/sda1`, then run it again with the path. |
| `can't open '/tmp/mnt/sda1wcp-enable.sh'` | A `/` is missing after `sda1`. |
| `can't open '/tmp/mnt/sda1/...'` | Your stick is not `sda1`. Run `ls /tmp/mnt` and use the `sdb1` (or other `sd…1`) it shows, in both places of the command. `sd_nav` is the navigation map card, not your stick. |
| `get_board_type.sh currently returns: 2` | Your unit is already wireless hardware — nothing to do. |
| Installer prints `!!` | It has already reverted what it changed. Don't reboot; read the message. |

---

mzd-wireless-carplay v1.0.2 · © 2026 Đăng Khoa ([@dangkhoa116](https://github.com/dangkhoa116)) · MIT License · https://github.com/dangkhoa116/mzd-wireless-carplay
