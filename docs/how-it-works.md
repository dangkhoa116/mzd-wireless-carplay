# How it works

## 1. Mazda already built wireless CarPlay into this firmware

The v74 firmware for the Mazda Connect CMU carries two service-manager configs:

- `/jci/sm/sm.conf` — what wired-only units run
- `/jci/sm/sm_WCP.conf` — what factory wireless-CarPlay ("WCP") units run

They start the **same programs**. The wireless config only changes arguments:

| Service | Wired (`sm.conf`) | Wireless (`sm_WCP.conf`) |
| --- | --- | --- |
| `jciCARPLAY`, `jciUSBMGR`, `jciBCA`, `blm_nms_svc`, `jcinavi` | — | `args="wcp"` |
| `jciMMUI` (the screen) | `mouse=…, keyboard=…, display=…` | same `+ , wcp` |
| `bds` (Bluetooth) | `-interface dbus` | `+ -wcp` |
| `start_network` | `args="UCP"` | `args=""` → starts the WCP firewall chain on `wlan0` |
| `start_wifi` | `args="UCP"` | `args=""` |
| `jciAAPA` (Android Auto) | — | `args="new_hw"` |
| `jciLDS` (location) | — | `GPS=UBLOX` |

The firmware also carries the wireless CarPlay UI strings, a firewall chain for
the wireless CarPlay ports (`jci-fw.sh start WCP`: 5000, 7000, 5353 on `wlan0`),
and `hostapd` for running an access point.

## 2. One script decides which config runs

`/usr/bin/autostart` (74.00.331; byte-identical in 74.00.333 — see [`firmware.md`](firmware.md)):

```sh
$(/jci/scripts/get_board_type.sh)
if [ $? = '2' ] ; then
    taskset 0x02 /jci/sm/sm -f $SMCFG_WCPMODE -e /tmp/smevents.txt &   # sm_WCP.conf
else
    taskset 0x02 /jci/sm/sm -f $SMCFG_NORMALMODE -e /tmp/smevents.txt & # sm.conf
fi
```

It calls the script **twice** per boot (the first call only creates or removes
`/data_persist/ublox.txt`). Nothing else in `/jci` references `sm_WCP.conf`.

`get_board_type.sh` itself is a hardware check:

```sh
ret=1
DI_TP1056=/sys/class/gpio/DI_TP1056/value
DI_TP1029=/sys/class/gpio/DI_TP1029/value
# ... read both, retry 3 times ...
if [ $value1 = '1' ] || [ $value2 = '1' ]; then
    ret=2                # For WCP, New Hadware.
fi
exit $ret
```

On a wired-only unit both pins read 0, so it exits 1.

## 3. The gate

`wcp-gate.sh` replaces `get_board_type.sh`. Its rules, in order of importance:

1. **Never print anything.** `autostart` calls it inside `$( )`, so any output
   would be *executed as a command, as root, at boot*, and `$?` would belong to
   that command instead. The installer verifies zero bytes of output.
2. **Self-expire.** `/data_persist/wcp-trial` holds a count of trial boots. Each
   wireless boot spends one; at zero the gate gives the stock answer. If a
   wireless boot ever left the screen dead, the next reboot is wired again — no
   terminal needed (the debug terminal itself runs inside the screen software).
3. **Fail closed.** A trial boot is granted only after the new count has been
   written *and read back*, and only when the kernel boot id is readable. If
   `/data_persist` isn't writable, the answer is the stock one.
4. **Same answer all boot.** The decision is cached in
   `/data_persist/wcp-trial.boot`, keyed on `/proc/sys/kernel/random/boot_id`,
   so both `autostart` calls and anything else that asks (e.g. `vim_app`) agree.
5. **Fall through to the real pin check**, so removing the marker restores true
   stock behaviour.

`--permanent` sets the count to 999999.

## 4. The installer's safety steps

`wcp-enable.sh --yes`:

1. refuses unless the stock script returns 1 (a wired unit) and `sm_WCP.conf` exists
2. backs up `get_board_type.sh`, `sm.conf`, `sm_WCP.conf` to `/data_persist/wcp-mod/backup`
   and the USB stick — **never overwriting an existing backup**
3. sets every `reset_board="yes"` in `sm_WCP.conf` to `"no"` and verifies none remain.
   With `reset_board="yes"`, a service that fails makes the unit reboot — a
   reboot loop. With it off, a failing service just stays down.
4. installs the gate, then runs it once to prove: exit code 2 **and** empty stdout
5. arms the trial count, restores this boot's cached answer (so nothing before
   the reboot can spend the trial), remounts `/` read-only

Running it again when the gate is already installed is a "re-arm": no board
check, no new backup, just the new count. That's how `--permanent` is applied.

## 5. What a wireless boot actually does (measured on the tested unit)

Captured during the trial boot with `cmu-collect.sh` (Stage 4, `14-live.txt`):

- The service manager runs `/jci/sm/sm -f /jci/sm/sm_WCP.conf`. Every service
  reaches `STARTED`, none fails — including navigation (`jciLDS`, `jcinavi`)
  and the Bluetooth stack (`bds -wcp`, `jciBTHF`, `jciBTMUSIC`).
- `jciCARPLAY ... -a wcp`, `carplayd`, `mdnsd` and `blm_nms_svc ... -a wcp` run.
- Mazda's network manager switches `wlan0` from client to **access point**:
  `hostapd` with a generated `/tmp/hostapd-wlan0.conf` — WPA2 (CCMP),
  **`hw_mode=g`, `channel=6`** (2.4 GHz), 802.11n HT20 — and `udhcpd` handing
  out `192.168.100.100-199`, with the unit at `192.168.100.1`.
- The iPhone joins that network (it appears in the DHCP leases) and the
  CarPlay stream flows over it.
- The `wcp_packets` firewall chain is active for `192.168.100.0/24`
  (ports 5353, 5000, 7000, 32768-61000).
- The Apple authentication chip is exercised over I2C (`i2css ... mfid` in the
  kernel log) — the unit has the MFi hardware wireless CarPlay needs.

In short: nothing had to be added. The stock firmware picks a 2.4 GHz channel by
itself when 5 GHz isn't available.

## 6. Hardware notes from the tested unit

- **Wi-Fi/Bluetooth:** TI WiLink 7 (WL128x), `wl12xx` driver, firmware 7.3.10.
  Supports AP mode. `iw list` shows the 5 GHz band registered with **no channels**
  — 5 GHz is disabled in the chip's calibration (NVS). Mazda's wireless CarPlay
  software works over 2.4 GHz anyway.
- **Other board-type checks:** outside the gate, only `vim_app` /
  `libjcivim_api.so` mention the pins, and `vim_app` calls `get_board_type`
  itself — so it gets the gate's answer. No CarPlay, Bluetooth, USB, network or
  screen program reads the pins directly.
- **Persistent storage:** `/data_persist` → `/tmp/mnt/data_persist`, mounted
  before `autostart` runs (autostart itself reads `testmode.conf` there first).
- **USB sticks** are mounted read-only by the unit; the scripts remount the
  stick (only the stick) read-write.

---

mzd-wireless-carplay v1.0.2 · © 2026 Đăng Khoa ([@dangkhoa116](https://github.com/dangkhoa116)) · MIT License · https://github.com/dangkhoa116/mzd-wireless-carplay
