# Sound: fake devices + two app streams, control center sound column, IPC volume + OSD.
stream Spotify
stream Firefox
wait_s 1.5
echo "--- sinks"; wpctl status 2>/dev/null | sed -n '/Audio/,/Video/p' 2>/dev/null
ipc shell open controlcenter
wait_s 1
shot sound-cc
ipc shell close
wait_s 0.6
ipc audio set 30
ipc audio up
wait_s 0.3
shot sound-osd
echo "--- default sink volume"; wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null
ipc audio mute
wait_s 0.2
wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null
ipc audio mute
ipc mic mute
wpctl get-volume @DEFAULT_AUDIO_SOURCE@ 2>/dev/null
ipc mic mute
ipc shell open controlcenter
wait_s 1
shot sound-cc2
# expand Output and pick the other device
cursor 976 316
click
wait_s 0.8
shot sound-output
cursor 880 379
click
wait_s 0.8
shot sound-switched
echo "--- default sink after click"; wpctl inspect @DEFAULT_AUDIO_SINK@ 2>/dev/null | grep node.description
