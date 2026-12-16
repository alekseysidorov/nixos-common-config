{
  lib,
  stdenv,
  appimageTools,
  fetchurl,
}:
let
  pname = "opencode-dev";
  version = "0.0.0-dev-1470";

  # The dev channel is the rolling preview line of the OpenCode desktop app; it
  # republishes on schedule whenever the app changes. It publishes AppImages for
  # x86_64 and aarch64 Linux only: there is no riscv64 build upstream, and this
  # package does not cover macOS (the signed .app is a separate concern).
  # Platforms outside this list are filtered out of the flake's package set by
  # availableOn, before src is ever needed.
  appimage =
    {
      "x86_64-linux" = {
        arch = "x86_64";
        hash = "sha256-DJzxWw7BZbmqvdT50QAHvu3KL/9T/7vUvPs+9xDCZBI=";
      };
      "aarch64-linux" = {
        arch = "arm64";
        hash = "sha256-aJMtan9Fpq3v+YvyCTn2AbCKPBOoD6xDHHAyeK0kc/I=";
      };
    }
    .${stdenv.hostPlatform.system};
in
appimageTools.wrapType2 (finalAttrs: {
  inherit pname version;

  src = fetchurl {
    url = "https://opencode.ai/files/bin/${version}/opencode-desktop-linux-${appimage.arch}.AppImage";
    hash = appimage.hash;
  };

  # The rolling dev channel publishes its own metadata feed, so the bump is a
  # script rather than nix-update. It has to stay a repository file: a script
  # built from this package set would be a Linux binary and cannot run on the
  # machine that edits the repository.
  passthru.updateScript = [ ../scripts/update-opencode-dev.nu ];

  meta = {
    description = "OpenCode Dev native desktop client";
    homepage = "https://opencode.ai";
    changelog = "https://github.com/anomalyco/opencode";
    license = lib.licenses.mit;
    mainProgram = "opencode-dev";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    sourceProvenance = with lib.sourceTypes; [
      binaryNativeCode
    ];
  };

  # The AppImage carries its own desktop entry and hicolor icons; install them
  # from the extracted payload so the app integrates with the desktop without
  # re-declaring them here.
  extraInstallCommands = ''
    install -Dm444 ${finalAttrs.contents}/usr/share/applications/ai.opencode.desktop.dev.desktop \
      $out/share/applications/ai.opencode.desktop.dev.desktop
    install -Dm444 ${finalAttrs.contents}/usr/share/icons/hicolor/512x512/apps/opencode-dev.png \
      $out/share/icons/hicolor/512x512/apps/opencode-dev.png
  '';
})
