{
  tags = [ "gui" ];

  config =
    { user, ... }:
    {
      services.accounts-daemon.enable = true;

      # setup user avatar
      systemd.tmpfiles.settings = {
        "iynaix-user-avatar"."/var/lib/AccountsService/users/${user}"."f+" = {
          mode = "0600";
          user = "root";
          group = "root";
          argument = ''
            [User]
            Icon=${./avatar.png}
          '';
        };
      };
    };
}
