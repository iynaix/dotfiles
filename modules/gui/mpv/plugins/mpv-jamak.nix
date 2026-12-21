{
  packages =
    { pkgs, ... }:
    let
      drv =
        {
          lib,
          fetchFromGitHub,
          mpvScripts,
          configLua ? "",
        }:
        mpvScripts.buildLua rec {
          pname = "mpv-jamak";
          version = "0.6.0";

          src = fetchFromGitHub {
            owner = "arrufat";
            repo = "mpv-jamak";
            tag = version;
            hash = "sha256-8IwRWOBJOK3B49nMaP137dONX2uDB4xGhxWBuHW/DUQ=";
          };

          dontBuild = true;

          scriptPath = "main.lua";

          postInstall = lib.optionalString (configLua != "") ''
            mkdir -p $out/share/mpv/script-opts
            cat << 'EOF' > $out/share/mpv/script-opts/jamak.conf
            ${configLua}
            EOF
          '';

          meta = {
            description = "Interactive OpenSubtitles downloader for mpv in pure Lua, zero dependencies";
            homepage = "https://github.com/arrufat/mpv-jamak";
          };
        };
    in
    {
      mpv-jamak = pkgs.callPackage drv { };
    };
}
