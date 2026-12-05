{
  services.gnome.gnome-keyring.enable = true;

  security = {
    pam.services.login.enableGnomeKeyring = true;
    polkit.enable = true;
  };

  # persist keyring and misc other secrets
  custom.persist = {
    home = {
      directories = [
        ".local/share/keyrings"
      ];
    };
  };
}
