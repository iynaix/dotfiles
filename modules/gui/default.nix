{
  tags = [ "gui" ];

  config =
    {
      config,
      lib,
      pkgs,
      tags,
      user,
      ...
    }:
    {
      options.custom = {
        security = {
          lock.enable = lib.mkEnableOption "screen locking of host" // {
            default = builtins.elem "laptop" tags;
          };
        };

        nixJson = lib.mkOption {
          type = lib.types.submodule { freeformType = (pkgs.formats.json { }).type; };
          default = { };
          description = "Data to be written to nix.json for use in other programs at runtime.";
        };
      };

      config = {
        environment = {
          sessionVariables = {
            NIXOS_OZONE_WL = "1";
            QT_QPA_PLATFORM = "wayland";
          };

          systemPackages = [
            # run gparted with all the permissions crap fixed, I don't want it permanently installed
            (pkgs.writeShellApplication {
              name = "gparted";
              # fix Authorization required, but no authorization protocol specified error
              # fix gparted "cannot open display: :0" error
              # respectively
              text = /* sh */ ''
                nix-shell -p xhost gparted --command "xhost si:localuser:root && xhost +local:${user} && sudo gparted"
              '';
            })
            pkgs.wl-clipboard
          ];
        };

        # saves approx 700 mb
        services.speechd.enable = false;

        hj.xdg.state.files = {
          # misc information for nix
          "nix.json" = {
            generator = lib.strings.toJSON;
            value = {
              fallbackWallpaper = "${../wallpaper-default.jpg}";
              inherit (config.custom.hardware) monitors;
            }
            // config.custom.nixJson;
          };
        };
      };
    };
}
