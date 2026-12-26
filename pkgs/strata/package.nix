# Strata package set: the control runtime, the GPU engine components, and the
# strata-cli aggregate that wraps the control binary with packaged engines.
#
# Engines are shipped inside the store and linked into the user's component
# directory by the wrapper at run time, because Strata's integrity check
# rejects symlinked component files that live outside the store.
#
# The control runtime and the engine components version and ship
# independently, so there is no single release tag that describes the whole
# package. Every archive below therefore carries its own absolute URL; the
# versions are derived from those URLs rather than threaded through as a
# shared constant.
{
  callPackage,
  lib,
  makeWrapper,
  runCommand,
  stdenvNoCC,
  symlinkJoin,
  writeShellScript,
}:
let
  inherit (lib)
    optionals
    ;

  # Engine availability follows the host platform: the ROCm (HIP) engines ship
  # only for Linux x86_64, the Metal engine only for Apple Silicon.
  isRocmPlatform = stdenvNoCC.hostPlatform.isLinux && stdenvNoCC.hostPlatform.isx86_64;
  isMetalPlatform = stdenvNoCC.hostPlatform.isDarwin && stdenvNoCC.hostPlatform.isAarch64;

  # The CLI release the aggregate is cut from; the individual components carry
  # their own versions in their URLs.
  version = "0.2.44";

  control = callPackage ./control.nix { };
  mkEngine = callPackage ./engine.nix { };

  # Engine definitions are platform-independent; whether an engine is selected
  # is decided by the rocmSupport/metalSupport defaults (the platform predicates)
  # and enforced by the asserts below, so the definitions carry no platform gate.

  # ROCm engine archives keyed by the GPU variant Strata reports for them;
  # the table is the only place a variant exists, so the default variant list
  # and the unknown-variant check both derive from it.
  rocmReleases = {
    halo = {
      url = "https://github.com/Niko1221/Strata/releases/download/v0.2.42/strata-engine-0.1.94-linux-x86_64-hip-halo.tar.gz";
      hash = "sha256-wgILTXhi8XoIYCQgPJtC1WrOoem6NYojaC4OlX+hL5I=";
    };
    rx6000 = {
      url = "https://github.com/Niko1221/Strata/releases/download/v0.2.42/strata-engine-0.1.94-linux-x86_64-hip-rx6000.tar.gz";
      hash = "sha256-sOVaAYhz1pPjzbCC07TfUzxd3GYiNYMOF4TljH+EFjQ=";
    };
    rx7900 = {
      url = "https://github.com/Niko1221/Strata/releases/download/v0.2.42/strata-engine-0.1.94-linux-x86_64-hip-rx7900.tar.gz";
      hash = "sha256-Jmfah1MgvCsiw1XBgygFrN1s1O6YEznoVRNVxDRJr2s=";
    };
    rx9070 = {
      url = "https://github.com/Niko1221/Strata/releases/download/v0.2.42/strata-engine-0.1.94-linux-x86_64-hip-rx9070.tar.gz";
      hash = "sha256-y+To745YpSm88fC/d0Uovwmqe1hVfJ5ZRfDRlOCzoQc=";
    };
  };

  rocmEngines = lib.mapAttrs (
    variant:
    { url, hash }:
    mkEngine {
      backend = "hip";
      platform = "linux-x86_64";
      inherit
        url
        hash
        variant
        ;
    }
  ) rocmReleases;

  metalEngine = mkEngine {
    backend = "metal";
    platform = "macos-arm64";
    url = "https://github.com/Niko1221/Strata/releases/download/v0.2.42/strata-engine-0.1.94-macos-arm64-metal.tar.gz";
    hash = "sha256-TXoZltAKz/KrKRdFyIsyFQerxFinaIkIjLpobcbUUks=";
  };

  defaultRocmVariants = builtins.attrNames rocmReleases;

  # The wrapper links packaged engines into the user's component directory at
  # run time; the rules live in their own script because they are not trivial.
  linkComponents = writeShellScript "strata-link-components" (builtins.readFile ./link-components.sh);

  mkPackage =
    {
      rocmSupport ? isRocmPlatform,
      metalSupport ? isMetalPlatform,
      rocmVariants ? defaultRocmVariants,
    }:
    let
      # Reject requested variants the package set does not know about.
      unknownVariants = optionals rocmSupport (
        lib.subtractLists (builtins.attrNames rocmEngines) rocmVariants
      );

      # The engines that go into this aggregate: the selected ROCm variants
      # plus the Metal engine when it is available and enabled.
      selectedEngines =
        optionals rocmSupport (map (variant: rocmEngines.${variant}) rocmVariants)
        ++ optionals metalSupport [ metalEngine ];

      # Engines merge into $out through symlinkJoin's paths; the wrapper only
      # relinks them into the user's component directory at run time.
      paths = [ control ] ++ selectedEngines;

      # Replace the bare control binary with a wrapper that first links the
      # packaged engines into the user's component directory.
      postBuild = ''
        rm "$out/bin/strata"
        makeWrapper ${control}/bin/strata "$out/bin/strata" \
          --run "exec ${linkComponents} ${placeholder "out"}/share/strata/components/engine"
      '';

      package = symlinkJoin {
        name = "strata-cli-${version}";
        inherit paths postBuild;
        nativeBuildInputs = [ makeWrapper ];

        passthru = {
          inherit
            metalSupport
            rocmSupport
            rocmVariants
            selectedEngines
            ;

          # Bump the pinned control and engine archives from the stable feed.
          updateScript = ./update-strata.nu;

          # Running the wrapper must link the packaged engines into a fresh
          # component directory as store symlinks; the check lives in its own
          # script so the Nix expression stays wiring only.
          tests = {
            engine-linked = runCommand "strata-cli-engine-test" { } ''
              export STRATA_BIN=${package}/bin/strata
              ${builtins.readFile ./engine-linked-test.sh}
              touch "$out"
            '';
          };
        };

        meta = {
          description = "Strata Terminal CLI with packaged GPU engines";
          homepage = "https://github.com/Niko1221/Strata";
          changelog = "https://github.com/Niko1221/Strata/releases/tag/v${version}";
          license = lib.licenses.mit;
          mainProgram = "strata";
          platforms = [
            "x86_64-linux"
            "aarch64-darwin"
          ];
        };
      };
    in
    # Override contracts: each engine family is gated to the platform that
    # ships it, and requested ROCm variants must exist in the package set.
    assert lib.assertMsg (rocmSupport -> isRocmPlatform) "rocmSupport requires x86_64-linux";
    assert lib.assertMsg (metalSupport -> isMetalPlatform) "metalSupport requires aarch64-darwin";
    assert lib.assertMsg (
      unknownVariants == [ ]
    ) "unknown rocmVariants: ${lib.concatStringsSep ", " unknownVariants}";
    package;
in
{
  inherit
    control
    mkPackage
    isRocmPlatform
    isMetalPlatform
    ;
  engines = {
    rocm = rocmEngines;
    metal = metalEngine;
  };
  rocmVariants = defaultRocmVariants;
}
