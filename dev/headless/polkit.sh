# polkit dialog with a made-up request (GRIMSHELL_POLKIT_PREVIEW=1, no real agent)
ipc wallpaper set ~/Pictures/Wallpapers/howl.jpg
wait_s 2
shot polkit
text wrong
key Return
wait_s 0.6
shot polkit-wrong
key Escape
wait_s 0.6
shot polkit-gone
