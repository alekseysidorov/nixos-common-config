# Gate the repository's nushell scripts on every `nix flake check`.
#
# treefmt-nix has no nushell module, so the gate lives in checks instead of
# the treefmt formatter set.
{ lib, ... }:

{
  perSystem =
    { pkgs, ... }:
    let
      # Every nushell script in the repository; new scripts are gated
      # automatically. The walk starts two levels up: the module lives in
      # tests/lint/, and listFilesRecursive does not follow symlinks, so the
      # `result` link in the root cannot drag the store into the walk.
      scripts = lib.filter (path: lib.hasSuffix ".nu" path) (lib.filesystem.listFilesRecursive ../..);

      # nufmt --dry-run fails when a file would be reformatted. nu-lint
      # fails on lint errors, parse errors included; nufmt silently skips
      # unparseable files, so the two tools cover each other's gaps.
      # Warnings and hints stay advisory.
      lint =
        pkgs.runCommand "lint-nushell-scripts"
          {
            nativeBuildInputs = [
              pkgs.nufmt
              pkgs.nu-lint
            ];
          }
          ''
            nufmt --dry-run ${lib.escapeShellArgs scripts}
            nu-lint ${lib.escapeShellArgs scripts}
            touch $out
          '';
    in
    {
      checks.lint-nushell-scripts = lint;
    };
}
