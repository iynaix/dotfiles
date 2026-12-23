{
  config,
  lib,
  user,
  ...
}:
{
  services = {
    # prevent other modules from turning it back on
    gnome.gnome-keyring.enable = lib.mkForce false;
    oo7.enable = true;
  };

  security = {
    pam.services = {
      login.oo7.enable = true;
      greetd.oo7.enable = true;
    };
    polkit.enable = true;
  };

  # oo7 needs a password to decrypt the keyring during autologin
  # (similar to using a blank password gnome keyring)
  # so provide a password via sops
  sops.secrets.oo7_keyring_password.owner = user;
  systemd.user.services.oo7-daemon.serviceConfig.LoadCredential =
    "oo7.keyring-encryption-password:${config.sops.secrets.oo7_keyring_password.path}";

  # persist keyring and misc other secrets
  custom.persist = {
    root = {
      directories = [
        # used by oo7 when starting
        {
          directory = "/var/tmp";
          mode = "1777";
        }
      ];
    };
    home = {
      directories = [
        ".local/share/keyrings"
      ];
    };
  };
}
