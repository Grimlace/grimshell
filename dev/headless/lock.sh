# Lock screen: lock, wrong password (shake + message), right one ("test" in the
# harness's fake PAM service), unlock animation back to the desktop.
ipc wallpaper set ~/Pictures/Wallpapers/howl.jpg
wait_s 1
ipc lock lock
wait_s 0.2
shot lock-entering
wait_s 1.2
shot lock
text nope
key Return
wait_s 0.8
shot lock-wrong
cursor 1555 860
click
wait_s 0.4
shot lock-armed
text test
key Return
wait_s 0.35
shot lock-leaving
wait_s 1.2
shot lock-unlocked
