# window looks written for niri from the theme: gaps, radius, borders; recolour on theme change
spawn kitty
spawn kitty
wait_s 2.5
shot look-dark
ipc theme toggle
wait_s 2.5
shot look-light
ipc theme toggle
ipc settings open windows
wait_s 1.5
shot set-windows
