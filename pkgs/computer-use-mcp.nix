{
  lib,
  fetchzip,
  fetchFromGitHub,
  pkg-config,
  glib,
  pipewire,
  libxkbcommon,
  rustPlatform,
  stdenvNoCC,
}:
let
  # The OpenCode plugin's JS pin. The update script rewrites this line
  # together with the yaml fetchzip hash below.
  yamlVersion = "2.8.3";
in
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "computer-use-mcp";
  version = "2.2.1";

  src = fetchFromGitHub {
    owner = "mirsella";
    repo = "computer-use-mcp";
    tag = "v${finalAttrs.version}";
    hash = "sha256-yudp/S++NgOwZlF6CFYH3nAX6MO2sh+owf44DmkfpTc=";
  };

  cargoHash = "sha256-vXh5BNhKf+52No+OfWYfzuIud61eOPJ9Q+jnsL1wesc=";

  # The OpenCode plugin's only JS import, vendored so the plugin loads from
  # the read-only store without downloading packages at runtime. yaml has no
  # transitive dependencies (upstream pnpm-lock.yaml). It lives here, not in
  # the let binding above, so the update script can refresh it with
  # `nix-update --custom-dep yaml`.
  #
  # fetchzip in this nixpkgs hashes the unpacked tree, not the tarball bytes,
  # so the pin below is the recursive tree hash of the release archive.
  yaml = fetchzip {
    url = "https://registry.npmjs.org/yaml/-/yaml-${yamlVersion}.tgz";
    hash = "sha256-sslihpXhi8dVxXJ8svHg4lpKGdGL74Oqqs5J/P/jvDg=";
  };

  # The CLI links GLib/GIO, PipeWire and libxkbcommon through pkg-config. The
  # PipeWire bindings generate their FFI with the bindgen crate;
  # rustPlatform.bindgenHook populates the LIBCLANG_PATH and C header
  # environment that crate's bindgen step needs.
  nativeBuildInputs = [
    pkg-config
    rustPlatform.bindgenHook
  ];
  buildInputs = [
    glib
    pipewire
    libxkbcommon
  ];

  # The suite drives desktop services and process lifecycle checks that the
  # build sandbox does not provide; keep the build to compiling the binary.
  doCheck = false;

  passthru = {
    # A custom script rather than nix-update-script: the JS pin above moves
    # with the release, and only the new release's package.json reveals it.
    updateScript = ./update-computer-use-mcp.nu;
    # OpenCode loads a local plugin directory through its package.json exports.
    # The directory is self-contained: the JS pin ships vendored (see above)
    # and the launcher points at the executable built here.
    opencodePlugin = stdenvNoCC.mkDerivation {
      pname = "computer-use-mcp-opencode-plugin";
      inherit (finalAttrs) version src;

      dontUnpack = true;
      dontConfigure = true;
      dontBuild = true;

      installPhase = ''
        runHook preInstall

        # The entry points OpenCode resolves: package.json at the root, the
        # exports re-export the plugin through server.mjs.
        install -Dm444 ${finalAttrs.src}/package.json $out/package.json
        install -Dm444 ${finalAttrs.src}/server.mjs $out/server.mjs
        install -Dm444 ${finalAttrs.src}/plugin/computer-use.mjs \
          $out/plugin/computer-use.mjs

        # The launcher recovers a stripped graphical session from
        # `systemctl --user show-environment`, then execs the packaged
        # executable; the symlink points it at the executable built here.
        install -Dm755 ${finalAttrs.src}/host/mcp-server $out/host/mcp-server
        mkdir -p $out/vendor/bin
        ln -s ${finalAttrs.finalPackage}/bin/computer-use-mcp \
          $out/vendor/bin/computer-use-mcp

        # The packaged skill from the canonical guidance source; the release
        # tarball's prepack step copies the same file.
        install -Dm444 ${finalAttrs.src}/crates/computer-use-mcp/guidance/skill.md \
          $out/skills/computer-use-mcp/SKILL.md

        # The plugin's only JS import, resolved without any runtime download.
        mkdir -p $out/node_modules
        ln -s ${finalAttrs.yaml} $out/node_modules/yaml

        # The layout is the contract OpenCode loads against; fail the build if
        # a part goes missing.
        for path in package.json server.mjs plugin/computer-use.mjs \
          host/mcp-server skills/computer-use-mcp/SKILL.md \
          node_modules/yaml vendor/bin/computer-use-mcp; do
          test -e "$out/$path" || {
            echo "computer-use-mcp-opencode-plugin: missing part: $path" >&2
            exit 1
          }
        done

        runHook postInstall
      '';

      meta = {
        description = "OpenCode v2 plugin registering the computer-use desktop server and skill";
        homepage = "https://github.com/mirsella/computer-use-mcp";
        license = lib.licenses.mit;
        platforms = lib.platforms.linux;
      };
    };
    # Codex registers the plugin through a local marketplace: the marketplace
    # root and the plugin root are the same directory, and every manifest
    # reference is relative to it. `codex plugin marketplace add` and
    # `codex plugin add computer-use@computer-use-mcp` read this layout.
    codexPlugin = stdenvNoCC.mkDerivation {
      pname = "computer-use-mcp-codex-plugin";
      inherit (finalAttrs) version src;

      dontUnpack = true;
      dontConfigure = true;
      dontBuild = true;

      installPhase = ''
        runHook preInstall

        install -Dm444 ${finalAttrs.src}/.agents/plugins/marketplace.json \
          $out/.agents/plugins/marketplace.json
        install -Dm444 ${finalAttrs.src}/.codex-plugin/plugin.json \
          $out/.codex-plugin/plugin.json
        install -Dm444 ${finalAttrs.src}/.mcp.json $out/.mcp.json

        # The same launcher and executable the OpenCode plugin uses.
        install -Dm755 ${finalAttrs.src}/host/mcp-server $out/host/mcp-server
        mkdir -p $out/vendor/bin
        ln -s ${finalAttrs.finalPackage}/bin/computer-use-mcp \
          $out/vendor/bin/computer-use-mcp

        install -Dm444 ${finalAttrs.src}/crates/computer-use-mcp/guidance/skill.md \
          $out/skills/computer-use-mcp/SKILL.md

        # The marketplace layout is the contract the registration command
        # reads; fail the build if a part goes missing.
        for path in .agents/plugins/marketplace.json .codex-plugin/plugin.json \
          .mcp.json host/mcp-server skills/computer-use-mcp/SKILL.md \
          vendor/bin/computer-use-mcp; do
          test -e "$out/$path" || {
            echo "computer-use-mcp-codex-plugin: missing part: $path" >&2
            exit 1
          }
        done

        runHook postInstall
      '';

      meta = {
        description = "Codex plugin with marketplace and MCP manifests for the computer-use desktop server";
        homepage = "https://github.com/mirsella/computer-use-mcp";
        license = lib.licenses.mit;
        platforms = lib.platforms.linux;
      };
    };
  };

  meta = {
    description = "Standalone Computer Use MCP for KDE Plasma Wayland, with OpenCode and Codex integrations";
    homepage = "https://github.com/mirsella/computer-use-mcp";
    license = lib.licenses.mit;
    mainProgram = "computer-use-mcp";
    maintainers = [ lib.maintainers.alekseysidorov ];
    platforms = lib.platforms.linux;
  };
})
