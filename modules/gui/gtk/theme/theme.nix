{
  tags = [ "gui" ];

  config =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      options.custom = {
        gtk = {
          theme = {
            package = lib.mkOption {
              type = lib.types.package;
              default = pkgs.adw-gtk3;
              description = "Package providing the theme.";
            };

            name = lib.mkOption {
              type = lib.types.str;
              default = "adw-gtk3";
              description = "The name of the theme within the package.";
            };
          };
        };
      };

      config = {
        environment.systemPackages = [
          config.custom.gtk.theme.package
        ];
      };
    };
}
