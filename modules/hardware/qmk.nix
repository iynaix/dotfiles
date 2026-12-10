{
  hosts = [ "desktop" ];

  packages = { pkgs, ... }: {
    svalboard-udev-rules = pkgs.writeTextDir "lib/udev/rules.d/60-svalboard.rules" ''
      KERNEL=="hidraw*", SUBSYSTEM=="hidraw", ATTRS{idVendor}=="303a", ATTRS{idProduct}=="404[4-9a-d]", MODE="0660", TAG+="uaccess"
    '';
  };

  config = { pkgs, ... }: {
    hardware.keyboard.qmk.enable = true;
    # NOTE: via / vial can be run with nix run / nix shell

    # svalboard support
    services.udev.packages = [
      pkgs.custom.svalboard-udev-rules
    ];
  };
}
