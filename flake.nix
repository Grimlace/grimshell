{
  description = "grimshell — personal Quickshell desktop shell for niri";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    # Upstream quickshell tracks master; switch the devShell to it if nixpkgs lags.
    quickshell = {
      url = "git+https://git.outfoxxed.me/quickshell/quickshell";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { nixpkgs, quickshell, ... }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" ];
      forAll = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system} system);
    in
    {
      # The installable shell: `grimshell` (helper + launcher), the QML in
      # share/grimshell/shell, and a "Grimshell Settings" app.
      #   start it from niri:  spawn-at-startup "grimshell" "run"
      packages = forAll (
        pkgs: system:
        let
          inherit (pkgs) lib;
          qs = quickshell.packages.${system}.default;
          fontsConf = pkgs.writeText "grimshell-fonts.conf" ''
            <?xml version="1.0"?>
            <!DOCTYPE fontconfig SYSTEM "fonts.dtd">
            <fontconfig>
              <include ignore_missing="yes">/etc/fonts/fonts.conf</include>
              <dir>${pkgs.inter}/share/fonts</dir>
              <dir>${pkgs.material-symbols}/share/fonts</dir>
            </fontconfig>
          '';
          pages = {
            theme = "Theme";
            style = "Style";
            bar = "Bar";
            wallpaper = "Wallpaper";
            notifications = "Notifications";
            power = "Power and lock";
          };
          settingsApp = pkgs.makeDesktopItem {
            name = "grimshell-settings";
            desktopName = "Grimshell Settings";
            genericName = "Desktop settings";
            comment = "Theme, bar, wallpaper, notifications and the rest of grimshell";
            exec = "grimshell settings";
            icon = "grimshell-settings";
            categories = [ "Settings" "DesktopSettings" ];
            keywords = [ "grimshell" "bar" "theme" "appearance" "wallpaper" "panel" "transparency" "lock" ];
            startupNotify = false;
            actions = lib.mapAttrs (page: label: {
              name = label;
              exec = "grimshell settings ${page}";
            }) pages;
          };
          grimshell = pkgs.rustPlatform.buildRustPackage {
            pname = "grimshell";
            version = "0.1.0";
            src = lib.fileset.toSource {
              root = ./.;
              fileset = lib.fileset.unions [
                ./Cargo.toml
                ./Cargo.lock
                ./grimshell
                ./dev/vinput # workspace member (not installed)
                ./examples
                ./shell
                ./assets
              ];
            };
            cargoLock.lockFile = ./Cargo.lock;
            cargoBuildFlags = [ "-p" "grimshell" ];
            doCheck = false;
            nativeBuildInputs = with pkgs; [ pkg-config makeWrapper copyDesktopItems ];
            buildInputs = with pkgs; [ openssl libgit2 ];
            env.LIBGIT2_NO_VENDOR = "1";
            desktopItems = [ settingsApp ];
            postInstall = ''
              mkdir -p $out/share/grimshell
              cp -r shell $out/share/grimshell/shell
              install -Dm644 assets/grimshell-settings.svg $out/share/icons/hicolor/scalable/apps/grimshell-settings.svg
              wrapProgram $out/bin/grimshell \
                --set-default GRIMSHELL_SHELL $out/share/grimshell/shell \
                --set-default FONTCONFIG_FILE ${fontsConf} \
                --prefix PATH : ${lib.makeBinPath [ qs ]} \
                --suffix PATH : ${lib.makeBinPath (with pkgs; [ zenity libnotify brightnessctl cliphist wl-clipboard glib pipewire qrencode gammastep ])}
            '';
            meta = {
              description = "Personal Quickshell desktop shell for niri";
              mainProgram = "grimshell";
              license = lib.licenses.asl20;
              homepage = "https://github.com/Grimlace/grimshell";
              platforms = lib.platforms.linux;
            };
          };
        in
        {
          inherit grimshell;
          default = grimshell;
        }
      );

      devShells = forAll (
        pkgs: system:
        let
          qs = quickshell.packages.${system}.default;

          # Fonts the shell uses, layered on top of the system fontconfig so
          # nothing has to be installed system-wide while developing.
          fontsConf = pkgs.writeText "grimshell-fonts.conf" ''
            <?xml version="1.0"?>
            <!DOCTYPE fontconfig SYSTEM "fonts.dtd">
            <fontconfig>
              <include ignore_missing="yes">/etc/fonts/fonts.conf</include>
              <dir>${pkgs.inter}/share/fonts</dir>
              <dir>${pkgs.material-symbols}/share/fonts</dir>
            </fontconfig>
          '';
        in
        {
          default = pkgs.mkShell {
            name = "grimshell";

            packages = with pkgs; [
              # --- Shell runtime + QML tooling ---
              qs
              kdePackages.qtdeclarative # qmlls, qmlformat, qmllint
              kdePackages.qtsvg
              kdePackages.qtimageformats # webp/avif wallpapers & thumbnails
              kdePackages.qtmultimedia # animated/video wallpapers later

              # --- Rust (spotlight backend built on the fff-search crate) ---
              cargo
              rustc
              clippy
              rustfmt
              rust-analyzer
              pkg-config
              openssl
              libgit2 # fff-search default feature "libgit2"

              # --- System services the shell talks to (for poking/debugging) ---
              wireplumber # wpctl — per-app volume testing
              pipewire # pw-dump / pw-cli
              networkmanager # nmcli
              bluez # bluetoothctl
              brightnessctl
              libnotify # notify-send to test the notification server
              cliphist # clipboard history
              wl-clipboard
              qrencode # Wi-Fi share codes
              gammastep # night light
              playerctl # MPRIS testing
              jq
              fd
              ripgrep
              just
              watchexec
              papirus-icon-theme
              glib # gsettings, for theme mode = "auto"
              # headless preview harness (dev/headless): sway + grim, software rendering
              sway
              grim
              (python3.withPackages (p: [ p.dbus-next ])) # dev/headless/fake-mpris.py
            ];

            # Let qmlls resolve `import Quickshell` etc.
            QML_IMPORT_PATH = "${qs}/lib/qt-6/qml:${pkgs.kdePackages.qtdeclarative}/lib/qt-6/qml:${pkgs.kdePackages.qtsvg}/lib/qt-6/qml";
            RUST_SRC_PATH = "${pkgs.rustPlatform.rustLibSrc}";
            LIBGIT2_NO_VENDOR = "1";
            FONTCONFIG_FILE = "${fontsConf}";
            QS_ICON_THEME = "Papirus-Dark";
            # dev/headless: PAM modules for the fake lock-screen PAM service
            GRIMSHELL_PAM_MODULES = "${pkgs.pam}/lib/security";

            shellHook = ''
              export XDG_DATA_DIRS="${pkgs.papirus-icon-theme}/share:''${XDG_DATA_DIRS:-/run/current-system/sw/share}"
              # in the repo: `grimshell` (target/debug) on PATH, aimed at ./shell
              if [ -d "$PWD/grimshell" ]; then
                export PATH="$PWD/target/debug:$PATH" GRIMSHELL_SHELL="$PWD/shell"
              fi
              echo "grimshell dev shell — quickshell $(qs --version 2>/dev/null | head -1)"
              echo "  run:   qs -p ./shell        (hot-reloads on save)"
              echo "  ipc:   grimshell ipc   (cargo build first)"
            '';
          };
        }
      );

      formatter = forAll (pkgs: _: pkgs.nixfmt-rfc-style);
    };
}
