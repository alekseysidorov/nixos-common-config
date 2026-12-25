# Public aggregate alias; the body lives in pkgs/strata/package.nix.
# The override knobs are declared here with their defaults sourced from the
# package set, so `.override` works through the alias and there is a single
# source of truth for the defaults.
{
  strata,
  rocmSupport ? strata.isRocmPlatform,
  metalSupport ? strata.isMetalPlatform,
  rocmVariants ? strata.rocmVariants,
}:
strata.mkPackage {
  inherit rocmSupport metalSupport rocmVariants;
}
