# NOTE: file is not named inputs.nix as that causes tack to ignore the .tack directory!

unpatchedInputs:
let
  patcher = unpatchedInputs.nixpkgs.legacyPackages.x86_64-linux.callPackage ./patcher.nix { };
in
patcher.patch unpatchedInputs {
  # for multiple commits:
  # https://github.com/USER/REPO/compare/EARLIER_OR_TOP_COMMIT~1..LATEST_OR_BOTTOM_COMMIT.patch

  nixpkgs = [
    # always allow unfree, i dgaf
    ./patches/allow-unfree.patch

    # nixos/noctalia-greeter: support autologin
    # https://github.com/NixOS/nixpkgs/pull/560780
    (patcher.fetchpatch {
      url = "https://github.com/NixOS/nixpkgs/commit/477a86df848b03eef447a06f0fd505ed2f10375d.patch";
      hash = "sha256-GeCd7EPZwvP79tc9Ss2hD/WIOfq/7XSo27WLn/z+2HQ=";
    })

    # zfs_2_4: 2.4.4 -> 2.4.5
    (patcher.fetchpatch {
      url = "https://github.com/NixOS/nixpkgs/pull/597283.patch";
      hash = "sha256-5S5zuY4H5AL0+aUtI0ZNVTD+YRV5uCfPPK17Jbc6Spc=";
    })
  ];

  wrappers = [
    # expose options used to build each wrapped package
    ./patches/nix-wrappers-expose-options.patch
  ];
}
