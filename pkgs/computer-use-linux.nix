{
  lib,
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

  meta = {
    description = "Native Linux desktop control for AI agents over MCP and CLI";
    homepage = "https://github.com/agent-sh/computer-use-linux";
    license = lib.licenses.mit;
    mainProgram = "computer-use-linux";
    platforms = lib.platforms.linux;
  };
})
