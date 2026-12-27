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
  cfg = config.services.strata;

  # Run the same foreground CLI primitive as the nix-darwin realization.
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

  # systemd parses ExecStart with shell-like quoting; escaping every element
  # keeps profile names and paths with spaces intact.
  execStart = lib.concatStringsSep " " (
    map lib.escapeShellArg ([ (lib.getExe' cfg.package "strata") ] ++ serveArgs)
  );
in
{
  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = !cfg.openFirewall || cfg.port != null;
        message =
          "services.strata.openFirewall requires services.strata.port to be set explicitly; "
          + "the firewall cannot open a port that comes from the profile.";
      }
    ];

    # Gated on an explicit port so the assertion above — not a confusing
    # type error from a null list entry — is the error channel for the
    # openFirewall-without-port case.
    networking.firewall = lib.mkIf (cfg.openFirewall && cfg.port != null) {
      allowedTCPPorts = [ cfg.port ];
    };
    users = {
      users.strata = {
        description = "Service user for the Strata inference server";
        home = "/var/lib/strata";
        isSystemUser = true;
        group = "strata";
      };
      groups.strata = { };
    };

    systemd.services.strata = {
      description = "Strata inference server";
      wantedBy = [ "multi-user.target" ];
      after = [ "network.target" ];

      serviceConfig = {
        Type = "exec";
        User = "strata";
        Group = "strata";
        ExecStart = execStart;
        # Mirror the launchd KeepAlive: an explicit stop is respected, any
        # other exit respawns the server.
        Restart = "always";
        # Create and manage the service user's state directory.
        StateDirectory = [ "strata" ];
        # v1 keeps hardening minimal; consumers can extend serviceConfig.
        # Owner-private files match the owner-private socket Strata creates.
        UMask = "0077";
        NoNewPrivileges = true;
        PrivateTmp = true;
      };
    };

    # The CLI manages the profiles the service serves; operators need it on
    # PATH to create and inspect them.
    environment.systemPackages = [ cfg.package ];
  };
}
