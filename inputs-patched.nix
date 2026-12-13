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
  ];

  wrappers = [
    # expose options used to build each wrapped package
    ./patches/nix-wrappers-expose-options.patch
  ];
}
