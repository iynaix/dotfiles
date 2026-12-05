{
  hosts = [ "desktop" ];

  config =
    { config, user, ... }:
    {
      # allow syncoid to ssh into NAS
      users.users = {
        syncoid.openssh.authorizedKeys.keyFiles = [
          ../security/id_ed25519_sk-yk-5a-nano-2026-12-05.pub
          ../security/id_ed25519_sk-yk-5c-2026-12-05.pub
          ../security/id_ed25519_sk-yk-5c-nfc-alpha-2026-12-05.pub
          ../security/id_ed25519_sk-yk-5c-nfc-beta-2026-12-05.pub
        ];
      };

      # sync zfs to NAS on desktop
      services.syncoid = {
        enable = true;

        # 23:14 daily
        interval = "*-*-* 23:14:00";

        commands."truenas" = {
          source = "zroot/persist";
          target = "root@${user}-nas:NAS/desktop-backup";
          extraArgs = [
            "--no-sync-snap"
            "--delete-target-snapshots"
          ];
          localSourceAllow = config.services.syncoid.localSourceAllow ++ [ "mount" ];
          localTargetAllow = config.services.syncoid.localTargetAllow ++ [ "destroy" ];
        };
      };

      # persist syncoid .ssh
      custom.persist = {
        root.directories = [ "/var/lib/syncoid" ];
      };
    };
}
