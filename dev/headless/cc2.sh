# Control center redesign: levels + quick settings, sections two by two,
# an open one spanning the width; clipboard history (private cliphist db).
# Never clicks a Wi-Fi network or the Wi-Fi / Bluetooth toggles (real system).
wl-paste --watch cliphist store &
CLIP=$!
for t in "first copied line" "nix develop -c dev/headless/run.sh dev/headless/cc2.sh" "https://github.com/Grimlace/grimshell"; do
  printf '%s' "$t" | wl-copy; sleep 0.4
done
ipc shell toggle controlcenter
wait_s 1.5
shot cc2-open
# Wi-Fi: on its title (the toggle sits further right)
cursor 760 362
click
wait_s 1
shot cc2-wifi
cursor 760 362
click
wait_s 1
# Clipboard
cursor 760 488
click
wait_s 1
shot cc2-clip
cursor 760 488
click
wait_s 1
# Sound
cursor 760 425
click
wait_s 1
shot cc2-sound
# closes and reopens: everything collapsed again
key Escape
wait_s 1
ipc shell toggle controlcenter
wait_s 1.5
shot cc2-reopen
kill $CLIP 2>/dev/null
