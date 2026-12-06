# Notifications: popups (normal, with actions, critical), center, DND, clear.
spawn notify-send -a Firefox -i firefox "Download finished" "report-2026.pdf · 2.4 MB"
wait_s 0.4
spawn notify-send -a Discord -A reply=Reply -A mute=Mute "Alex" "are we still on for tonight? <b>bring</b> the cables"
wait_s 0.4
spawn notify-send -u critical -a Battery "Battery low" "5% remaining — plug in now"
wait_s 1
shot notif-popups
ipc notifications toggle
wait_s 1
shot notif-center
ipc notifications toggle
ipc notifications dnd on
spawn notify-send -a Discord "Sam" "this should not pop up"
wait_s 1
shot notif-dnd
ipc notifications toggle
wait_s 1
shot notif-center-dnd
ipc notifications clear
wait_s 0.8
shot notif-cleared
