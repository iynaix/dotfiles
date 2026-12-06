{
  config =
    {
      lib,
      pkgs,
      ...
    }:
    {
      boot =
        # cryptenroll: Support tpm2+fido2 enrollment
        # https://github.com/systemd/systemd/commit/5a0e8e094ca66a6d2c2de1127e8c15bdd912988
        assert lib.assertMsg (lib.versionOlder pkgs.systemd.version "263")
          "re-investigate ZFS LUKS + FIDO2 setup, now that systemd-cryptenroll actually has some fucking feedback";
        {
          # always allow booting from usb
          initrd.availableKernelModules = [ "uas" ];
          loader = {
            efi = {
              canTouchEfiVariables = true;
              efiSysMountPoint = "/boot";
            };
            timeout = 3;

            limine = {
              enable = true;
              # hide the ugly semi-transparent box
              extraConfig = ''
                editor_enabled: yes
                term_background: FF000000
                term_background_bright: FF000000
              '';
            };
          };
          supportedFilesystems.ntfs = true;
        };

      services.bootvine.enable = true;

      # faster boot times
      systemd.services.NetworkManager-wait-online.wantedBy = lib.mkForce [ ];

      # reduce journald logs
      services.journald.settings.Journal.SystemMaxUse = "50M";
    };
}
