# Public darwin module for the Strata inference service.
#
# `myCommonInputs` is applied by the services aggregator so the options module
# can resolve its default package from this flake's canonical overlay. The
# darwin realization needs no inputs and is imported directly.
myCommonInputs:

{ flake-parts-lib, ... }:

{
  flake.modules.darwin.strata.imports = [
    (flake-parts-lib.importApply ./options.nix myCommonInputs)
    ./darwin.nix
  ];
}
