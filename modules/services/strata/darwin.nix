# nix-darwin realization: a per-user launchd agent supervises `strata serve`
# directly.
#
# Strata state is per-user (component dir, data dir, presets, owner-private
# AF_UNIX socket), so a user agent — not a system daemon — is the right
# primitive. The service manager runs the foreground server and restarts it;
# it does not use `strata runtime start`, which spawns a detached owner host
# that no service manager can supervise.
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
