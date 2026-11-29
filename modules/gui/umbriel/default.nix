{
  tags = [ "wm" ];

  config =
    {
      config,
      inputs,
      pkgs,
      user,
      ...
    }:
    {
      options.custom = {
        programs.umbriel = {
          inherit (inputs.wrappers.wrappers.umbriel.wrapperOptions) settings;
        };
      };

      config = {
        programs.umbriel = {
          enable = true;
          package = inputs.wrappers.wrappers.umbriel.wrap {
            inherit pkgs;
            package = pkgs.umbriel;
            inherit (config.custom.programs.umbriel) settings;

            includeOptional = [
              # use noctalia colors
              "/home/${user}/.config/umbriel/noctalia.toml"
              "/home/${user}/.config/umbriel/cursor.toml"
              # dynamic monitors on plug / unplug
              "/home/${user}/.config/umbriel/monitors.toml"
            ];
          };
        };

        xdg.portal = {
          config = {
            common.default = [ "gnome" ];
            obs.default = [ "gnome" ];
            umbriel = {
              "org.freedesktop.impl.portal.FileChooser" = "gtk";
            };
          };

          extraPortals = [ pkgs.xdg-desktop-portal-gtk ];
        };

        custom.programs = {
          print-config = {
            umbriel =
              let
                inherit (config.programs.umbriel.package.configuration.constructFiles) generatedConfig userConfig;
              in
              /* sh */ ''cat "${generatedConfig.outPath}" "${userConfig.outPath}" | moor --lang toml'';
          };
        };
      };
    };
}
