root := justfile_directory()
export QS_DESKTOP_ROOT := root
export QSD_BIN := root / "target/debug/qsd"
export QSD_CONFIG_DIR := root / "dev/config"
export QS_DESKTOP_LOG := root / "dev/qs.log"

default:
    @just --list

# build the qsd helper
build:
    cargo build -p qsd

# nested niri with its own D-Bus session (no clash with DMS); Alt = Mod inside
dev: build
    dbus-run-session -- niri -c {{root}}/dev/niri.kdl

# run the shell in the *current* session (will clash with DMS notifications/tray)
shell: build
    qs -p {{root}}/shell

# print the merged config produced by settings.lua + init.lua
dump: build
    {{QSD_BIN}} dump

# follow the shell log of the running dev session
log:
    tail -f {{QS_DESKTOP_LOG}}

lint:
    cargo clippy -p qsd -- -D warnings
    cargo fmt --check
