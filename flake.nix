{
  nixConfig = {
    extra-substituters = [ "https://stackage-infrastructure.cachix.org" ];
    extra-trusted-public-keys = [ "stackage-infrastructure.cachix.org-1:R3E1FYE8IKCNbUWCvVhsnlLJ4FC6onEQLhQX2kY0ufQ=" ];
  };

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.05";
  };

  outputs = inputs@{ self, ... }:
  let
    pkgs = import inputs.nixpkgs {
      system = "x86_64-linux"; overlays = [ self.overlays.this ];
    };
  in {

    overlays.this =
      let
        # Matches the source-repository-package in cabal.project.
        amazonkaSrc = pkgs: pkgs.fetchFromGitHub {
          owner = "brendanhay";
          repo = "amazonka";
          rev = "b46f66d53d1d6d40c94a68b9fab2d45fa9093062";
          hash = "sha256-Kh3lDSCfhB/t0pxECuOrcMZaNaB0T7tV1x22cLGqi3s=";
        };
        hsOverlay = pkgs: hself: hsuper:
          let
            # Tests are skipped: the service packages' suites need an
            # amazonka-test from the same revision.
            amazonkaPkg = name: subdir: args: pkgs.haskell.lib.compose.dontCheck
              (hself.callCabal2nix name "${amazonkaSrc pkgs}/${subdir}" args);
          in {
            amazonka = amazonkaPkg "amazonka" "lib/amazonka" {};
            amazonka-core = amazonkaPkg "amazonka-core" "lib/amazonka-core" {};
            amazonka-s3 = amazonkaPkg "amazonka-s3" "lib/services/amazonka-s3" {};
            amazonka-sso = amazonkaPkg "amazonka-sso" "lib/services/amazonka-sso" {};
            amazonka-sts = amazonkaPkg "amazonka-sts" "lib/services/amazonka-sts" {};

            # amazonka-core needs crypton's ram-based ByteArray API, so the
            # whole crypton/TLS stack moves to its ram-based releases.
            crypton = hself.crypton_1_1_2;
            crypton-x509 = hself.crypton-x509_1_9_0;
            crypton-x509-store = hself.crypton-x509-store_1_9_0;
            crypton-x509-system = hself.crypton-x509-system_1_9_0;
            crypton-x509-validation = hself.crypton-x509-validation_1_9_0;
            crypton-connection = hself.crypton-connection_0_4_6;
            tls = hself.tls_2_4_1;
            hpke = hself.hpke_0_1_0;
            http-client-tls = hself.http-client-tls_0_4_0;
            # Its tests download test vectors, which the build sandbox forbids.
            mlkem = pkgs.haskell.lib.compose.dontCheck
              (pkgs.haskell.lib.compose.markUnbroken hsuper.mlkem);
            hackage-mirror-tool = hself.callCabal2nix "hackage-mirror-tool" ./. {};
          };
      in final: prev: {
        myHaskellPackages = prev.haskellPackages.override {
          overrides = hsOverlay final;
        };
      };

    packages.x86_64-linux.default = self.packages.x86_64-linux.hackage-mirror-tool;
    packages.x86_64-linux.hackage-mirror-tool = pkgs.haskell.lib.justStaticExecutables pkgs.myHaskellPackages.hackage-mirror-tool;

    devShells.x86_64-linux.default = pkgs.myHaskellPackages.shellFor {
      packages = hpkgs: [ hpkgs.hackage-mirror-tool ];
      nativeBuildInputs = [ pkgs.cabal-install ];
    };
  };
}
