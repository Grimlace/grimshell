# new settings: bar text/icon size + scroll, weather, clipboard, per-monitor wallpaper
ipc settings open bar
wait_s 2
shot set-bar
ipc settings open widgets
wait_s 1.5
shot set-widgets
ipc settings open wallpaper
wait_s 1.5
shot set-wallpaper
ipc settings close
ipc dashboard open wallpapers
wait_s 1.5
shot dash-wallpapers
