{
  config,
  host,
  lib,
  pkgs,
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
    networking = {
      hostName = host;
      networkmanager.enable = true;
    };

    # Set your time zone.
    time.timeZone = "Asia/Singapore";

    console = {
      # seems to break virtual-console service because it can't find the font
      # https://github.com/NixOS/nixpkgs/issues/257904
      # font = "${pkgs.terminus_font}/share/consolefonts/ter-u28n.psf.gz";
      useXkbConfig = true; # use xkb.options in tty.
    };

    # Select internationalisation properties.
    i18n = {
      defaultLocale = "en_SG.UTF-8";
      extraLocaleSettings = {
        LC_ADDRESS = "en_SG.UTF-8";
        LC_IDENTIFICATION = "en_SG.UTF-8";
        LC_MEASUREMENT = "en_SG.UTF-8";
        LC_MONETARY = "en_SG.UTF-8";
        LC_NAME = "en_SG.UTF-8";
        LC_NUMERIC = "en_SG.UTF-8";
        LC_PAPER = "en_SG.UTF-8";
        LC_TELEPHONE = "en_SG.UTF-8";
        # week starts on a Monday, for fuck's sake
        LC_TIME = "en_GB.UTF-8";
      };
    };

    # Configure keymap in X11
    services.xserver = {
      xkb = {
        layout = "us";
        variant = "";
      };
      # bye bye xterm
      excludePackages = [ pkgs.xterm ];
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

    programs = {
      dconf.enable = true;
      # bye bye nano
      nano.enable = lib.mkForce false;
    };

    # enable sysrq in case for kernel panic
    # boot.kernel.sysctl."kernel.sysrq" = 1;

    # enable opengl
    hardware.graphics.enable = true;

    # zram
    zramSwap.enable = true;

    # do not change this value
    system.stateVersion = "23.05";
  };
}
