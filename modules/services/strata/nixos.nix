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

  # The serve invocation is shared with the nix-darwin realization.
  serveArgs = import ./serve-args.nix lib cfg;

  # systemd parses ExecStart with shell-like quoting; escaping every element
  # keeps profile names and paths with spaces intact.
  execStart = lib.concatStringsSep " " (
    map lib.escapeShellArg ([ (lib.getExe' cfg.package "strata") ] ++ serveArgs)
  );
in
{
  config = lib.mkIf cfg.enable {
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
