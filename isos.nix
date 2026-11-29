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
                ++ (with self.packages.${pkgs.stdenv.hostPlatform.system}; [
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

            programs = {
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
              ./modules/id_rsa.pub
              ./modules/id_ed25519.pub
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
          { pkgs, ... }: {
            environment.systemPackages = [
              self.packages.${pkgs.stdenv.hostPlatform.system}.kitty
            ];

            environment.etc = {
              # disable kwallet
              "kwalletrc".text = ''
                [Wallet]
                Enabled=false
                First Use=false
              '';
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
  cosmic-iso = mkIso "installation-cd-graphical-calamares-cosmic";
}
