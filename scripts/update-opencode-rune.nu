#!/usr/bin/env nu

# Bump pkgs/opencode-rune-bin.nix to the newest opencode-rune dev release.
#
# The dev channel is the only desktop channel; it republishes whenever the app
# changes. Read the current version and SHA-256 of both Linux AppImages from the
# release service's /info endpoint (metadata only, nothing downloaded), confirm
# the two architectures agree, then rewrite the package's version and hashes,
# converting each hex digest into the SRI form fetchurl expects.
#
# Run from the repository root:  nu scripts/update-opencode-rune.nu

const release_base = "https://anoma.ly/release/opencode/desktop-rune/dev"
const package_file = "pkgs/opencode-rune-bin.nix"

def main [] {
    let x64 = http get $"($release_base)/linux-x64-appimage/info"
    let arm = http get $"($release_base)/linux-arm64-appimage/info"

    if $x64.version != $arm.version {
        error make {
            msg: $"architectures disagree: x64 is ($x64.version) but arm64 is ($arm.version)"
            help: "the dev channel publishes both together; retry once the release is fully published"
        }
    }

    let content = open $package_file
    let current_version = $content
        | parse --regex 'version = "(?<version>[^"]+)";'
        | get 0.version
    let old_hashes = $content
        | parse --regex 'hash = "(?<hash>[^"]+)";'
        | get hash
    let x64_sri = (^nix-hash --to-sri --type sha256 $x64.sha256 | str trim)
    let arm_sri = (^nix-hash --to-sri --type sha256 $arm.sha256 | str trim)

    let updated = $content
        | str replace --all $current_version $x64.version
        | str replace --all ($old_hashes | get 0) $x64_sri
        | str replace --all ($old_hashes | get 1) $arm_sri

    if $updated == $content {
        print $"($package_file) is already at ($x64.version); nothing to do"
    } else {
        $updated | save --force $package_file
        print $"($package_file): ($current_version) -> ($x64.version)"
    }
}