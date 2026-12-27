# nix-darwin realization: a per-user launchd agent supervises `strata serve`
# directly.
#
# Strata state belongs to a user, so launchd runs this as a user agent rather
# than a system daemon.
#
# The service manager supervises `strata serve` while it stays in the
# foreground. `strata runtime start` detaches an owner host from supervision.
{ config, lib, ... }:

let
  cfg = config.services.strata;

  # The wrapper at `<package>/bin/strata` links the packaged engines before
  # exec, so the engine is available even under launchd's minimal PATH.
  serveArgs = [
    "serve"
    "--profile"
    cfg.profile
  ]
  ++ lib.optionals (cfg.host != null) [
    "--host"
    cfg.host
  ]
  ++ lib.optionals (cfg.port != null) [
    "--port"
    (toString cfg.port)
  ];
in
{
  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = !cfg.openFirewall;
        message = "services.strata.openFirewall is only supported on NixOS.";
      }
    ];

    launchd.user.agents.strata = {
      serviceConfig = {
        ProgramArguments = [ (lib.getExe' cfg.package "strata") ] ++ serveArgs;
        RunAtLoad = true;
        # Keep the server running; launchd does not respawn a job that was
        # explicitly stopped with `launchctl stop`.
        KeepAlive = true;
        StandardOutPath = "/var/tmp/strata.out.log";
        StandardErrorPath = "/var/tmp/strata.err.log";
      };
    };
  };
}
