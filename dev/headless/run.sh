#!/usr/bin/env bash
# Headless preview: sway (software, headless) → nested niri → grimshell.
# Fully isolated: private XDG_RUNTIME_DIR + D-Bus session; never touches the
# real session. Runs a scenario script, then tears down only what it started.
#
#   dev/headless/run.sh <scenario.sh> [outdir]
#
# Scenario helpers: shot <name>, ipc <args…>, cursor <x> <y>, click [left|right|middle],
#                   scroll <notches>, key <combo…> (Escape, shift+Tab, ctrl+a …), text <string>,
#                   spawn <cmd…>, niri_action <action…>, wait_s <s>,
#                   stream <app name> (silent audio stream; audio runs on a private PipeWire with fake devices),
#                   player <name> (fake MPRIS player)
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
SCENARIO=$(realpath "$1")
OUT=${2:-$ROOT/dev/headless/out}
mkdir -p "$OUT"
WORK=$(mktemp -d "${TMPDIR:-/tmp}/qs-headless.XXXXXX")
chmod 700 "$WORK"
export WORK SCENARIO OUT

# isolation
unset WAYLAND_DISPLAY DISPLAY NIRI_SOCKET SWAYSOCK HYPRLAND_INSTANCE_SIGNATURE
export XDG_RUNTIME_DIR=$WORK
cargo build -q -p vinput -p grimshell --manifest-path "$ROOT/Cargo.toml"
export GRIMSHELL_ROOT=$ROOT GRIMSHELL_LOG=$OUT/qs.log GRIMSHELL_SHELL=$ROOT/shell
export PATH=$ROOT/target/debug:$PATH
export GRIMSHELL_BIN=$ROOT/target/debug/grimshell GRIMSHELL_CONFIG_DIR=${GRIMSHELL_CONFIG_DIR:-$ROOT/dev/config}
export GRIMSHELL_STATE_DIR=${GRIMSHELL_STATE_DIR:-$WORK/state}
# calendar events and image cache stay in the temp dir too (override to test a warm cache)
export GRIMSHELL_DATA_DIR=${GRIMSHELL_DATA_DIR:-$WORK/data} GRIMSHELL_CACHE_DIR=${GRIMSHELL_CACHE_DIR:-$WORK/cache}
# cliphist (clipboard history) and anything else using XDG_CACHE_HOME: private too
export XDG_CACHE_HOME=$WORK/xdg-cache
# the niri window-looks file grimshell writes: never the real ~/.config/niri one
export GRIMSHELL_NIRI_FILE=${GRIMSHELL_NIRI_FILE:-$WORK/niri-grimshell.kdl}
# never really suspend / reboot / log out from a test: the power menu only logs
export GRIMSHELL_DRYRUN=1
# lock screen: a fake PAM service where the password is "test" (never the real one)
mkdir -p "$WORK/pam"
printf '#!%s\nIFS= read -r -d "" pw || true\n[ "$pw" = test ]\n' "$(command -v bash)" >"$WORK/pam/check.sh"
chmod +x "$WORK/pam/check.sh"
printf 'auth required %s/pam_exec.so expose_authtok quiet %s/pam/check.sh\naccount required %s/pam_permit.so\n' "$GRIMSHELL_PAM_MODULES" "$WORK" "$GRIMSHELL_PAM_MODULES" >"$WORK/pam/grimshell-test"
export GRIMSHELL_PAM_DIR=$WORK/pam GRIMSHELL_PAM_SERVICE=grimshell-test
# software rendering only
export WLR_BACKENDS=headless WLR_LIBINPUT_NO_DEVICES=1 WLR_RENDERER=pixman
export LIBGL_ALWAYS_SOFTWARE=1 GALLIUM_DRIVER=llvmpipe
export __EGL_VENDOR_LIBRARY_FILENAMES=/run/opengl-driver/share/glvnd/egl_vendor.d/50_mesa.json
export QT_QPA_PLATFORM=wayland
# apps spawned in the preview use the user's login shell (nushell), not the
# dev shell's bash prompt/state
export SHELL=$(getent passwd "$(id -un)" | cut -d: -f7)
unset PS1 PROMPT_COMMAND STARSHIP_SHELL STARSHIP_SESSION_KEY DIRENV_DIR DIRENV_FILE DIRENV_DIFF DIRENV_WATCHES

cat > "$WORK/dbus.conf" <<DBUS
<!DOCTYPE busconfig PUBLIC "-//freedesktop//DTD D-BUS Bus Configuration 1.0//EN" "http://www.freedesktop.org/standards/dbus/1.0/busconfig.dtd">
<busconfig>
  <type>session</type>
  <listen>unix:dir=$WORK</listen>
  <auth>EXTERNAL</auth>
  <policy context="default">
    <allow send_destination="*" eavesdrop="true"/>
    <allow eavesdrop="true"/>
    <allow own="*"/>
  </policy>
</busconfig>
DBUS

dbus-run-session --config-file="$WORK/dbus.conf" -- bash -c '
  set -u
  # private PipeWire with fake devices (dev/headless/audio), private runtime dir
  XDG_CONFIG_HOME=$GRIMSHELL_ROOT/dev/headless/audio pipewire >"$WORK/pipewire.log" 2>&1 &
  PW=$!
  sleep 0.3
  XDG_STATE_HOME=$WORK/state XDG_CONFIG_HOME=$GRIMSHELL_ROOT/dev/headless/audio wireplumber >"$WORK/wireplumber.log" 2>&1 &
  WP=$!
  sway -c "$GRIMSHELL_ROOT/dev/headless/sway.conf" >"$WORK/sway.log" 2>&1 &
  SWAY=$!
  trap "kill $SWAY $WP $PW 2>/dev/null; wait $SWAY 2>/dev/null" EXIT
  for i in $(seq 50); do ls "$XDG_RUNTIME_DIR"/sway-ipc.*.sock >/dev/null 2>&1 && break; sleep 0.1; done
  export SWAYSOCK=$(ls "$XDG_RUNTIME_DIR"/sway-ipc.*.sock | head -1)
  export WAYLAND_DISPLAY=wayland-1
  # wait for nested niri + its IPC socket
  for i in $(seq 100); do ls "$XDG_RUNTIME_DIR"/niri.wayland-*.sock >/dev/null 2>&1 && break; sleep 0.1; done
  NIRI_SOCK=$(ls "$XDG_RUNTIME_DIR"/niri.wayland-*.sock 2>/dev/null | head -1)
  NIRI_WL=$(basename "$NIRI_SOCK" | sed -E "s/^niri\.(wayland-[0-9]+)\..*/\1/")

  # persistent virtual pointer + keyboard (see dev/vinput); helpers write to fd 7
  mkfifo "$WORK/vinput"
  "$GRIMSHELL_ROOT/target/debug/vinput" 1600 900 <"$WORK/vinput" >"$WORK/vinput.log" 2>&1 &
  exec 7>"$WORK/vinput"
  trap "exec 7>&-; kill $SWAY $WP $PW 2>/dev/null; wait $SWAY 2>/dev/null" EXIT

  shot()   { sleep 0.4; grim -o HEADLESS-1 "$OUT/$1.png"; echo "shot: $OUT/$1.png"; }
  ipc()    { WAYLAND_DISPLAY=$NIRI_WL qs -p "$GRIMSHELL_ROOT/shell" ipc --any-display call "$@" || true; }
  cursor() { echo "move $1 $2" >&7; }
  click()  { echo "click ${1:-left}" >&7; }
  scroll() { echo "scroll $1" >&7; }   # notches, negative = up
  key()    { echo "key $*" >&7; }    # key Escape | key shift+Tab Down Down
  text()   { echo "type $*" >&7; }   # types a string (US layout)
  spawn()  { (cd "$HOME" && WAYLAND_DISPLAY=$NIRI_WL NIRI_SOCKET=$NIRI_SOCK setsid "$@" >/dev/null 2>&1 &) }
  niri_action() { NIRI_SOCKET=$NIRI_SOCK niri msg action "$@"; }
  wait_s() { sleep "$1"; }
  # silent playback stream that shows up as an app (per-app volume)
  player() { python3 "$GRIMSHELL_ROOT/dev/headless/fake-mpris.py" "$1" >/dev/null 2>&1 & }
  trayapp() { python3 "$GRIMSHELL_ROOT/dev/headless/fake-tray.py" >/dev/null 2>>"$OUT/tray.log" & }
  stream() { pw-cat -p -a --rate 48000 --channels 2 --format s16 -P "{ application.name = \"$1\" media.name = \"$1\" }" /dev/zero >/dev/null 2>&1 & }
  export -f shot ipc cursor click scroll key text spawn niri_action wait_s stream player trayapp
  export OUT NIRI_WL NIRI_SOCK

  sleep 4 # let qs start
  if [ -z "$NIRI_SOCK" ]; then echo "niri did not start; sway log:"; tail -20 "$WORK/sway.log"; exit 1; fi
  bash -c "source \"$SCENARIO\""
' 
status=$?
cp "$WORK/sway.log" "$WORK/vinput.log" "$WORK/pipewire.log" "$WORK/wireplumber.log" "$OUT/" 2>/dev/null || true
rm -rf "$WORK"
exit $status
