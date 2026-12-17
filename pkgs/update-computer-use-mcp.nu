#!/usr/bin/env nix-shell
#!nix-shell -i nu -p nushell

# Bump pkgs/computer-use-mcp.nix to the newest upstream release.
#
# nix-update covers the Rust side (version, src hash, cargoHash) and any
# fixed-output dependency named with --custom-dep, but it cannot discover the
# OpenCode plugin's JS pin on its own: the new yaml version only becomes known
# from the new release's package.json. The script reads that release first,
# points the pin at it, and hands everything to a single nix-update run.
#
# nix-update evaluates a prefetch copy of this repository that excludes
# untracked files, so the package must be committed or staged before this
# runs. If a run dies after the version was written but before the hashes,
# refresh the remaining ones by hand with:
#   nix-update --flake --version skip --no-src --custom-dep yaml computer-use-mcp
#
# Run from the repository root:  ./pkgs/update-computer-use-mcp.nu

const file = "pkgs/computer-use-mcp.nix"
const package = "computer-use-mcp"
const releases = "https://api.github.com/repos/mirsella/computer-use-mcp/releases/latest"
const manifest = "https://raw.githubusercontent.com/mirsella/computer-use-mcp"

# 1. The newest release and the JS pin from its package.json. Depending on
#    the nushell version, http get hands the manifest back as a record or as
#    the raw text it is served with, so normalize both.
let tag = http get $releases | get tag_name
let version = $tag | str replace --regex '^v' ''
let rawManifest = http get $"($manifest)/($tag)/package.json"
let pkg = if ($rawManifest | describe) == "string" { $rawManifest | from json } else { $rawManifest }
let yamlDep = $pkg | get -o dependencies.yaml

# 2. The pin must be an exact version; anything else needs a human decision.
#    Nothing has been written yet, so failing here leaves the tree untouched.
let pinned = $yamlDep != null and ($yamlDep | describe) == "string" and ($yamlDep =~ '^[\d.]+$')
if not $pinned {
    print $"error: upstream yaml dependency is not an exact version pin \(($yamlDep | to json)\); review the JS pin in ($file) manually"
    exit 1
}

# 3. Point the JS pin at the release before nix-update evaluates the package.
let content = open $file
let current = $content | parse --regex 'yamlVersion = "(?<v>[^"]+)";' | get 0.v
if $current != $yamlDep {
    $content
        | str replace $"yamlVersion = \"($current)\";" $"yamlVersion = \"($yamlDep)\";"
        | save --force $file
    print $"($file): yaml pin ($current) -> ($yamlDep)"
}

# 4. One nix-update run: version, src hash, cargoHash and the JS pin hash.
nix-update --flake --version $version --custom-dep yaml $package
print $"done: ($package) ($version)"