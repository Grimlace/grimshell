root := justfile_directory()
export GRIMSHELL_ROOT := root
export GRIMSHELL_BIN := root / "target/debug/grimshell"
export GRIMSHELL_CONFIG_DIR := root / "dev/config"
export GRIMSHELL_LOG := root / "dev/qs.log"
# `grimshell ipc …` talks to this checkout's shell; the built binary comes first on PATH
export GRIMSHELL_SHELL := root / "shell"
export PATH := root / "target/debug:" + env("PATH")

default:
    @just --list

# build the grimshell helper
build:
    cargo build -p grimshell

# nested niri with its own D-Bus session (no clash with DMS); Alt = Mod inside
dev: build
    dbus-run-session -- niri -c {{root}}/dev/niri.kdl

# run the shell in the *current* session (will clash with DMS notifications/tray)
shell: build
    qs -p {{root}}/shell

# print the merged config produced by settings.lua + init.lua
dump: build
    {{GRIMSHELL_BIN}} dump

# follow the shell log of the running dev session
log:
    tail -f {{GRIMSHELL_LOG}}

lint:
    cargo clippy -p grimshell -- -D warnings
    cargo fmt --check
