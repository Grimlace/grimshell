# Dashboard: calendar (add an event through the editor), clock, media, wallpapers.
# Uses a private calendar folder (GRIMSHELL_CALENDAR set by the caller, or none).
stream Spotify
ipc wallpaper set ~/Pictures/Wallpapers/howl.jpg
ipc dashboard open calendar
wait_s 1.2
shot dash-calendar
# new event via the editor
cursor 1040 498
click
wait_s 0.6
text Dentist
key Tab
text 1630
key Tab
text 1715
wait_s 0.3
shot dash-editor
key Return
wait_s 1
shot dash-calendar-added
key Right
wait_s 0.8
shot dash-clock
ipc timer start 5
wait_s 1.2
shot dash-clock-timer
key Right
wait_s 0.8
shot dash-media
key Right
wait_s 1.5
shot dash-wallpapers
