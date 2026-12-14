{
  lib,
  stdenv,
  appimageTools,
  fetchurl,
}:
let
  pname = "opencode-rune";
  version = "0.0.0-dev-610";

  # The dev channel publishes AppImages for x86_64 and aarch64 Linux only: there
  # is no riscv64 build upstream, and this package does not cover macOS (the
  # signed .app is a separate concern). Platforms outside this list are filtered
  # out of the flake's package set by availableOn, before src is ever needed.
  appimages = {
    "x86_64-linux" = {
      arch = "x64";
      hash = "sha256-sqYo5W01lV1n/rBAozbg/sZgKXWHgdXyOTTo+j+Uj3s=";
    };
    "aarch64-linux" = {
      arch = "arm64";
      hash = "sha256-XGtkZwsha93X3zz+zZVCmSNPzrT7zhWs/RpIhWX2/bw=";
    };
  };

  appimage = appimages.${stdenv.hostPlatform.system};

  meta = {
    description = "OpenCode (Rune) native desktop client";
    homepage = "https://github.com/anomalyco/opencode-rune";
    changelog = "https://github.com/anomalyco/opencode-rune/releases/tag/v${version}";
    license = lib.licenses.mit;
    mainProgram = "opencode-rune";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    sourceProvenance = with lib.sourceTypes; [
      binaryNativeCode
    ];
  };
in
appimageTools.wrapType2 (finalAttrs: {
  inherit pname version meta;

  src = fetchurl {
    url = "https://github.com/anomalyco/opencode-rune/releases/download/v${version}/OpenCode-Rune-${version}-linux-${appimage.arch}.AppImage";
    hash = appimage.hash;
  };

  # The AppImage carries its own desktop entry and hicolor icons; install them
  # from the extracted payload so the app integrates with the desktop without
  # re-declaring them here.
  extraInstallCommands = ''
    install -Dm444 ${finalAttrs.contents}/usr/share/applications/${pname}.desktop \
      $out/share/applications/${pname}.desktop
    install -Dm444 ${finalAttrs.contents}/usr/share/icons/hicolor/512x512/apps/${pname}.png \
      $out/share/icons/hicolor/512x512/apps/${pname}.png
  '';
})
