# shellcheck shell=sh
# Contract test for the strata-cli wrapper. runCommand runs this with errexit,
# so a failed check below fails the build.
#
# $STRATA_BIN points at the wrapped binary. The component directory is a
# throwaway XDG_DATA_HOME under $TMPDIR, so a real user directory is never
# touched. Passing means the wrapper linked at least one packaged engine into
# it as a store symlink.
export XDG_DATA_HOME="$TMPDIR/xdg"

"$STRATA_BIN"

linked=0
for engine in "$XDG_DATA_HOME"/strata/components/engine/*; do
  [ -L "$engine" ] || continue
  case $(readlink "$engine") in /nix/store/*) linked=1 ;; esac
done
[ "$linked" = 1 ]