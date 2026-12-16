{
  tags = [ "wm" ];

  config =
    {
      lib,
      pkgs,
      ...
    }:
    lib.mkMerge [
      {
        environment = {
          systemPackages = with pkgs; [
            czkawka
            nomacs
          ];
        };

        # add separate window rules to set dimensions for each monitor for wallpaper selector, this is so ugly :(
        custom.programs = {
          umbriel = {
            settings.window_rule = [
              {
                match.app_id = "wallpaper-selector";
                default_floating = true;
              }
            ];
          };
        };

        custom.persist = {
          home = {
            directories = [
              ".cache/czkawka"
            ];
          };
        };
      }

      # rclip
      {
        environment = {
          systemPackages =
            assert lib.assertMsg (lib.versionOlder pkgs.rustc.version "1.100.1")
              "Update nixpkgs' rclip to 5.0 using rust";
            [ pkgs.rclip ];

          shellAliases = {
            wallrg = "wallpaper search -t 50";
          };
        };

        custom.persist = {
          home = {
            directories = [
              ".cache/clip"
              ".cache/huggingface"
              ".config/Ultralytics"
            ];
            cache.directories = [ ".local/share/rclip" ];
          };
        };
      }
    ];
}
