{
  description = "Common parts of NixOS configuration";

  inputs = {
    # Nix
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    flake-parts.url = "github:hercules-ci/flake-parts";

    # System configuration
    nix-darwin = {
      url = "github:LnL7/nix-darwin/nix-darwin-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Development
    nix-devtools = {
      url = "github:alekseysidorov/nix-devtools";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
      inputs.treefmt-nix.follows = "treefmt-nix";
    };
    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      flake-parts,
      ...
    }@inputs:
    flake-parts.lib.mkFlake
      {
        inherit inputs;
      }
      (
        { ... }:
        let
          inherit (inputs.nixpkgs) lib;

          # Build this repository's package namespace against a given package set.
          localPackagesFor =
            pkgs:
            lib.filesystem.packagesFromDirectoryRecursive {
              directory = ./pkgs;
              callPackage = lib.callPackageWith pkgs;
            };

          localOverlay = final: _prev: localPackagesFor final;

          # Expose an unstable package universe with the same common capabilities.
          unstableOverlay = final: _prev: {
            unstable = import inputs.nixpkgs-unstable {
              system = final.stdenv.hostPlatform.system;
              config = final.config;

              overlays = [
                inputs.nix-devtools.overlays.default
                localOverlay
              ];
            };
          };

          # Keep one canonical package-set extension for both the public overlay
          # and every platform module assembled into myCommon.
          defaultOverlay = lib.composeManyExtensions [
            inputs.nix-devtools.overlays.default
            localOverlay
            unstableOverlay
          ];

          flakeModule = flake-parts.lib.importApply ./modules inputs;

          # Repository-specific checks are intentionally outside the public modules.
          repositoryChecks = inputs.nix-devtools.lib.nixDevtools.flakeModulesFromDirectoryRecursive ./tests;
        in
        {
          systems = [
            "x86_64-linux"
            "aarch64-linux"
            "aarch64-darwin"
            "riscv64-linux"
          ];

          imports = [
            inputs.flake-parts.flakeModules.modules
            inputs.treefmt-nix.flakeModule
            inputs.nix-devtools.flakeModule
            flakeModule
          ]
          ++ repositoryChecks;

          flake = {
            inherit flakeModule;
            # Public package-set API for consumers that want the overlay directly.
            overlays.default = defaultOverlay;
          };

          perSystem =
            {
              config,
              system,
              ...
            }:
            let
              pkgs = import inputs.nixpkgs {
                inherit system;
                overlays = [
                  self.overlays.default
                ];
              };
              # Packages defined by this repository for the current system.
              localPackages = localPackagesFor pkgs;
              # Keep unsupported derivations out of flake package outputs.
              isSupportedPackage = package: lib.isDerivation package && lib.meta.availableOn pkgs package;
            in
            {
              _module.args.pkgs = pkgs;
              # Keep the complete package namespace available for consumers
              # that intentionally select packages outside this platform.
              legacyPackages = localPackages;
              # Only publish derivations supported on this system. This keeps
              # `nix flake check` from evaluating unsupported package outputs.
              packages = lib.filterAttrs (_: isSupportedPackage) localPackages // {
                # The opencode-dev bump runs on the machine that edits the
                # repository, so expose it from this system's evaluation even
                # where the Linux-only package itself is filtered out.
                update-opencode-dev = pkgs.opencode-dev-bin.passthru.updateScript;
              };
              # Build every package published for this system during checks.
              checks = config.packages;

              treefmt = {
                projectRootFile = "flake.nix";

                programs = {
                  nixfmt.enable = true;
                  taplo.enable = true;

                  # The Haskell `nixfmt` requires GHC, which cannot bootstrap on
                  # riscv64-linux. Use the Rust rewrite, which builds everywhere
                  # GHC does, while producing the same formatting.
                  nixfmt.package = pkgs.nixfmt-rs;
                };
              };

              gitHooks = {
                pre-commit = pkgs.writeNushellScript "pre-commit" ''
                  print "⚡️ Running pre-commit checks..."
                  nix build .#checks.${system}.treefmt -L
                '';

                pre-push = pkgs.writeNushellScript "pre-push" ''
                  print "⚡️ Running pre-push checks..."
                  nix flake check -L
                '';
              };
            };
        }
      );
}
