{
  tags = [ "gui" ];

  config =
    { pkgs, user, ... }:
    {
      environment.systemPackages = [ pkgs.zed-editor ];

      # create directory for trash
      systemd.tmpfiles.settings = {
        "iynaix-create-persist-trash"."/persist/.Trash-1000".D = {
          mode = "0700";
          inherit user;
          group = "users";
        };
      };

      custom.persist = {
        home.directories = [
          ".cache/zed"
          ".config/zed"
          ".local/share/zed"
        ];
      };
    };
}
