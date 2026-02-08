# This file pulls together the `tooling` Nixpkgs pin and some specific parts of
# the language toolchain pings (e.g. `haskell`) to produce a `nix-shell` that is
# useful for development (e.g. that has `bazel`, `docker`, `psql`,
# `haskell-language-server`, etc.). This can either be used with `nix-shell`
# explicitly or implicitly through `direnv` (for which there is also a
# configuration file in this repository).

{ pkgs ? import ./tooling {} }:

with pkgs;

let
  haskellTooling = import ./haskell {};
in
  pkgs.mkShell {
    buildInputs = [
      # General-purpose tooling
      bazel_6
      docker
      git
      go
      nix
      postgresql
      python3

      # Language-specific tooling (separate pins)
      haskellTooling.staticHaskell.ghc
      # haskellTooling.staticHaskell.haskell-language-server
    ];

    # SSL certificates hygiene so that commands like `git` and `nix` work inside
    # a pure shell that would not have access to globally-instead SSL
    # certificates and the like.
    GIT_SSL_CAINFO = "${cacert}/etc/ssl/certs/ca-bundle.crt";
    NIX_SSL_CERT_FILE = "${cacert}/etc/ssl/certs/ca-bundle.crt";
    SSL_CERT_FILE = "${cacert}/etc/ssl/certs/ca-bundle.crt";
  } // (if stdenv.isLinux then {
    # Locale-setting hygiene so that pure shells work sensibly.
    LOCALE_ARCHIVE = "${pkgs.glibcLocales}/lib/locale/locale-archive";
  } else {
  })
