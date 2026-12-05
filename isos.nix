# ISOs can be built with `nix build ".#nixosConfigurations.<HOST>.config.system.build.isoImage"`
# ISOs can be quickly tested with `nixos-rebuild build-vm --flake .#<HOST>`

{
  inputs,
  lib,
  self,
  ...
}:
let
  system = "x86_64-linux";
  repo_url = "https://raw.githubusercontent.com/iynaix/dotfiles";
  mkIso =
    isoPath:
    # use the lib from the nixpkgs passed in, so the nixos version will be correct
    inputs.nixpkgs.lib.nixosSystem {
      inherit system;

      modules = [
        "${inputs.nixpkgs}/nixos/modules/installer/cd-dvd/${isoPath}.nix"
        (
          { config, pkgs, ... }:
          let
            pkgsCustom = self.packages.${pkgs.stdenv.hostPlatform.system};
          in
          {
            # add memtest to the boot menu
            boot.loader.grub.memtest86.enable = true;
            isoImage.makeBiosBootable = true;

            # silence warning for 25.11
            boot.zfs.forceImportRoot = false;

            environment = {
              systemPackages =
                with pkgs;
                [
                  (pkgs.writeShellApplication {
                    name = "iynaixos-install";
                    runtimeInputs = [ pkgs.curl ];
                    text = # sh
                      "sh <(curl -L ${repo_url}/main/install.sh)";
                  })
                  (pkgs.writeShellApplication {
                    name = "iynaixos-recover";
                    runtimeInputs = [ pkgs.curl ];
                    text = # sh
                      "sh <(curl -L ${repo_url}/main/recover.sh)";
                  })
                  (pkgs.writeShellApplication {
                    name = "iynaixos-reinstall";
                    runtimeInputs = [ pkgs.curl ];
                    text = # sh
                      "sh <(curl -L ${repo_url}/main/recover.sh)";
                  })
                ]
                ++ (with pkgsCustom; [
                  # custom packages
                  bat
                  batman
                  btop
                  eza
                  moor
                  nattr
                  ndepends
                  neovim-iynaix
                  nwhich
                  ripgrep
                  tree
                  yazi
                ]);

              variables = {
                EDITOR = "nvim";
                VISUAL = "nvim";
                PAGER = "moor";
                NIXPKGS_ALLOW_UNFREE = "1";
              };

              shellAliases = {
                cat = "bat";
                ccat = "command cat";
                ls = "eza";
                ll = "eza -l";
                la = "eza -a";
                lla = "eza -la";
                y = "yazi";
                nano = "nvim";
                neovim = "nvim";
                v = "nvim";
              };

              # do not autostart calameres, delete after the system path is setup
              extraSetup = ''
                rm -f $out/etc/xdg/autostart/calamares.desktop
              '';
            };

            # use nmtui instead of wpa_supplicant for minimal iso
            # networking.wireless.enable = false;
            networking.networkmanager.enable = true;

            # update greeting for iso to suggest networkmanager
            services.getty.helpLine = lib.mkForce (
              ''
                The "nixos" and "root" accounts have empty passwords.

                To log in over ssh you must set a password for either "nixos" or "root"
                with `passwd` (prefix with `sudo` for "root"), or add your public key to
                /home/nixos/.ssh/authorized_keys or /root/.ssh/authorized_keys.

                If you need a wireless connection, use `nmtui`.
              ''
              + lib.optionalString config.services.xserver.enable ''
                Type `sudo systemctl start display-manager' to
                start the graphical user interface.
              ''
            );

            # set fish as the default shell
            users.users.nixos.shell = pkgsCustom.fish;

            programs = {
              fish = {
                enable = true;
                package = pkgsCustom.fish;
              };
              # bye bye nano
              nano.enable = false;
              nh.enable = true;
            };

            # bye bye xterm
            services.xserver.excludePackages = [ pkgs.xterm ];

            # enable SSH in the boot process.
            services.openssh = {
              enable = true;
              # disable password auth
              settings = {
                PasswordAuthentication = false;
                KbdInteractiveAuthentication = false;
              };
            };
            systemd.services.sshd.wantedBy = lib.mkForce [ "multi-user.target" ];
            users.users.root.openssh.authorizedKeys.keyFiles = [
              ./modules/security/id_ed25519_sk-yk-5a-nano-2026-12-05.pub
              ./modules/security/id_ed25519_sk-yk-5c-2026-12-05.pub
              ./modules/security/id_ed25519_sk-yk-5c-nfc-alpha-2026-12-05.pub
              ./modules/security/id_ed25519_sk-yk-5c-nfc-beta-2026-12-05.pub
            ];

            # quality of life
            nix = {
              package = pkgs.nixVersions.latest;
              settings = {
                experimental-features = [
                  "nix-command"
                  "flakes"
                  "pipe-operators"
                ];
                substituters = [
                  "https://nix-community.cachix.org"
                ];
                trusted-public-keys = [
                  "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
                ];
              };
            };

            # following configuration is used only when building VMs with build-vm
            virtualisation.vmVariant = {
              virtualisation = {
                diskSize = 1024 * 20; # in MiB
                memorySize = 1024 * 16; # in MiB
                cores = 8;
              };
            };
          }
        )
      ]
      ++
        # for the plasma iso
        (lib.optional (lib.hasInfix "plasma" isoPath) (
          { pkgs, ... }:
          let
            pkgsCustom = self.packages.${pkgs.stdenv.hostPlatform.system};
            openDotfiles = pkgs.symlinkJoin {
              name = "dotfiles";
              paths = [
                (pkgs.writeShellScriptBin "open-dotfiles" ''
                  # Finds first executable browser in a colon-separated list.
                  # (see how xdg-open defines BROWSER)
                  browser="$(
                    IFS=: ; for b in $BROWSER; do
                      [ -n "$(type -P "$b" || true)" ] && echo "$b" && break
                    done
                  )"
                  if [ -z "$browser" ]; then
                    browser="$(type -P xdg-open || true)"
                    if [ -z "$browser" ]; then
                      browser="${pkgs.w3m-nographics}/bin/w3m"
                    fi
                  fi
                  exec "$browser"  "https://github.com/iynaix/dotfiles";
                '')
                (pkgs.makeDesktopItem {
                  name = "dotfiles";
                  desktopName = "dotfiles";
                  genericName = "dotfiles";
                  comment = "View iynaix's dotfiles in a web browser";
                  icon = "nix-snowflake";
                  exec = "open-dotfiles";
                  categories = [ "System" ];
                })
              ];
            };
          in
          {
            environment.systemPackages = [
              pkgsCustom.kitty
              openDotfiles
              # autostart kitty
              (pkgs.makeAutostartItem {
                name = "kitty";
                package = pkgsCustom.kitty;
              })
            ];

            # add kitty shortcut to desktop
            systemd.tmpfiles.settings."10-installer-desktop" = {
              "/home/nixos/Desktop/kitty.desktop"."L+".argument =
                "${pkgs.kitty}/share/applications/kitty.desktop";
              "/home/nixos/Desktop/dotfiles.desktop"."L+".argument =
                "${openDotfiles}/share/applications/dotfiles.desktop";
            };

            environment.etc = {
              # disable kwallet
              "kwalletrc".text = ''
                [Wallet]
                Enabled=false
                First Use=false
              '';
            };

            programs.dconf = {
              enable = true;
              profiles.user.databases = [
                {
                  settings = {
                    # gtk related settings
                    "org/gnome/desktop/interface" = {
                      color-scheme = "prefer-dark"; # set dark theme (for firefox etc)
                    };
                  };
                }
              ];
            };

            # huge space savings
            services.speechd.enable = lib.mkForce false;

            systemd.user.services.init-plasma-darkmode = lib.mkIf (lib.hasInfix "plasma" isoPath) {
              description = "Apply Breeze Dark theme on Plasma startup";
              wantedBy = [ "graphical-session.target" ];
              partOf = [ "graphical-session.target" ];

              # Ensure plasma-apply tools are available in the path
              path = [ pkgs.kdePackages.plasma-workspace ];

              script = ''
                # Wait for the Wayland socket to be available (max ~30 seconds)
                for i in $(seq 1 30); do
                  if [ -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ]; then
                    break
                  fi
                  sleep 1
                done

                sleep 1

                plasma-apply-desktoptheme breeze-dark
              '';
            };
          }
        ));
    };
in
{
  kde-iso = mkIso "installation-cd-graphical-calamares-plasma6";
  minimal-iso = mkIso "installation-cd-minimal-combined";
  # cosmic-iso = mkIso "installation-cd-graphical-calamares-cosmic";
}
