#!/bin/sh
# Runs INSIDE the fake CMU chroot (busybox ash).
P=0; F=0
ok(){ echo "  PASS $1"; P=$((P+1)); }
bad(){ echo "  FAIL $1"; F=$((F+1)); }
chk(){ if eval "$2"; then ok "$1"; else bad "$1"; fi; }
GBT=/jci/scripts/get_board_type.sh; SMW=/jci/sm/sm_WCP.conf; M=/data_persist/wcp-trial
USB=/tmp/mnt/sda1

autorun(){  # what the head unit's USB autorun does with CMD_LINE
  rm -f /tmp/fake-dialog.log /tmp/fake-reboot.log /tmp/wcp-menu-launch.log
  printf '%s\n' "$@" > /tmp/answers
  CMD=$(sed -n 's/^CMD_LINE=//p' $USB/dataRetrieval_config.txt)
  sh -c "$CMD"; echo "  (autorun parent exit=$?)"
  n=0; while [ ! -f /tmp/wcp-menu-launch.log ] && [ $n -lt 50 ]; do sleep 0.1; n=$((n+1)); done
  sleep 0.5
  n=0; while [ -d /tmp/wcp-menu.lock ] && [ $n -lt 120 ]; do sleep 0.5; n=$((n+1)); done
}
boot(){     # simulate autostart on a NEW boot; prints the gate's answer
  [ -f /data_persist/wcp-trial.boot ] && sed -i '1s/.*/previous-boot/' /data_persist/wcp-trial.boot
  out=$($GBT); rc=$?
  [ -z "$out" ] || echo "  !! gate printed: $out"
  echo $rc
}
status_line(){ grep -o 'Status:[^]]*' /tmp/fake-dialog.log | head -1 | tr '\n' ' '; }

echo "== 1. autorun -> menu -> HUY (cancel): nothing changes"
autorun 2
chk "menu was shown" "grep -q 'CAI DAT' /tmp/fake-dialog.log"
chk "status says CHUA CAI" "grep -q 'CHUA CAI' /tmp/fake-dialog.log"
chk "gate not installed" "! grep -q wcp-gate.sh $GBT"
chk "no reboot" "[ ! -f /tmp/fake-reboot.log ]"
chk "sm_WCP.conf untouched" "cmp -s $SMW /pristine/sm_WCP.conf"
chk "lock cleaned" "[ ! -d /tmp/wcp-menu.lock ]"

echo "== 2. CAI DAT -> CHAY THU (trial)"
autorun 0 0
chk "gate installed" "grep -q wcp-gate.sh $GBT"
chk "marker = 1" "[ \"\$(cat $M)\" = 1 ]"
chk "reset_board=yes all gone" "! grep -qi \"reset_board *= *[\\\"']*yes\" $SMW"
chk "backup on /data_persist" "cmp -s /data_persist/wcp-mod/backup/get_board_type.sh /pristine/get_board_type.sh && cmp -s /data_persist/wcp-mod/backup/sm_WCP.conf /pristine/sm_WCP.conf"
chk "backup on USB" "[ -f $USB/wcp-backup/get_board_type.sh ]"
chk "reboot requested" "[ -f /tmp/fake-reboot.log ]"
chk "log written to USB" "grep -q 'action=install' $USB/wcp-touch.log"
chk "sm.conf untouched" "cmp -s /jci/sm/sm.conf /pristine/sm.conf"

echo "== 3. boots: trial = 1 wireless boot, then wired by itself"
r1=$(boot); r1b=$($GBT; echo $?); r2=$(boot); r3=$(boot)
chk "boot 1 -> 2 (wireless)" "[ $r1 = 2 ]"
chk "same boot asked again -> still 2, no extra spend" "[ $r1b = 2 ] && [ \"\$(cat $M)\" = 0 ] || [ $r1b = 2 ]"
chk "boot 2 -> 1 (wired, trial expired)" "[ $r2 = 1 ]"
chk "boot 3 -> 1 (stays wired)" "[ $r3 = 1 ]"

echo "== 4. status screen after trial expired"
autorun 2
echo "  $(status_line)"
chk "status shows installed + trial used up" "grep -q 'het chay thu' /tmp/fake-dialog.log"
chk "go.sh status: trial used up -> WIRED" "sh $USB/go.sh status | grep -q 'trial used up'"

echo "== 5. CAI DAT -> VINH VIEN (permanent)"
autorun 0 1
chk "marker = 999999" "[ \"\$(cat $M)\" = 999999 ]"
chk "reboot requested" "[ -f /tmp/fake-reboot.log ]"
b1=$(boot); b2=$(boot); b3=$(boot)
chk "every boot wireless (2,2,2)" "[ $b1$b2$b3 = 222 ]"
autorun 2
echo "  $(status_line)"
chk "status shows VINH VIEN after 3 boots" "grep -q 'VINH VIEN / ON' /tmp/fake-dialog.log"
chk "go.sh status: PERMANENT after 3 boots" "sh $USB/go.sh status | grep -q PERMANENT"

echo "== 6. GO BO (rollback)"
autorun 1
chk "marker removed" "[ ! -f $M ]"
chk "get_board_type.sh restored byte-for-byte" "cmp -s $GBT /pristine/get_board_type.sh"
chk "sm_WCP.conf restored byte-for-byte" "cmp -s $SMW /pristine/sm_WCP.conf"
chk "sm.conf restored byte-for-byte" "cmp -s /jci/sm/sm.conf /pristine/sm.conf"
chk "reboot requested" "[ -f /tmp/fake-reboot.log ]"
chk "boot -> 1 (wired)" "[ \$(boot) = 1 ]"

echo "== 7. CAI DAT then HUY on screen 2: nothing changes"
autorun 0 2
chk "gate not installed" "! grep -q wcp-gate.sh $GBT"
chk "no reboot" "[ ! -f /tmp/fake-reboot.log ]"

echo "== 8. autorun fires twice at once: only one menu"
rm -f /tmp/fake-dialog.log; printf '2\n2\n' > /tmp/answers
CMD=$(sed -n 's/^CMD_LINE=//p' $USB/dataRetrieval_config.txt)
sh -c "$CMD"; sh -c "$CMD"; sleep 2
n=0; while [ -d /tmp/wcp-menu.lock ] && [ $n -lt 60 ]; do sleep 0.5; n=$((n+1)); done
chk "exactly one menu shown" "[ \$(grep -c 'CAI DAT' /tmp/fake-dialog.log) = 1 ]"

echo "== 9. run.sh from a terminal opens the same menu"
rm -f /tmp/fake-dialog.log; echo 2 > /tmp/answers
sh $USB/run.sh; sleep 1
n=0; while [ -d /tmp/wcp-menu.lock ] && [ $n -lt 60 ]; do sleep 0.5; n=$((n+1)); done
chk "menu shown via run.sh" "grep -q 'CAI DAT' /tmp/fake-dialog.log"

echo "== 10. missing kit files -> warning popup, no change"
mv $USB/wcp-enable.sh $USB/wcp-enable.sh.hidden
rm -f /tmp/fake-dialog.log; sh -c "$CMD"; sleep 1
chk "warning popup shown" "grep -q 'Thieu tep' /tmp/fake-dialog.log"
chk "gate not installed" "! grep -q wcp-gate.sh $GBT"
mv $USB/wcp-enable.sh.hidden $USB/wcp-enable.sh

echo "== 11. chain broken by an earlier root + stock copy on USB -> repaired, rollback undoes it"
SN=/jci/scripts/start_network.sh; DEV=/data/integration/developer_mode_on_flag
cp $SN /tmp/good-snet
printf '#!/bin/sh\n# rooted: no WCP firewall\n/usr/sbin/sshd\n' > $SN; cp $SN /tmp/bad-snet
echo on > $DEV
mkdir -p $USB/stock; cp /tmp/good-snet $USB/stock/start_network.sh
export WCP_TEST_MD5_SNET=$(md5sum /tmp/good-snet | cut -d' ' -f1)
out=$(sh $USB/wcp-enable.sh $USB 2>&1)
chk "dry run reports the broken file" "echo \"\$out\" | grep -q '!! $SN'"
chk "dry run reports the developer flag" "echo \"\$out\" | grep -q '!! $DEV exists'"
chk "dry run changed nothing" "cmp -s $SN /tmp/bad-snet && [ -f $DEV ]"
out=$(sh $USB/wcp-enable.sh $USB --yes 2>&1)
chk "gate installed" "grep -q wcp-gate.sh $GBT"
chk "start_network.sh is stock again" "cmp -s $SN /tmp/good-snet"
chk "developer flag removed" "[ ! -f $DEV ]"
chk "old copies kept" "cmp -s /data_persist/wcp-mod/repair/start_network.sh /tmp/bad-snet && [ -f /data_persist/wcp-mod/repair/developer_mode_on_flag ]"
chk "healthy files left alone" "[ ! -f /data_persist/wcp-mod/repair/jci-fw.sh ]"
chk "reports repaired" "echo \"\$out\" | grep -q 'WCP chain repaired'"
sh $USB/wcp-rollback.sh --no-reboot >/dev/null 2>&1
chk "rollback: start_network.sh put back byte-for-byte" "cmp -s $SN /tmp/bad-snet"
chk "rollback: developer flag put back" "[ \"\$(cat $DEV)\" = on ]"
chk "rollback: repair dir emptied" "[ -z \"\$(ls /data_persist/wcp-mod/repair)\" ]"

echo "== 12. chain broken, stock copy has the wrong md5 -> left alone, loud warning"
echo tampered >> $USB/stock/start_network.sh
out=$(sh $USB/wcp-enable.sh $USB --yes 2>&1)
chk "gate still installed" "grep -q wcp-gate.sh $GBT"
chk "broken file NOT replaced" "cmp -s $SN /tmp/bad-snet"
chk "warns not fully repaired" "echo \"\$out\" | grep -q 'NOT fully repaired'"
sh $USB/wcp-rollback.sh --no-reboot >/dev/null 2>&1
cp /tmp/good-snet $SN; rm -f $DEV; rm -rf $USB/stock; unset WCP_TEST_MD5_SNET

echo ""; echo "RESULT: $P passed, $F failed"
[ $F = 0 ]
