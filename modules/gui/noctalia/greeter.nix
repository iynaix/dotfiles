{
  tags = [ "gui" ];

  config =
    {
      config,
      lib,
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
    };
}
