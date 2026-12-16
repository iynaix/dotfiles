{
  tags = [ "gui" ];

  config =
    {
      config,
      lib,
      pkgs,
      user,
      ...
    }:
    {
      # block other ttys from autologin when bypassed from lockscreen
      services.getty.autologinUser = lib.mkIf (!config.custom.security.lock.enable) user;

      # NOTE: using patches to the nixos module for autologin, default session
      services.displayManager = {
        autoLogin.user = user;

        defaultSession = lib.mkDefault "umbriel";

        noctalia-greeter = {
          enable = true;

          cursorTheme = {
            inherit (config.custom.gtk.cursor)
              name
              package
              ;
          };

          settings = {
            auth = {
              allow_empty_password = true;
            };

            appearance = {
              hide_logo = true;
              password_style = "random";
              scheme_selector_position = "hidden"; # using synced settings from noctalia, unnecessary
            };

            clock = {
              time_font_size = 48 * 3;
              date_font_size = 14 * 3;
            };

            user.default = user;
            idle.timeout = 60;
          };

          # sync with noctalia wallpaper and colors
          passwordlessSyncUsers = [ user ];
        };
      };

      # setup autologin, adapted to add a check for the yubikey before logging in
      # https://github.com/NixOS/nixpkgs/pull/560780
      services.greetd =
        let
          cfg = config.services.displayManager.noctalia-greeter;
          cfgAutoLogin = config.services.displayManager.autoLogin;
          sessionData = config.services.displayManager.sessionData;

          autoLoginCommand =
            pkgs.runCommand "noctalia-greeter-autologin-command"
              {
                nativeBuildInputs = with pkgs; [
                  gnugrep
                  coreutils
                ];
              }
              ''
                set -euo pipefail

                session="${sessionData.autologinSession}"
                sessionFile="${sessionData.desktops}/share/wayland-sessions/$session.desktop"

                if [ -f "$sessionFile" ]; then
                    command="$(grep -m1 '^Exec=' "$sessionFile" | cut -d= -f2- || true)"
                    desktopNames="$(grep -m1 '^DesktopNames=' "$sessionFile" | cut -d= -f2- || true)"

                    if [ -n "$command" ]; then
                        envPrefix="env XDG_SESSION_TYPE=wayland"

                        if [ -n "$desktopNames" ]; then
                            desktopNames="''${desktopNames%;}"
                            desktopNames="''${desktopNames//;/:}"

                            envPrefix="$envPrefix XDG_CURRENT_DESKTOP=$desktopNames XDG_SESSION_DESKTOP=''${desktopNames%%:*}"
                        fi

                        printf '%s\n' "$envPrefix $command" >"$out"
                        exit 0
                    fi
                fi

                echo "noctalia-greeter autologin: could not resolve Exec for session '$session'" >&2
                exit 1
              '';
          autoLoginWrapper = pkgs.writeShellApplication {
            name = "noctalia-greeter-autologin";
            runtimeInputs = with pkgs; [
              pamtester
              bash
            ];
            text = ''
              ${lib.optionalString config.custom.security.yubikey.autologin ''
                pamtester -v login ${cfgAutoLogin.user} authenticate
              ''}

              exec bash -lc "${config.systemd.package}/bin/systemd-cat $(<${autoLoginCommand})"
            '';
          };
        in
        {
          settings = {
            default_session.command = lib.mkDefault "${lib.getExe' cfg.package "noctalia-greeter-session"} ${lib.escapeShellArgs cfg.extraArgs}";
            initial_session = lib.mkIf (cfgAutoLogin.enable && (cfgAutoLogin.user != null)) {
              inherit (cfgAutoLogin) user;
              command = lib.getExe autoLoginWrapper;
            };
          };
        };
    };
}
