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

    # netlify-cli: 23.15.0 -> 27.33.0
    # https://github.com/NixOS/nixpkgs/pull/607840
    (patcher.fetchpatch {
      url = "https://github.com/NixOS/nixpkgs/commit/89a1b3885457e3e738e1e37eafa5aa319267e503.patch";
      hash = "sha256-L72HF6z00ct2B/LOe5z1yMDsA8avRD8pSMPA5IqR5uE=";
    })

    # rclip: 4.1.3 -> 5.1.6
    # https://github.com/NixOS/nixpkgs/pull/605665
    (patcher.fetchpatch {
      url = "https://github.com/NixOS/nixpkgs/commit/28da833cfcc7e34d321b138244fadab7b70641dc.patch";
      hash = "sha256-9BjBTuwUBkuwalp4QdDzi5ek+vVlGY5c49iULBwrhHA=";
    })
  ];

  wrappers = [
    # expose options used to build each wrapped package
    ./patches/nix-wrappers-expose-options.patch
  ];
}
