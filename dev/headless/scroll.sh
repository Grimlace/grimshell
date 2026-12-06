# wheel on empty bar space switches workspaces on that monitor
spawn kitty
wait_s 1.2
niri_action focus-workspace 2
spawn kitty
wait_s 1.2
niri_action focus-workspace 1
wait_s 0.5
cursor 400 17
shot scroll-0
scroll 1
wait_s 0.8
shot scroll-down
scroll -1
wait_s 0.8
shot scroll-up
# over the clock (not scrollable) passes through too
cursor 800 17
scroll 1
wait_s 0.8
shot scroll-clock
