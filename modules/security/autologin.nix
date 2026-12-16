{
  hosts = [ "desktop" ];

  config =
    { config, lib, ... }:
    let
      yubikeyCfg = config.custom.security.yubikey;
    in
    {
      security.pam.services = {
        login = {
          # autologin with yubikey presence
          # NOTE: rules is a hidden nixos option and thus does not show up in docs
          rules = lib.mkIf yubikeyCfg.autologin {
            # NOTE: +presence in the u2f_keys file cannot be overwritten this way!
            # it must be generated with --no-user-presence, or the +presence removed
            auth.u2f.settings.userpresence = lib.mkForce 0;
          };
        };
      };

      # let the yubikey group open the key before a seat session exists (boot-time autologin check)
      services.udev.extraRules = lib.mkIf yubikeyCfg.autologin ''
        SUBSYSTEM=="hidraw", ATTRS{idVendor}=="1050", MODE="0660", GROUP="yubikey"
      '';
    };
}
