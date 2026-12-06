{ user, ... }: {
  services.openssh = {
    enable = true;
    # disable password auth
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
    };
  };

  # disable as it swallows the yubikey prompt for ssh-agent
  services.gnome.gcr-ssh-agent.enable = false;

  programs.ssh = {
    # use instead of gcr-ssh-agent to show the yubikey prompt
    startAgent = true;
    extraConfig = ''
      Host github.com
        User ${user}
        IdentitiesOnly yes
        IdentityFile /persist/home/${user}/.ssh/id_ed25519_sk-yk-5a-nano-2026-12-05
        IdentityFile /persist/home/${user}/.ssh/id_ed25519_sk-yk-5c-2026-12-05
        IdentityFile /persist/home/${user}/.ssh/id_ed25519_sk-yk-5c-nfc-alpha-2026-12-05
        IdentityFile /persist/home/${user}/.ssh/id_ed25519_sk-yk-5c-nfc-beta-2026-12-05
    '';
  };

  users.users =
    let
      keyFiles = [
        ./id_ed25519_sk-yk-5a-nano-2026-12-05.pub
        ./id_ed25519_sk-yk-5c-2026-12-05.pub
        ./id_ed25519_sk-yk-5c-nfc-alpha-2026-12-05.pub
        ./id_ed25519_sk-yk-5c-nfc-beta-2026-12-05.pub
      ];
    in
    {
      root.openssh.authorizedKeys.keyFiles = keyFiles;
      ${user}.openssh.authorizedKeys.keyFiles = keyFiles;
    };

  custom.persist = {
    root = {
      directories = [
        "/etc/ssh"
      ];
    };
    home = {
      directories = [
        ".ssh"
      ];
    };
  };
}
