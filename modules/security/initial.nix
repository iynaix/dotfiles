# loosens auth requirements for initial install after boot
# NOTE: this file is **NOT** included for default installs
{
  tags = [ "initial" ];

  config = { lib, user, ... }: {
    users.users = {
      root.initialPassword = "password";
      ${user}.initialPassword = "password";
    };

    security.pam = {
      u2f.enable = lib.mkForce false;

      services = {
        login = {
          u2f.enable = lib.mkForce false;
          unixAuth = lib.mkForce true;
        };
        sudo = {
          u2f.enable = lib.mkForce false;
          unixAuth = lib.mkForce true;
        };
        polkit-1 = {
          u2f.enable = lib.mkForce false;
          unixAuth = lib.mkForce true;
        };
      };
    };
  };
}
