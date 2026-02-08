# This file pins a version of Nixpkgs which is used only for the repository's
# Haskell toolchain (and is thus independent of general tooling which may be
# pulled in by `direnv`). Specifically, it is geared towards providing a
# compiler (GHC) and set of base libraries that are capable of building
# fully-statically-linked binaries.

let
  # The pattern here is that we will pull a "vanilla" Nixpkgs pin and use an
  # overlay to add static-specific derivations (such as a GHC capable of
  # building fully-staticallly-linked binaries). Why do we even bother with a
  # "vanilla" Nixpkgs? Well, there are some tools in the Haskell toolchain that
  # don't have to be statically built (e.g. build-time tools that retrieve or
  # generate code, like `stack`, or `happy`). By pulling these from a "vanilla"
  # Nixpkgs pin, we should get packages which a. work more often than not and b.
  # are more frequently cached by standard Nixpkgs infrastructure.
  baseNixpkgs = builtins.fetchTarball {
    name = "nixos-25-11";

    # Update the "name" attribute if/when you change this
    url = https://github.com/NixOS/nixpkgs/archive/e576e3c9cf9bad747afcddd9e34f51d18c855b4e.tar.gz;

    # You can obtain an appropriate hash using
    # `nix-prefetch-url --unpack <url>`.
    sha256 = "17gb6yrxw0c2g3h7kvgkbn8w0jr7zj5ry9m0z6z3vkzfdws6lldn";
  };

  # `static-haskell-nix` is a repository maintained by @nh2 that documents and
  # implements the litany of tricks necessary to construct a Nix-Haskell
  # toolchain capable of building fully-statically-linked binaries. We are
  # generally only after the GHC derivation from that repository (since Bazel
  # will be building the rest), but we need it nonetheless (thanks, @nh2!). So
  # we pin a version here that exposes the GHC version we are interested in.
  staticHaskellNixpkgs = builtins.fetchTarball {
    url = https://github.com/nh2/static-haskell-nix/archive/99770fabb62c55a93d81eaaa161de159b678324e.tar.gz;
    sha256 = "0q5cc4my6i7j87b66av9yfim44nlhx16wk6y2yrnkl5lrln0ln1v";
  };

  # The `static-haskell-nix` repository contains several entry points for e.g.
  # setting up a project in which Nix is used solely as the build/package
  # management tool.
  staticHaskellPkgs =
    let
      p = import (staticHaskellNixpkgs + "/survey/default.nix") {
        compiler = "ghc984";
        useArchiveFilesForTemplateHaskell = true; # use `.a` files when evaluating TH, instead of `.so` files
        normalPkgs = import baseNixpkgs { overlays = [ ]; };
      };
    in
      p.pkgs;

  # With all the pins and imports done, it's time to build our overlay, in which
  # we are interested in:
  #
  # * Providing a GHC that is capable of building fully-statically-linked
  #   binaries.
  #
  # * Providing any system-level/C libraries and packages that we'll need that
  #   aren't already in the `static-haskell-nix` package set (see below for
  #   examples). These are the packages/libraries we'll link when building
  #   Haskell code that has e.g. C dependencies (think PostgreSQL, SSH2, etc.).
  #
  # We accomplish this by exposing the `static-haskell-nix` package set
  # wholesale as `staticHaskell` and extending _that_ with the things we need.
  # If you don't like this approach/would like to structure your Nix derivations
  # differently, feel free -- the only important bits are the leaf packages
  # (e.g. GHC, etc.) themselves.
  overlay = self: super: {
    staticHaskell = staticHaskellPkgs.extend (selfSH: superSH: {
      # A custom derivation that contains both static and dynamic libraries.
      # Note that setting `static = false` isn't sufficient as the derivation at
      # https://github.com/NixOS/nixpkgs/blob/master/pkgs/development/libraries/openssl/default.nix
      # will remove `.a` files in this case. Consequently we build with
      # `static = false` and then explicitly copy the static libraries _back in_
      # from the existing derivation (which sets `static = true`).
      openssl_both =
        (superSH.openssl.overrideAttrs (old: {
          postInstall = ''
            ${old.postInstall}

            cp ${superSH.openssl.out}/lib/*.a $out/lib
          '';
        })).override {
          static = false;
        };

      # Ignore failing collate.icu.utf8 and foreign regression tests.
      # This approach is copied from PostgREST, see https://github.com/PostgREST/postgrest/pull/2002/files#diff-72929db01d3c689277a1e7777b5df1dbbb20c5de41d1502ff8ac6b443a4e74c6R45
      postgresql = (superSH.postgresql_14.overrideAttrs (old: { dontDisableStatic = true; doCheck = false; })).override {
        # We need libpq, which does not need systemd, and systemd doesn't currently build with musl.
        enableSystemd = false;
        # Kerberos is problematic on static:
        #     configure: error: could not find function 'gss_init_sec_context' required for GSSAPI
        gssSupport = false;
      };

      # This removes unnecessary libraries (and library dependencies), leaving
      # only the static binary, which massively reduces the size of the output.
      haskell-language-server =
        superSH.haskell-language-server.override {
          dynamic = false;
          haskell = superSH.haskell;
          haskellPackages = superSH.haskellPackages;
          supportedGhcVersions = [ "98" ];
          supportedFormatters = [ "ormolu" ];
        };

    });
  };

in
  args@{ overlays ? [], ... }:
    import baseNixpkgs (args // {
      overlays = [overlay] ++ overlays;
    })
