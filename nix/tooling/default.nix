# This file pins a version of Nixpkgs which is used only for "tooling", which is
# the term we give to programs which we'd like available in our `PATH` through
# `direnv`. This list should generally not include anything used to _actually
# build code_ other than e.g. `bazel` itself -- such toolchains/library sets
# etc. should probably be pinned in their own language-specific Nix derivations.
# See `nix/haskell/default.nix` for an example of this.

let
  # The version of Nixpkgs we will pin for our tooling.
  baseNixpkgs = builtins.fetchTarball {
    name = "nixos-25-11";

    # Update the "name" attribute if/when you change this
    url = https://github.com/NixOS/nixpkgs/archive/e576e3c9cf9bad747afcddd9e34f51d18c855b4e.tar.gz;

    # You can obtain an appropriate hash using
    # `nix-prefetch-url --unpack <url>`.
    sha256 = "17gb6yrxw0c2g3h7kvgkbn8w0jr7zj5ry9m0z6z3vkzfdws6lldn";
  };

  # Required for Bazel 6
  nixos-25-05 = builtins.fetchTarball {
    name = "nixos-25-05";
    url = https://github.com/NixOS/nixpkgs/archive/11cb3517b3af6af300dd6c055aeda73c9bf52c48.tar.gz;
    sha256 = "1915r28xc4znrh2vf4rrjnxldw2imysz819gzhk9qlrkqanmfsxd";
  };

  # If you need a different version or a custom build of a tool, or perhaps a
  # tool that isn't in Nixpkgs, an overlay can be a good way to bring it into
  # the package set. This repository doesn't include any examples of such tools
  # but you might find the pattern useful.
  overlay = self: super: {
    # We replace bazel 6 with the version from 25.05
    bazel_6 = (import nixos-25-05 {}).bazel_6;
  };

in
  args@{ overlays ? [], ... }:
    import baseNixpkgs (args // {
      overlays = [overlay] ++ overlays;
    })
