# shellcheck shell=sh
# Link packaged Strata engines into the user's writable component directory.
#
# Strata's integrity check rejects component files that are symlinks pointing
# outside the store, so the package keeps the engines in the Nix store and this
# script links them into the component directory at run time. A link is replaced
# only when it already points at another packaged engine; real files and links
# to elsewhere are left untouched, so user-installed engines survive.
#
# Usage: strata-link-components <packaged-engine-dir> [components-dir]
#
# The components directory is taken from, in order:
#   1. the second argument,
#   2. $STRATA_COMPONENTS_DIR,
#   3. $XDG_DATA_HOME/strata/components,
#   4. ~/.local/share/strata/components.
packaged_dir=$1
components_dir=$2

# Fall back to the documented locations, in order, when none was given.
if [ -z "$components_dir" ]; then
  components_dir=$STRATA_COMPONENTS_DIR
fi
if [ -z "$components_dir" ]; then
  components_dir=${XDG_DATA_HOME:-$HOME/.local/share}/strata/components
fi

engine_dir=$components_dir/engine

mkdir -p "$engine_dir"

for packaged in "$packaged_dir"/*; do
  [ -d "$packaged" ] || continue
  name=${packaged##*/}
  target=$engine_dir/$name

  # An existing symlink is repointed only when it is a stale store link to a
  # different packaged engine; anything else under that name is left alone.
  if [ -L "$target" ]; then
    current=$(readlink "$target")
    case $current in
      /nix/store/*/share/strata/components/engine/"$name")
        [ "$current" = "$packaged" ] || ln -sfn "$packaged" "$target"
        ;;
    esac
    continue
  fi

  # Nothing there yet: create the link, failing loudly if it cannot be made.
  [ -e "$target" ] && continue
  ln -s "$packaged" "$target" || {
    echo "strata-link-components: could not link $target" >&2
    exit 1
  }
done