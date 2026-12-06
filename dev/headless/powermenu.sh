# Power menu: drop-down from the bar button, centred from IPC, single-key action.
# GRIMSHELL_DRYRUN (set by run.sh) makes actions only log "[powermenu] dry run".
cursor 1577 16
click
wait_s 0.15
shot power-dropdown-anim
wait_s 0.8
cursor 1500 160
wait_s 0.3
shot power-dropdown
key Escape
wait_s 0.6
ipc shell toggle powermenu
wait_s 0.8
shot power-center
key Down
key Down
wait_s 0.3
shot power-center-nav
key s
wait_s 0.8
shot power-after
