{
  config,
  lib,
  user,
  ...
}:
{
  options.custom = {
    symlinks = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = { };
      description = "Symlinks to create in the format { dest = src; }";
    };
  };

  config = {
    # automount disks
    programs.dconf.enable = true;
    services.gvfs.enable = true;

    # create symlink to dotfiles from /etc/nixos
    custom.symlinks = {
      "/etc/nixos" = "/persist/home/${user}/projects/dotfiles";
    };

    systemd.tmpfiles.settings = {
      # cleanup systemd coredumps once a week
      "iynaix-systemd-coredump"."/var/lib/systemd/coredump"."D!" = {
        user = "root";
        group = "root";
        age = "7d";
      };

      # create trash directories as certain programs error without it, e.g. luciole / zed
      "iynaix-create-trash-dirs" =
        config.fileSystems
        |> lib.filterAttrs (_: fs: fs.fsType == "zfs" && !(lib.hasPrefix "/nix" fs.mountPoint))
        |> lib.mapAttrs' (
          _: v:
          lib.nameValuePair "${v.mountPoint}/.Trash-1000" {
            D = {
              mode = "0700";
              inherit user;
              group = "users";
            };
          }
        );

      # create symlinks
      "iynaix-symlinks" = lib.mapAttrs (_dest: src: {
        "L+".argument = src;
      }) config.custom.symlinks;
    };
  };
}
