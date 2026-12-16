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
        autologin = lib.mkEnableOption "autologin with yubikey" // {
          default = !(builtins.elem "vm" tags); # disable for VMs
          description = ''
            Requires presence only, no touch required
            Authentication is enforced by disk encryption
          '';
        };
        unixAuth = lib.mkEnableOption "yubikey only, disables unix auth entirely" // {
          default = !(builtins.elem "vm" tags); # disable for VMs
        };
      };
    };
  };

  config =
    let
      yubikeyCfg = config.custom.security.yubikey;
    in
    {
      # create a yubikey group
      users.groups.yubikey = { };
      users.users.${user}.extraGroups = [ "yubikey" ];

      # setup keys for sudo / run0
      # NOTE: -P for --no-user-presence is used, the user presence default is enforced by u2f.settings below
      # +presence in the file cannot be overwritten by userpresence=0, hence this default

      # nix-shell -p pam_u2f
      # mkdir -p ~/.config/Yubico
      # pamu2fcfg -P > ~/.config/Yubico/u2f_keys
      # add another yubikey (optional): pamu2fcfg -n -P >> ~/.config/Yubico/u2f_keys
      security.pam =
        assert lib.assertMsg (pkgs.openssh.version == "10.6p2") "Update ssh keys to use ecdsa384-sk";
        {
          services = {
            login = {
              u2f.enable = true;
              unixAuth = !yubikeyCfg.unixAuth;
            };
            # NOTE: sudo is configured even though run0 is used so if I ever switch back to sudo,
            # I don't have to remember to do anything
            sudo = {
              u2f.enable = true;
              unixAuth = !yubikeyCfg.unixAuth;
            };
            # alternative for using run0 instead of sudo
            polkit-1 = {
              u2f.enable = true;
              unixAuth = !yubikeyCfg.unixAuth;
            };
          };

          # informs that u2f device needs to be used, instead of empty prompt
          u2f.settings = {
            # set origin and appid to be the same on all machines, if not the keys have to be generated per host
            appid = "pam://${user}";
            origin = "pam://${user}";
            # require touch by default
            userpresence = 1;
            # informs that u2f device needs to be used, instead of empty prompt
            # why in the fuck is this not the default???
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
