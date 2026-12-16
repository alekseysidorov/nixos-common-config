{ writeNushellApplication }:

# Bump opencode-dev-bin.nix to the newest OpenCode Dev desktop build.
writeNushellApplication {
  name = "update-opencode-dev";
  text = ''
    # The dev channel is the rolling preview line of the OpenCode desktop app; it
    # republishes on schedule whenever the app changes. Read the version and the
    # SHA-256 of both Linux AppImages from the update service's channel metadata
    # (one request, metadata only, nothing downloaded), then rewrite the package's
    # version and hashes, converting each hex digest into the SRI form fetchurl
    # expects. Run from the repository root:  nix run .#update-opencode-dev

    const channel = "https://opencode.ai/update/api/dev/desktop/opencode"
    const file = "pkgs/opencode-dev-bin.nix"

    # fetchurl wants the digest in SRI form: sha256- plus base64 of the bytes.
    def sri [hex: string] { "sha256-" + ($hex | decode hex | encode base64) }

    let info = http get $channel
    let targets = $info.metadata.targets
    let x64 = $targets."linux-x64-appimage"
    let arm = $targets."linux-arm64-appimage"

    let content = open $file
    let current = $content | parse --regex 'version = "(?<v>[^"]+)";' | get 0.v
    let hashes = $content | parse --regex 'hash = "(?<h>[^"]+)";' | get h

    let updated = $content
        | str replace --all $current $info.version
        | str replace --all ($hashes | get 0) (sri $x64.sha256)
        | str replace --all ($hashes | get 1) (sri $arm.sha256)

    if $updated == $content {
        print $"($file) is already at ($info.version); nothing to do"
    } else {
        $updated | save --force $file
        print $"($file): ($current) -> ($info.version)"
    }
  '';
}
