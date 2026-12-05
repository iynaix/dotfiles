# use run0 for sudo
{
  security = {
    sudo = {
      enable = false;
      # i can't type
      extraConfig = "Defaults passwd_tries=10";
    };

    run0 = {
      enable = true;
      sudo-shim.enable = true;
      persistentAuth.enable = true;
    };
  };
}
