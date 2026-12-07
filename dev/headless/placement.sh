# Notification center: drop-down from the bell, centred + larger from IPC;
# centred power menu larger; control center first open slides from the right.
spawn notify-send -a Firefox -i firefox "Download finished" "report-2026.pdf · 2.4 MB"
wait_s 0.4
spawn notify-send -a Discord "Alex" "are we still on for tonight?"
wait_s 6
shot bar
cursor 1545 16
click
wait_s 0.15
shot notif-drop-anim
wait_s 0.8
shot notif-drop
key Escape
wait_s 0.6
ipc shell toggle notifications
wait_s 0.8
shot notif-center
key Escape
wait_s 0.6
ipc shell toggle powermenu
wait_s 0.8
shot power-center
key Escape
wait_s 0.6
ipc shell toggle controlcenter
wait_s 0.08
shot cc-first-anim
wait_s 0.8
shot cc
