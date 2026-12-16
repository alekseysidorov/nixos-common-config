{
  lib,
  fetchFromGitHub,
  oniguruma,
  pkg-config,
  rustPlatform,
  stdenv,
  sqlite,
  nix-update-script,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "recall-mcp";
  version = "0.5.0";

  src = fetchFromGitHub {
    owner = "pranam-s";
    repo = "recall-mcp";
    tag = "v${finalAttrs.version}";
    hash = "sha256-7abInAydJTtNpj2K02s1WenaB2aBgeQTV6yM7OdABGs=";
  };

  cargoHash = "sha256-8/pAfELhjrwB+ktrELMR8Bd34lIPOVpIrAf4KoA44Nc=";

  passthru.updateScript = nix-update-script { };

  # fastembed pulls tokenizers, whose onig dependency is configured by the Nix
  # cargo setup hook to link the system oniguruma instead of building a copy.
  nativeBuildInputs = [ pkg-config ];
  buildInputs = [
    oniguruma
    sqlite
  ];

  # The CLI forwards the optional onnx feature to recall-core. ONNX Runtime is
  # loaded dynamically at runtime (ort-load-dynamic) via ORT_DYLIB_PATH, so it
  # is a runtime dependency, not a build input.
  cargoBuildFlags = [
    "-p"
    "recall-mcp-cli"
    "--features"
    "onnx"
  ];
  cargoTestFlags = [
    "-p"
    "recall-mcp-core"
    "-p"
    "recall-mcp-cli"
  ]
  ++ lib.optionals stdenv.hostPlatform.isDarwin [
    # This child-process HTTP test gets a TCP reset on macOS build workers.
    "--"
    "--skip"
    "cli_serve_applies_a_config_file_over_real_http"
  ];

  meta = {
    description = "Local-first semantic memory broker for AI agents";
    homepage = "https://github.com/pranam-s/recall-mcp";
    license = lib.licenses.mit;
    mainProgram = "recall";
    platforms = lib.platforms.unix;
  };
})
