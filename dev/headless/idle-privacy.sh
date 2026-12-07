# privacy dot (an app recording the mic), keyboard layout item, idle lock,
# control center power profile tile, settings power page
ipc wallpaper set ~/Pictures/Wallpapers/howl.jpg
spawn pw-record -P '{ application.name = "Discord" }' /dev/null
wait_s 2
cursor 872 17
wait_s 1.2
shot privacy
cursor 1345 17
click
wait_s 0.8
shot keyboard-next
ipc shell open controlcenter
wait_s 1.2
shot cc
ipc shell close
ipc settings open power
wait_s 1.5
shot set-power
ipc settings close
ipc idle get
cursor 900 400
wait_s 12
shot idle-locked
ipc lock isLocked
