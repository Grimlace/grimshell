# Control center redesign: levels + quick settings, sections two by two,
# an open one spanning the width; clipboard history (private cliphist db,
# kept by the shell's own watcher); night light tile.
# Never clicks a Wi-Fi network or the Wi-Fi / Bluetooth toggles (real system).
wait_s 4
for t in "first copied line" "file:///home/test/notes.txt" "nix develop -c dev/headless/run.sh dev/headless/cc2.sh" "https://github.com/Grimlace/grimshell"; do
  printf '%s' "$t" | WAYLAND_DISPLAY=$NIRI_WL wl-copy; sleep 0.4
done
ipc shell toggle controlcenter
wait_s 1.5
shot cc2-open
# night light tile (sixth)
cursor 1500 272
click
wait_s 4
shot cc2-night
command -v gammastep; pgrep -x gammastep >/dev/null && echo "gammastep running" || echo "no gammastep running"
# Wi-Fi: on its title (the toggle sits further right)
cursor 760 362
click
wait_s 4
shot cc2-wifi
cursor 760 362
click
wait_s 4
# Clipboard
cursor 760 488
click
wait_s 4
shot cc2-clip
cursor 760 488
click
wait_s 4
# Sound
cursor 760 425
click
wait_s 4
shot cc2-sound
# closes and reopens: everything collapsed again
key Escape
wait_s 4
ipc shell toggle controlcenter
wait_s 1.5
shot cc2-reopen
# Clipboard filters: links only, then a text filter
cursor 760 488
click
wait_s 1
cursor 957 536
click
wait_s 0.8
shot cc2-clip-links
# back to all, then type a filter
cursor 750 536
click
cursor 1400 536
click
wait_s 0.5
text notes
cursor 760 640
wait_s 0.5
shot cc2-clip-filter
key Escape
wait_s 1
# screenshot button: the panel slides away, then niri's screenshot UI
ipc shell toggle controlcenter
wait_s 1.5
cursor 1420 75
click
wait_s 1.5
shot cc2-screenshot
key Escape
