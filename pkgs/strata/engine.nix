{
  fetchurl,
  lib,
  stdenvNoCC,
}:
{
  url,
  hash,
  backend,
  platform,
  variant ? null,
}:
let
  # Upstream names each engine archive strata-engine-<component>.tar.gz, and
  # <component> is exactly the directory Strata expects under
  # share/strata/components/engine; it also starts with the component version.
  # Derive both from the URL so the URL is the single source of truth for what
  # is installed where.
  archive = builtins.baseNameOf url;
  component = lib.removeSuffix ".tar.gz" (lib.removePrefix "strata-engine-" archive);
  suffix = if variant == null then "" else "-${variant}";
in
stdenvNoCC.mkDerivation {
  pname = "strata-engine-${backend}${suffix}";
  version = lib.head (lib.splitString "-" component);
  src = fetchurl {
    inherit url hash;
  };

  dontUnpack = true;
  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall
    install -d "$out/share/strata/components/engine/${component}"
    tar -xzf "$src" -C "$out/share/strata/components/engine/${component}"
    runHook postInstall
  '';

  passthru = {
    inherit
      backend
      component
      platform
      variant
      ;
  };

  meta = {
    description = "Strata ${backend}${suffix} engine component";
    homepage = "https://github.com/Niko1221/Strata";
    license = lib.licenses.mit;
    platforms = [ stdenvNoCC.hostPlatform.system ];
  };
}
