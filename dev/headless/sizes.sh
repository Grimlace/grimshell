# Settings window wide (two columns) and control center sizes / no divider.
ipc settings open style
wait_s 2
niri_action fullscreen-window
wait_s 1.5
shot set-wide
ipc settings open controlcenter
wait_s 1.2
shot set-wide-cc
niri_action fullscreen-window
wait_s 1.2
shot set-narrow
ipc settings close
wait_s 0.5
ipc shell toggle controlcenter
wait_s 1
shot cc
