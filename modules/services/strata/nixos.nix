# NixOS realization: a systemd system service supervises `strata serve`
# directly.
#
# Strata state is per-user (component dir, data dir, presets, owner-private
# AF_UNIX socket), so the service runs as a dedicated system user whose home
# is the state directory. systemd derives HOME from the user record, so the
# XDG defaults resolve all Strata state under /var/lib/strata without extra
# environment plumbing. The service manager runs the foreground server; the
# unit does not use `strata runtime start`, which spawns a detached owner
# host that no service manager can supervise.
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
  # The firewall is a NixOS primitive with no counterpart in the shared
  # option set, so the option lives with the realization whose result it
  # configures.
  options.services.strata.openFirewall = lib.mkOption {
    type = lib.types.bool;
    default = false;
    description = ''
      Whether to open the firewall for the Strata inference server.

      This adds `services.strata.port` to
      `networking.firewall.allowedTCPPorts`. It requires an explicit port:
      when the listen address comes from the profile, the firewall cannot
      know which port to open.
    '';
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = !cfg.openFirewall || cfg.port != null;
        message = "services.strata.openFirewall requires services.strata.port to be set explicitly; the firewall cannot open a port that comes from the profile.";
      }
    ];

    # Gated on an explicit port so the assertion above — not a confusing
    # type error from a null list entry — is the error channel for the
    # openFirewall-without-port case.
    networking.firewall = lib.mkIf (cfg.openFirewall && cfg.port != null) {
      allowedTCPPorts = [ cfg.port ];
    };

    users.users.strata = {
      description = "Service user for the Strata inference server";
      home = "/var/lib/strata";
      isSystemUser = true;
      group = "strata";
    };
    users.groups.strata = { };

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
        # The writable state location; systemd derives HOME from the user
        # record, so the XDG defaults resolve Strata state under it.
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
