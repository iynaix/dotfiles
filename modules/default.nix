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

      # create symlinks
      "iynaix-symlinks" = lib.mapAttrs (_dest: src: {
        "L+".argument = src;
      }) config.custom.symlinks;
    };
  };
}
