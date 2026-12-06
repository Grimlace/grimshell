# Control center: open from the bar, hover a row, collapse Wi-Fi, scroll, close with Escape.
spawn kitty
wait_s 1.5
cursor 1480 17
click
wait_s 1
shot cc
cursor 1300 290
wait_s 0.3
shot cc-hover
cursor 1300 181
click
wait_s 0.8
shot cc-collapsed
cursor 1300 181
click
cursor 980 240
wait_s 0.5
key -k Escape
wait_s 0.8
shot cc-closed
