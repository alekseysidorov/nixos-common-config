{
  lib,
  makeRustPlatform,
  fetchFromGitHub,
  rust-bin,
  nix-update-script,
}:
let
  # mcpls 0.11.0 requires Rust 1.100; use rust-overlay instead of nixpkgs' compiler.
  rustToolchain = rust-bin.stable."1.100.0".minimal;

  rustPlatform = makeRustPlatform {
    cargo = rustToolchain;
    rustc = rustToolchain;
  };
in
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "mcpls";
  version = "0.11.0";

  src = fetchFromGitHub {
    owner = "bug-ops";
    repo = "mcpls";
    tag = "v${finalAttrs.version}";
    hash = "sha256-UsHl0foHAHW8n8ypbKONrvzd2ADhthERHwiOnP/KdTg=";
  };

  cargoHash = "sha256-Mj+wNKdO8N6K7bfvECzEwk5ac8CpiTZrrun+DRxD6UQ=";

  passthru.updateScript = nix-update-script { };

  cargoBuildFlags = [
    "-p"
    "mcpls"
  ];
  cargoTestFlags = [
    "-p"
    "mcpls"
    "--bin"
    "mcpls"
  ];

  # The upstream acceptance suite waits on local fake LSP servers and times out
  # during Nix builds. Keep the binary's unit tests enabled here.

  meta = {
    description = "MCP server exposing language server capabilities to AI agents";
    homepage = "https://github.com/bug-ops/mcpls";
    license = with lib.licenses; [
      mit
      asl20
    ];
    mainProgram = "mcpls";
    platforms = lib.platforms.unix;
  };
})
