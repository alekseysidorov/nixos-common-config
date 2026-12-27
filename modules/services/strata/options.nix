# Shared option surface for named Strata inference servers.
myCommonInputs:

{
  lib,
  pkgs,
  ...
}:

let
  pkgs' = pkgs.extend myCommonInputs.self.overlays.default;

  instanceType = lib.types.submodule {
    options = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether to supervise this Strata inference server.";
      };

      package = lib.mkOption {
        type = lib.types.package;
        default = pkgs'.strata-cli;
        defaultText = lib.literalExpression "pkgs.strata-cli";
        description = "The Strata CLI package used by this server.";
      };

      profile = lib.mkOption {
        type = lib.types.str;
        description = ''
          Saved Strata profile name or explicit run-config JSON path passed to
          `strata serve --profile`. Strata owns and prepares profile state.
        '';
      };

      host = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        example = "127.0.0.1";
        description = "Optional bind address override; null uses the profile.";
      };

      port = lib.mkOption {
        type = lib.types.nullOr lib.types.port;
        default = null;
        example = 8080;
        description = "Optional port override; null uses the profile.";
      };

      openFirewall = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = ''
          Whether to open this instance's explicit port in the NixOS
          firewall. Unsupported on nix-darwin.
        '';
      };
    };
  };
in
{
  options.services.strata.instances = lib.mkOption {
    type = lib.types.attrsOf instanceType;
    default = { };
    description = ''
      Named Strata servers. Each enabled instance runs one saved profile;
      multiple instances can serve different models on separate endpoints.
    '';
  };
}
