# launcher, weather, clipboard, bar scroll, bar text/icon sizes, per-monitor wallpaper
ipc wallpaper set ~/Pictures/Wallpapers/howl.jpg
wait_s 4
shot bar
# clipboard: copy a few things, open the dropdown from the bar button
spawn sh -c 'printf "hello from the clipboard" | wl-copy'
wait_s 0.6
spawn sh -c 'printf "second entry, a bit longer to see how the row wraps when the text is long enough to need two lines" | wl-copy'
wait_s 0.6
spawn sh -c 'printf "https://open-meteo.com" | wl-copy'
wait_s 1
ipc clipboard toggle
wait_s 1
shot clipboard-ipc
key Escape
wait_s 0.5
# launcher opens spotlight on Apps
cursor 30 17
click
wait_s 1
shot launcher
key Escape
wait_s 0.5
# weather tooltip + calendar
ipc weather get
ipc dashboard open calendar
wait_s 1.5
shot cal-weather
key Escape
wait_s 0.5
# scroll on empty bar space: workspace down
niri_action focus-workspace 1
wait_s 0.3
cursor 400 17
scroll -1
wait_s 0.8
shot scrolled
