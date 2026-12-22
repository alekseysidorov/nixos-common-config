{
  lib,
  fetchFromGitHub,
  pkg-config,
  glib,
  rustPlatform,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "gnome-mcp-server";
  version = "0.1.0-unstable-2026-12-21";

  src = fetchFromGitHub {
    owner = "boxxy-dev";
    repo = "gnome-mcp-server";
    rev = "4ccb269e9c545c0811dd84f7ff33aa172ff8a177";
    hash = "sha256-ESWqXVgsPA+7Feev0Qui3Djti20hc9GIEEeBXNNxG78=";
  };

  cargoHash = "sha256-yATVGrSFUVuqCMwr5fNtXuOyVceDWpfI1JApNCdPVes=";

  nativeBuildInputs = [ pkg-config ];
  buildInputs = [ glib ];

  cargoBuildFlags = [
    "--package"
    "gnome-mcp-server"
  ];
  cargoTestFlags = [
    "--package"
    "gnome-mcp-server"
  ];

  meta = {
    description = "MCP server for controlling and inspecting the GNOME desktop";
    homepage = "https://github.com/boxxy-dev/gnome-mcp-server";
    license = lib.licenses.mit;
    mainProgram = "gnome-mcp-server";
    platforms = lib.platforms.linux;
    maintainers = [ lib.maintainers.alekseysidorov ];
  };
})
