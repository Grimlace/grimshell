# Default scenario: bar with a few windows, then the workspace hover preview.
spawn kitty
spawn kitty
wait_s 1.5
niri_action focus-workspace 2
spawn kitty
wait_s 1.5
shot bar
cursor 20 17
wait_s 0.8
shot ws-hover
