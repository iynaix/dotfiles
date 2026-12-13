# reference: https://wiki.nixos.org/wiki/Yubikey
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
      yubikey = {
        unixAuth = lib.mkEnableOption "yubikey only, disables unix auth entirely" // {
          default = !(builtins.elem "vm" tags); # disable for VMs
        };
      };
    };
  };

  config =
    let
      yubikeyOnlyAuth = config.custom.security.yubikey.unixAuth;
    in
    {
      # setup keys for sudo / run0
      # nix-shell -p pam_u2f
      # mkdir -p ~/.config/Yubico
      # pamu2fcfg > ~/.config/Yubico/u2f_keys
      # add another yubikey (optional): pamu2fcfg -n >> ~/.config/Yubico/u2f_keys
      security.pam =
        assert lib.assertMsg (pkgs.openssh.version == "10.6p2") "Update ssh keys to use ecdsa384-sk";
        {
          services = {
            login = {
              u2f.enable = true;
              unixAuth = !yubikeyOnlyAuth;
            };
            # NOTE: sudo is configured even though run0 is used so if I ever switch back to sudo,
            # I don't have to remember to do anything
            sudo = {
              u2f.enable = true;
              unixAuth = !yubikeyOnlyAuth;
            };
            # alternative for using run0 instead of sudo
            polkit-1 = {
              u2f.enable = true;
              unixAuth = !yubikeyOnlyAuth;
            };
          };

          # informs that u2f device needs to be used, instead of empty prompt
          u2f.settings = {
            # set origin and appid to be the same on all machines, if not the keys have to be generated per host
            appid = "pam://${user}";
            origin = "pam://${user}";
            # informs that u2f device needs to be used, instead of empty prompt
            cue = true;
          };
        };

      programs.yubikey-touch-detector = {
        enable = true;
        libnotify = true;
        unixSocket = true;
      };

      custom.persist.home = {
        directories = [ ".config/Yubico" ];
      };
    };
}
