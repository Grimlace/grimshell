# App volume names: streams behind ALSA/Pulse compatibility names, several of
# one app, a titled stream; volume key blip; spotlight icons in colour.
s() { pw-cat -p -a --rate 48000 --channels 2 --format s16 -P "$1" /dev/zero >/dev/null 2>&1 & }
s '{ application.name = "PipeWire ALSA [firefox]" application.process.binary = "firefox" media.name = "ALSA Playback" }'
s '{ application.name = "PipeWire ALSA [firefox]" application.process.binary = "firefox" media.name = "ALSA Playback" }'
s '{ application.name = "mpv" application.process.binary = "mpv" media.name = "Some song - Artist.flac" }'
wait_s 2
ipc shell toggle controlcenter
wait_s 1.5
shot cc-streams
ipc shell toggle controlcenter
wait_s 0.5
ipc audio up
wait_s 0.3
ipc audio down
wait_s 0.5
ipc shell toggle spotlight
wait_s 1
text fire
wait_s 1
shot spotlight
