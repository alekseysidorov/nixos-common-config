{
  lib,
  stdenvNoCC,
  rustPlatform,
  fetchFromGitHub,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "computer-use-linux";
  version = "0.7.67";

  src = fetchFromGitHub {
    owner = "agent-sh";
    repo = "computer-use-linux";
    tag = "v${finalAttrs.version}";
    hash = "sha256-ZPXx/E2QStodthHG4XH97GxaGkJ3oLwV4UB7EEYsSoQ=";
  };

  cargoHash = "sha256-stJzlP6PHqiVsNEmiqhWkM6OSA09Q1nTPLShhGvPmnQ=";

  # The upstream suite drives a live GNOME/KDE session over AT-SPI, the
  # desktop portals and compositor sockets, none of which exist in the build
  # sandbox. Keep the package build limited to compiling the binaries.
  doCheck = false;

  # The GNOME Shell helper is bundled with the release, not published on
  # extensions.gnome.org. Expose it as a package so Home Manager can install
  # and enable it declaratively, from the same source as the binary.
  passthru.gnomeShellExtension = stdenvNoCC.mkDerivation {
    pname = "gnome-shell-extension-${finalAttrs.pname}";
    inherit (finalAttrs) version src;

    dontUnpack = true;
    dontBuild = true;

    installPhase = ''
      runHook preInstall
      mkdir -p $out/share/gnome-shell/extensions
      cp -r ${finalAttrs.src}/gnome-shell-extension/computer-use-linux@avifenesh.dev \
        $out/share/gnome-shell/extensions/
      runHook postInstall
    '';

    passthru.extensionUuid = "computer-use-linux@avifenesh.dev";

    meta = {
      description = "GNOME Shell window control and activity indicator for computer-use-linux";
      homepage = "https://github.com/agent-sh/computer-use-linux";
      license = lib.licenses.mit;
      platforms = lib.platforms.linux;
    };
  };

  meta = {
    description = "Native Linux desktop control for AI agents over MCP and CLI";
    homepage = "https://github.com/agent-sh/computer-use-linux";
    license = lib.licenses.mit;
    mainProgram = "computer-use-linux";
    platforms = lib.platforms.linux;
  };
})
