# NixOS realization: a systemd system service supervises `strata serve`
# directly.
#
# Strata stores its state under the service user's XDG directories. A
# dedicated system user with `/var/lib/strata` as its home keeps that state
# together; systemd's `StateDirectory` creates and manages the directory.
#
# The service manager supervises `strata serve` while it stays in the
# foreground. `strata runtime start` detaches an owner host from supervision.
{ config, lib, ... }:

let
  instances = lib.filterAttrs (_: instance: instance.enable) config.services.strata.instances;
  serveArgs = cfg: import ./serve-args.nix { inherit lib cfg; };

  execStart =
    cfg:
    lib.concatStringsSep " " (
      map lib.escapeShellArg ([ (lib.getExe' cfg.package "strata") ] ++ serveArgs cfg)
    );
in
{
  config = lib.mkIf (instances != { }) {
    assertions = lib.mapAttrsToList (_: cfg: {
      assertion = !cfg.openFirewall || cfg.port != null;
      message = ''
        services.strata.instances.<name>.openFirewall requires an explicit port;
        the firewall cannot open a port that comes from a profile.
      '';
    }) instances;

    users = {
      users.strata = {
        description = "Service user for the Strata inference server";
        home = "/var/lib/strata";
        isSystemUser = true;
        group = "strata";
      };
      groups.strata = { };
    };

    systemd.services = lib.mapAttrs' (name: cfg: {
      name = "strata-${name}";
      value = {
        description = "Strata inference server (${name})";
        wantedBy = [ "multi-user.target" ];
        after = [ "network.target" ];

        serviceConfig = {
          Type = "exec";
          User = "strata";
          Group = "strata";
          ExecStart = execStart cfg;
          Restart = "always";
          StateDirectory = [ "strata" ];
          UMask = "0077";
          NoNewPrivileges = true;
          PrivateTmp = true;
        };
      };
    }) instances;

    networking.firewall.allowedTCPPorts = lib.mapAttrsToList (_: cfg: cfg.port) (
      lib.filterAttrs (_: cfg: cfg.openFirewall && cfg.port != null) instances
    );

    environment.systemPackages = lib.unique (lib.mapAttrsToList (_: cfg: cfg.package) instances);
  };
}
