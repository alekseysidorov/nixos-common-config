# Shared option surface for the Strata inference service.
#
# The options are class-agnostic: the nix-darwin realization (and a future
# NixOS one) import this module and differ only in how they realize the
# service under their native service manager. `myCommonInputs` arrives through
# `flake-parts-lib.importApply` so the default package resolves from this
# flake's canonical overlay instead of depending on a consumer-installed
# overlay — the same self-containment pattern as `myCommon.flake.commands`.
myCommonInputs:

{
  config,
  lib,
  pkgs,
  ...
}:

let
  pkgs' = pkgs.extend myCommonInputs.self.overlays.default;

  cfg = config.services.strata;
in
{
  options.services.strata = {
    enable = lib.mkEnableOption "the Strata inference server";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs'.strata-cli;
      defaultText = lib.literalExpression "pkgs.strata-cli";
      description = "The Strata package providing the `strata` CLI that the service runs.";
    };

    profile = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = ''
        Profile reference passed to `strata serve --profile`. It is either a
        saved profile name or an explicit run-config JSON path; a path-like
        value is never resolved as a profile name. Required when the service
        is enabled.
      '';
    };

    host = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "127.0.0.1";
      description = ''
        Address the server binds to. When null, the address comes from the
        profile, keeping the profile the single source of truth for the
        listen address.
      '';
    };

    port = lib.mkOption {
      type = lib.types.nullOr lib.types.port;
      default = null;
      example = 8080;
      description = ''
        Port the server listens on. When null, the port comes from the
        profile.
      '';
    };

    # Kept in the shared options file for one discoverable service interface.
    # The behavior is NixOS-only; the Darwin realization rejects enabling it.
    openFirewall = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether to open the firewall for the Strata inference server.

        On NixOS, this adds `services.strata.port` to
        `networking.firewall.allowedTCPPorts`. It requires an explicit port:
        when the listen address comes from the profile, the firewall cannot
        know which port to open. This option is unsupported on nix-darwin.
      '';
    };
  };

  config = {
    # A profile is the only way the service knows what to serve, so requiring
    # it at enable time keeps the invalid state unrepresentable.
    assertions = lib.mkIf cfg.enable [
      {
        assertion = cfg.profile != null;
        message = "services.strata.profile must be set when services.strata.enable = true.";
      }
    ];
  };
}
