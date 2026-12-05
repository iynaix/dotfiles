{
  enabled = false;

  config = { user, ... }: {
    programs.gnupg.agent = {
      enable = true;
      enableSSHSupport = true;
    };

    environment.variables = {
      GNUPGHOME = "/home/${user}/.local/share/.gnupg";
    };

    custom.persist = {
      home = {
        directories = [
          ".local/share/.gnupg"
        ];
      };
    };
  };
}
