{
  hosts = [
    "desktop"
    "framework"
  ];

  config =
    { pkgs, ... }:
    {
      hardware.amdgpu.initrd.enable = true;

      environment.systemPackages = with pkgs; [
        rocmPackages.rocm-smi
        rocmPackages.rocminfo
      ];
    };
}
