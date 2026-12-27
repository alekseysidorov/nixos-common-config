# This is the Darwin counterpart to nixpkgs' NixOS llama.cpp service module.
# It keeps the same `services.llama-cpp` settings interface, but runs
# `llama-server` as a launchd user agent instead of a systemd service.
#
# The implementation lives in common-config so consumers can share the
# service configuration while each platform keeps its native process manager.
{ ... }:

let
  darwinModule =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.services.llama-cpp;

      settingsArguments = lib.cli.toCommandLine (optionName: {
        option =
          if lib.hasPrefix "-" optionName then
            optionName
          else if builtins.stringLength optionName > 1 then
            "--${optionName}"
          else
            "-${optionName}";
        # launchd receives argv directly, so keep each option and value
        # separate rather than relying on systemd's command-line parser.
        sep = null;
        explicitBool = false;
        formatArg = lib.generators.mkValueStringDefault { };
      }) cfg.settings;
    in
    {
      # Expose the NixOS service option names on Darwin while keeping
      # llama.cpp-specific settings extensible.
      options.services.llama-cpp = {
        enable = lib.mkEnableOption "llama.cpp HTTP server";

        package = lib.mkPackageOption pkgs "llama-cpp" { };

        settings = lib.mkOption {
          type = lib.types.submodule {
            freeformType = lib.types.attrs;
            options = {
              host = lib.mkOption {
                type = lib.types.str;
                default = "127.0.0.1";
                example = "0.0.0.0";
                description = "IP address on which the server should listen.";
              };

              port = lib.mkOption {
                type = lib.types.port;
                default = 8080;
                example = 1337;
                description = "Port on which the server should listen.";
              };
            };
          };
          default = { };
          example = {
            host = "0.0.0.0";
            port = 1337;
            model = "/models/model.gguf";
            ctx-size = 32768;
            flash-attn = "on";
          };
          description = ''
            Command-line arguments for `llama-server`, using the same settings
            interface as the NixOS llama.cpp module.
          '';
        };

        openFirewall = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = ''
            NixOS API compatibility option. Opening a port through this option
            is unsupported on nix-darwin.
          '';
        };
      };

      # launchd owns the Darwin process lifecycle; this stays a user agent so
      # it starts with the logged-in session rather than at system boot.
      config = lib.mkIf cfg.enable {
        assertions = [
          {
            assertion = !cfg.openFirewall;
            message = "services.llama-cpp.openFirewall is only supported on NixOS.";
          }
        ];

        launchd.user.agents.llama-cpp.serviceConfig = {
          ProgramArguments = [ (lib.getExe' cfg.package "llama-server") ] ++ settingsArguments;
          RunAtLoad = true;
          # Mirror systemd's restart-on-failure policy and five-minute delay.
          KeepAlive = {
            SuccessfulExit = false;
          };
          ThrottleInterval = 300;
          StandardOutPath = "/var/tmp/llama-cpp.out.log";
          StandardErrorPath = "/var/tmp/llama-cpp.err.log";
        };
      };
    };
in
{
  flake.modules.darwin.llama-cpp = darwinModule;
}
