# Tray menus in grimshell's style: fake tray app, right click, submenu, keys.
trayapp
wait_s 3
cursor 1358 16
click right
wait_s 0.15
shot tray-anim
wait_s 0.8
cursor 1360 209
wait_s 0.3
shot tray-menu
click
wait_s 0.6
shot tray-submenu
key Left
wait_s 0.4
key Down Down
wait_s 0.3
shot tray-keys
key Escape
wait_s 0.5
cursor 1358 16
click right
wait_s 0.8
cursor 1360 76
click
wait_s 0.8
shot tray-after
