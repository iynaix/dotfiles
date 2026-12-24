{
  tags = [ "gui" ];

  config =
    {
      config,
      host,
      lib,
      user,
      ...
    }:
    {
      options.custom = {
        gtk = {
          bookmarks = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [ ];
            example = [ "/home/jane/Documents" ];
            description = "File browser bookmarks.";
          };
        };
      };

      config = {
        custom.gtk.bookmarks = [
          "/home/${user}/Downloads"
          "/persist/home/${user}/projects"
          "/persist/home/${user}/projects/dotfiles"
          "/persist/home/${user}/projects/nixpkgs"
          "/home/${user}/Documents"
          "/home/${user}/Pictures/Wallpapers"
        ]
        ++ lib.optionals (host == "desktop") [
          "/home/${user}/Pictures/wallpapers_in Walls In"
        ]
        ++ [
          "/persist Persist"
        ];

        hj.xdg = {
          # use per user settings
          config.files."gtk-3.0/bookmarks".text = lib.concatMapStringsSep "\n" (
            b: "file://${b}"
          ) config.custom.gtk.bookmarks;
        };
      };
    };
}
