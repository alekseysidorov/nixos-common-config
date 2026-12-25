{
  fetchurl,
  lib,
  stdenvNoCC,
}:
let
  system = stdenvNoCC.hostPlatform.system;
  # Control runtime archive per host system. Platforms outside this list are
  # filtered out of the flake's package set by availableOn, before src is ever
  # needed, so the table is indexed directly. Each entry carries its own
  # absolute URL: the control and engine components version and ship
  # independently, so a single release tag cannot describe both.
  releases = {
    "x86_64-linux" = {
      url = "https://github.com/Niko1221/Strata/releases/download/v0.2.44/strata-control-0.1.96-linux-x86_64.tar.gz";
      hash = "sha256-RO1lfSk30Yww2TRhZCnrgEVbACLOf5ywHcdxmmW/3Ig=";
    };
    "aarch64-darwin" = {
      url = "https://github.com/Niko1221/Strata/releases/download/v0.2.44/strata-control-0.1.96-macos-arm64.tar.gz";
      hash = "sha256-7Jc8bjUibqyh4wn1XROMJ8/ZPlNveeouULQEVnV85PA=";
    };
  };
  release = releases.${system};
  # The archive is named strata-control-<version>-<platform>.tar.gz; derive the
  # version from the URL so the two never drift apart.
  archive = builtins.baseNameOf release.url;
  version = lib.head (
    lib.splitString "-" (lib.removeSuffix ".tar.gz" (lib.removePrefix "strata-control-" archive))
  );
in
stdenvNoCC.mkDerivation {
  pname = "strata-control";
  inherit version;
  src = fetchurl release;

  dontUnpack = true;
  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall
    install -d "$out"
    tar -xzf "$src" -C "$out"
    runHook postInstall
  '';

  meta = {
    description = "Strata Terminal Control runtime";
    homepage = "https://github.com/Niko1221/Strata";
    license = lib.licenses.mit;
    platforms = [ system ];
  };
}
