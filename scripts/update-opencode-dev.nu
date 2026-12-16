#!/usr/bin/env nu

# Bump pkgs/opencode-dev-bin.nix to the newest OpenCode Dev desktop build.
#
# The dev channel is the rolling preview line of the OpenCode desktop app; it
# republishes on schedule whenever the app changes. Read the current version and
# SHA-256 of both Linux AppImages from the update service's channel metadata (one
# request, metadata only, nothing downloaded), then rewrite the package's version
# and hashes, converting each hex digest into the SRI form fetchurl expects.
#
# Run from the repository root:  nu scripts/update-opencode-dev.nu

const channel_url = "https://opencode.ai/update/api/dev/desktop/opencode"
const package_file = "pkgs/opencode-dev-bin.nix"

def main [] {
    let info = http get $channel_url
    let targets = $info.metadata.targets
    let x64 = $targets | get "linux-x64-appimage"
    let arm = $targets | get "linux-arm64-appimage"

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
        | str replace --all $current_version $info.version
        | str replace --all ($old_hashes | get 0) $x64_sri
        | str replace --all ($old_hashes | get 1) $arm_sri

    if $updated == $content {
        print $"($package_file) is already at ($info.version); nothing to do"
    } else {
        $updated | save --force $package_file
        print $"($package_file): ($current_version) -> ($info.version)"
    }
}
