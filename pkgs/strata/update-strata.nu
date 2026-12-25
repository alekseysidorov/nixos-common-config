#!/usr/bin/env nix-shell
#!nix-shell -i nu -p nushell

# Bump the Strata package set to the newest stable release from the feed.
#
# Strata ships the control runtime and the GPU engine components from GitHub
# releases, but versions them independently, so no single release tag describes
# the whole package. This script reads the stable feed (one request, metadata
# only, nothing downloaded), converts each hex digest to the SRI form fetchurl
# expects, and rewrites the absolute URLs and hashes in control.nix and
# package.nix. The feed lists control archives by bare filename, so their
# release tag is reconstructed from the app version; engine archives are listed
# by absolute URL and are used as-is.
#
# Run from the repository root:  ./pkgs/strata/update-strata.nu

const feed_url = "https://github.com/Niko1221/Strata/releases/latest/download/strata-feed.json"
const release_base = "https://github.com/Niko1221/Strata/releases/download"
const control_file = "pkgs/strata/control.nix"
const package_file = "pkgs/strata/package.nix"

# fetchurl wants the digest in SRI form: sha256- plus base64 of the bytes.
def sri [hex: string] { "sha256-" + ($hex | decode hex | encode base64) }

# control.nix keys its release table by Nix system; the feed keys control
# archives by the Strata platform it reports.
let control_platforms = {
    "x86_64-linux": "linux-x86_64"
    "aarch64-darwin": "macos-arm64"
}

# GitHub serves the feed as a release asset (octet-stream), so http get hands
# back binary that must be decoded and parsed as JSON.
let info = http get $feed_url | decode utf-8 | from json
# The feed gives control archives as bare filenames; the release tag comes from
# the app version, so the full control URL is reconstructed here.
let tag = $"v($info.app.version)"

# Rewrite each control entry's url and hash in place.
let control = open $control_file

let control_updated = $control
| parse --regex '"(?<key>[^"]+)" = \{\s*url = "(?<url>[^"]+)";\s*hash = "(?<hash>[^"]+)";'
| reduce --fold $control {|row, acc|
        let platform = $control_platforms | get $row.key
        let entry = $info.control.packages | where platform == $platform | first
        $acc
        | str replace --all $row.url $"($release_base)/($tag)/($entry.url)"
        | str replace --all $row.hash (sri $entry.sha256)
    }

# Rewrite the ROCm engine table and the Metal engine in package.nix.
let package = open $package_file

let package_after_rocm = $package
| parse --regex '(?<variant>\w+) = \{\s*url = "(?<url>[^"]+)";\s*hash = "(?<hash>[^"]+)";'
| reduce --fold $package {|row, acc|
        let entry = $info.engine.packages
            | where backend == "hip"
            | where platform == "linux-x86_64"
            | where variant == $row.variant
            | first
        $acc
        | str replace --all $row.url $entry.url
        | str replace --all $row.hash (sri $entry.sha256)
    }

# The Metal engine is not in a table; its url is the only one naming macos-arm64.
let metal = $package_after_rocm
| parse --regex 'url = "(?<url>[^"]*macos-arm64[^"]+)";\s*hash = "(?<hash>[^"]+)";'
| get 0

let metal_entry = $info.engine.packages
| where backend == "metal"
| where platform == "macos-arm64"
| first

let package_after_metal = $package_after_rocm
| str replace --all $metal.url $metal_entry.url
| str replace --all $metal.hash (sri $metal_entry.sha256)

# The aggregate version tracks the app release.
let current_version = $package_after_metal
| parse --regex 'version = "(?<version>[^"]+)";'
| get 0.version

let package_updated = $package_after_metal
| str replace --all $"version = \"($current_version)\";" $"version = \"($info.app.version)\";"

# Report and save; files already at the feed state are left untouched.
if $control_updated == $control {
    print $"($control_file) is already at the feed state"
} else {
    $control_updated | save --force $control_file
    print $"($control_file): updated to ($tag)"
}
if $package_updated == $package {
    print $"($package_file) is already at the feed state"
} else {
    $package_updated | save --force $package_file
    print $"($package_file): updated to ($info.app.version)"
}
