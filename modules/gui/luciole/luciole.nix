{
  tags = [ "gui" ];

  config =
    {
      inputs,
      lib,
      pkgs,
      system,
      ...
    }:
    let
      luciolePkg =
        assert lib.assertMsg (lib.versionOlder pkgs.luciole.version "1.4.0") "remove luciole flake";
        inputs.luciole.packages.${system}.default.overrideAttrs (o: {
          patches = (o.patches or [ ]) ++ [
            # fix(navigation): openIn* for directory symlinks
            (pkgs.fetchpatch {
              url = "https://github.com/iynaix/luciole/commit/c50757223693da603e8ab1bb954cb51a8681d58b.patch";
              hash = "sha256-SRikgYj2lt9fM47BR4qc73YB+kQSe82/zLQ/c7feiTg=";
            })
            # feat(ui): add setting to undim hidden files
            (pkgs.fetchpatch {
              url = "https://github.com/noctalia-dev/luciole/commit/33d45b2690cb2fca76c8036e6df7df97c67c347a.patch";
              hash = "sha256-1UVBhCXT1ZRliVqUnE/7vshU7ARVWifG6/wOkYGfJk4=";
            })
          ];
        });
    in
    {
      services.gvfs.enable = true;

      environment.systemPackages = [
        luciolePkg
      ];

      hj.xdg.config.files."luciole/config.toml".source = ./luciole.toml;

      xdg.portal = {
        enable = true;
        extraPortals = [
          luciolePkg
          pkgs.xdg-desktop-portal-gtk
        ];
        config.common = {
          "org.freedesktop.impl.portal.FileChooser" = [
            "luciole"
            "gtk"
          ];
        };
      };

      # custom scripts for luciole
      hj.xdg.data.files = {
        "luciole/scripts/Open in Yazi".source = lib.getExe (
          pkgs.writeShellApplication {
            name = "luciole-open-in-yazi";
            text = /* sh */ ''
              if [ "$#" -ge 1 ]; then
                exec kitty yazi "$1"
              fi
            '';
          }
        );
        "luciole/scripts/Bulk Rename".source = lib.getExe (
          pkgs.writeShellApplication {
            name = "luciole-bulk-rename";
            runtimeInputs = [
              pkgs.renameutils
            ];
            text = /* sh */ ''
              if [ "$#" -ge 1 ]; then
                exec kitty qmv --format destination-only "$@"
              fi
            '';
          }
        );
      };

      custom.persist = {
        home = {
          directories = [
            # folder preferences such as view mode and sort order
            ".local/state/luciole"
          ];
          cache.directories = [
            # thumbnail cache
            ".cache/thumbnails"
          ];
        };
      };
    };
}
