{
  packages =
    { inputs, pkgs, ... }:
    {
      neovim-iynaix = pkgs.callPackage (
        {
          dots ? null,
          host ? "desktop",
        }:
        (inputs.nvf.lib.neovimConfiguration {
          inherit pkgs;
          modules = [
            ./_settings.nix
            ./_keymaps.nix
          ];
          extraSpecialArgs = { inherit dots host; };
        }).neovim
      ) { };
    };

  config =
    {
      host,
      lib,
      pkgs,
      user,
      ...
    }:
    let
      customNeovim = pkgs.custom.neovim-iynaix.override {
        inherit host;
        dots = "/persist/home/${user}/projects/dotfiles";
      };
    in
    {
      environment = {
        systemPackages = [
          customNeovim
        ];
      };

      xdg = {
        mime = {
          defaultApplications = {
            "text/plain" = "org.neovim.nvim.desktop";
            "text/markdown" = "org.neovim.nvim.desktop";
            "text/x-nix" = "org.neovim.nvim.desktop";
            "application/x-shellscript" = "org.neovim.nvim.desktop";
            "application/xml" = "org.neovim.nvim.desktop";
          };
          addedAssociations = {
            "text/csv" = "org.neovim.nvim.desktop";
          };
        };
      };

      custom.programs.print-config = rec {
        neovim = /* sh */ "nvf-print-config | ${lib.getExe pkgs.stylua} --indent-type Spaces --indent-width 2 - | moor --lang lua";
        nvf = neovim;
        nvim = neovim;
      };

      custom.persist = {
        home.directories = [
          ".local/share/nvim" # data directory
          ".local/state/nvim" # persistent session info
          # ".supermaven"
          # ".local/share/supermaven"
        ];
      };
    };
}
