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
  instances = lib.filterAttrs (_: instance: instance.enable) config.services.strata.instances;
  serveArgs = cfg: import ./serve-args.nix { inherit lib cfg; };
in
{
  config = {
    assertions = lib.mapAttrsToList (name: cfg: {
      assertion = !cfg.openFirewall;
      message = "services.strata.instances.${name}.openFirewall is only supported on NixOS.";
    }) instances;

    launchd.user.agents = lib.mapAttrs' (name: cfg: {
      name = "strata-${name}";
      value = {
        serviceConfig = {
          ProgramArguments = [ (lib.getExe' cfg.package "strata") ] ++ serveArgs cfg;
          RunAtLoad = true;
          # Keep the server running; launchd does not respawn a job that
          # was explicitly stopped with `launchctl stop`.
          KeepAlive = true;
          StandardOutPath = "/var/tmp/strata-${name}.out.log";
          StandardErrorPath = "/var/tmp/strata-${name}.err.log";
        };
      };
    }) instances;
  };
}
