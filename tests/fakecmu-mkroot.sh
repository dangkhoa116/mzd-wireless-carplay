#!/bin/sh
# Build a disposable fake CMU root (busybox ash) with the kit on /tmp/mnt/sda1.
set -e
R=$1; KIT=$2; BB=${3:-/usr/bin/busybox}
mkdir -p $R/bin $R/sbin $R/usr/bin $R/usr/sbin $R/proc $R/tmp/mnt/sda1 $R/data_persist \
         $R/jci/tools $R/jci/scripts $R/jci/sm $R/dev $R/etc
cp $BB $R/bin/busybox; for l in $(ldd $BB | grep -o "/[^ ]*"); do mkdir -p $R$(dirname $l); cp -L $l $R$l; done
for a in $($BB --list); do
  case "$a" in mount|reboot|poweroff|halt|dbus-send) continue;; esac
  [ -e $R/bin/$a ] || ln -s busybox $R/bin/$a
done
echo 'root:x:0:0:root:/root:/bin/sh' > $R/etc/passwd
ln -s tmp/mnt $R/mnt
# fake privileged commands: log only
cat > $R/bin/mount <<'M'
#!/bin/sh
echo "mount $*" >> /tmp/fake-mount.log
exit 0
M
cat > $R/sbin/reboot <<'M'
#!/bin/sh
echo "REBOOT requested" >> /tmp/fake-reboot.log
exit 0
M
# fake jci-dialog: logs the dialog, answers from /tmp/answers (one code per line)
cat > $R/jci/tools/jci-dialog <<'M'
#!/bin/sh
printf 'DIALOG:' >> /tmp/fake-dialog.log
for x in "$@"; do printf ' [%s]' "$x" >> /tmp/fake-dialog.log; done; echo >> /tmp/fake-dialog.log
case " $* " in *" --info "*) exit 0;; esac
a=$(sed -n 1p /tmp/answers 2>/dev/null); sed -i 1d /tmp/answers 2>/dev/null
exit ${a:-2}
M
# stock-like board detection: wired unit (pins absent -> 1)
cat > $R/jci/scripts/get_board_type.sh <<'M'
#!/bin/sh
DI_TP1056=/sys/class/gpio/DI_TP1056/value
[ -e "$DI_TP1056" ] && exit 2
exit 1
M
for f in sm.conf sm_WCP.conf; do
cat > $R/jci/sm/$f <<M
<?xml version="1.0"?>
<!-- synthetic $f for tests -->
<services>
        <service type="process" name="jciMMUI" path="/jci/mmui/mmui" autorun="yes" reset_board="yes" args="$([ $f = sm_WCP.conf ] && echo wcp)"/>
        <service type="process" name="bdsconfig" path="/jci/bds/bds" autorun="yes" reset_board = "yes" args=""/>
        <service type="process" name="wifi" path="/jci/scripts/start_wifi.sh" autorun="yes" reset_board='yes' args=""/>
        <service type="process" name="usbm" path="/jci/usbm/usbm" autorun="yes" reset_board="no" args=""/>
</services>
M
done
# synthetic, healthy WCP chain (the strings wcp-enable.sh checks for)
mkdir -p $R/data/integration
printf '#!/bin/sh\n# synthetic start_network.sh\n[ "$1" = UCP ] && /jci/scripts/jci-fw.sh start || /jci/scripts/jci-fw.sh start WCP\n' > $R/jci/scripts/start_network.sh
cat > $R/jci/scripts/jci-fw.sh <<'M'
#!/bin/sh
# synthetic jci-fw.sh (same shape as stock: wcp_packets, 5353, wcpset, 36000 line)
IPTABLES=/usr/sbin/iptables
if [ "WCP" = "$1" ]; then
    $IPTABLES -N wcp_packets
    $IPTABLES -A wcp_packets -p udp -i wlan0 --dport 5353 -j ACCEPT
fi
    $IPTABLES -A INPUT -p tcp --dport 36000 -m state --state NEW,ESTABLISHED -j ACCEPT
wcpset() { $IPTABLES -I INPUT 3 -i wlan0 -s 192.168.100.0/24 -j wcp_packets; }
M
printf '#!/bin/sh\n# synthetic autostart\n$(/jci/scripts/get_board_type.sh) ; [ $? = 2 ] && echo sm_WCP.conf\n' > $R/usr/bin/autostart
chmod 755 $R/jci/scripts/start_network.sh $R/jci/scripts/jci-fw.sh $R/usr/bin/autostart
echo 'JCI_SW_VER="74.00.331 4A N"' > $R/jci/version.ini
chmod 755 $R/bin/mount $R/sbin/reboot $R/jci/tools/jci-dialog $R/jci/scripts/get_board_type.sh
cp -r $KIT/. $R/tmp/mnt/sda1/
# pristine copies for byte-compare after rollback
mkdir -p $R/../pristine; cp $R/jci/sm/*.conf $R/jci/scripts/get_board_type.sh $R/../pristine/
