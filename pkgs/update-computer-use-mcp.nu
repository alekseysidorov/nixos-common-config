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

# Read the newest release and the JS pin from its package.json. Depending on
# the nushell version, http get hands the manifest back as a record or as the
# raw text it is served with, so normalize both.
let release = try {
    let tag = http get $releases | get tag_name
    let raw_manifest = http get $"($manifest)/($tag)/package.json"
    let package_json = if ($raw_manifest | describe) == "string" {
        $raw_manifest | from json
    } else {
        $raw_manifest
    }
    {tag: $tag, yaml_dep: $package_json.dependencies?.yaml?}
} catch {|err|
    print --stderr $"error: cannot read the newest upstream release: ($err.msg)"
    exit 1
}

let version = $release.tag | str replace --regex '^v' ''
let yaml_dep = $release.yaml_dep

# The pin must be an exact numeric version; a range, an alias or a missing
# pin needs a human decision. Nothing has been written yet, so failing here
# leaves the tree untouched.
let exact_pin = ($yaml_dep | describe) == "string" and ($yaml_dep =~ '^[\d.]+$')
if not $exact_pin {
    print --stderr $"error: upstream yaml dependency is not an exact version pin: ($yaml_dep | to json); review the JS pin in ($file) manually"
    exit 1
}

# Point the JS pin at the release before nix-update evaluates the package.
let content = try {
    open $file
} catch {|_|
    print --stderr $"error: cannot open ($file); run this script from the repository root"
    exit 1
}

let current = $content | parse --regex 'yamlVersion = "(?<v>[^"]+)";' | get --optional 0.v
if $current == null {
    print --stderr $"error: no yamlVersion pin found in ($file); review the JS pin manually"
    exit 1
}
if $current != $yaml_dep {
    $content
    | str replace $"yamlVersion = \"($current)\";" $"yamlVersion = \"($yaml_dep)\";"
    | save --force $file
    print $"($file): yaml pin ($current) -> ($yaml_dep)"
}

# One nix-update run: version, src hash, cargoHash and the JS pin hash.
nix-update --flake --version $version --custom-dep yaml $package
print $"done: ($package) ($version)"
