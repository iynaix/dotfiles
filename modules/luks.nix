{
  enabled = false;

  tags = [ "laptop" ];

  config = { lib, ... }: {
    boot.initrd.luks.devices = {
      cryptroot = {
        device = "/dev/disk/by-label/NIXLUKS";
        crypttabExtraOpts = [
          "fido2-device=auto"
          "token-timeout=${toString (5 * 60)}"
        ];
      };
    };

    boot.zfs.devNodes = lib.mkForce "/dev/mapper";
  };
}
