# Contract checks for the Strata inference service: each platform class must
# realize the shared option surface as its native service manager, and the
# disabled state must be a no-op. The enabled shape exercises every option
# (profile, explicit host/port overrides, and the NixOS firewall) so both
# units are pinned to the same serve invocation.

{
  inputs,
  self,
  lib,
  ...
}:

{
  perSystem =
    {
      pkgs,
      system,
      ...
    }:

    let
      enableStrata = {
        services.strata = {
          enable = true;
          profile = "check-profile";
          host = "127.0.0.1";
          port = 8123;
        };
      };

      # The per-system package set already carries the canonical overlay, so
      # this is the same derivation the modules default `package` to.
      strataExe = "${pkgs.strata-cli}/bin/strata";

      # The unit references the package, so the nixos check only runs where
      # strata-cli is supported on Linux (x86_64-linux). Other Linux systems
      # skip it instead of forcing an unsupported derivation; the same
      # `availableOn` predicate the flake uses to filter `packages`.
      nixosChecks =
        lib.optionalAttrs (pkgs.stdenv.hostPlatform.isLinux && lib.meta.availableOn pkgs pkgs.strata-cli)
          {
            test-strata-nixos =
              let
                testSystem = inputs.nixpkgs.lib.nixosSystem {
                  inherit system;

                  modules = [
                    self.modules.nixos.strata
                    enableStrata

                    # openFirewall is a NixOS-only option; it opens the
                    # explicit port the unit binds to.
                    { services.strata.openFirewall = true; }

                    { system.stateVersion = "26.05"; }
                  ];
                };

                config = testSystem.config;
                unit = config.systemd.services.strata;
              in
              assert
                unit.serviceConfig.ExecStart
                == "${strataExe} serve --profile check-profile --host 127.0.0.1 --port 8123";
              assert unit.serviceConfig.User == "strata";
              assert unit.serviceConfig.Restart == "always";
              assert builtins.elem "multi-user.target" unit.wantedBy;
              assert config.users.users.strata.isSystemUser;
              assert builtins.elem pkgs.strata-cli config.environment.systemPackages;
              assert config.networking.firewall.allowedTCPPorts == [ 8123 ];
              pkgs.runCommand "test-strata-nixos" { } "touch $out";

            test-strata-nixos-disabled =
              let
                testSystem = inputs.nixpkgs.lib.nixosSystem {
                  inherit system;

                  modules = [
                    self.modules.nixos.strata
                    { system.stateVersion = "26.05"; }
                  ];
                };

                config = testSystem.config;
              in
              assert !(config.systemd.services ? strata);
              assert !(config.users.users ? strata);
              pkgs.runCommand "test-strata-nixos-disabled" { } "touch $out";
          };

      darwinChecks = lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
        test-strata-darwin =
          let
            testSystem = inputs.nix-darwin.lib.darwinSystem {
              inherit system;

              modules = [
                self.modules.darwin.strata
                enableStrata

                # nix-darwin ties launchd user agents to the primary user.
                {
                  system.primaryUser = "check";
                  system.stateVersion = 7;
                }
              ];
            };

            config = testSystem.config;
            agent = config.launchd.user.agents.strata;
          in
          assert
            agent.serviceConfig.ProgramArguments == [
              strataExe
              "serve"
              "--profile"
              "check-profile"
              "--host"
              "127.0.0.1"
              "--port"
              "8123"
            ];
          assert agent.serviceConfig.KeepAlive;
          assert agent.serviceConfig.RunAtLoad;
          pkgs.runCommand "test-strata-darwin" { } "touch $out";

        test-strata-darwin-disabled =
          let
            testSystem = inputs.nix-darwin.lib.darwinSystem {
              inherit system;

              modules = [
                self.modules.darwin.strata
                {
                  system.primaryUser = "check";
                  system.stateVersion = 7;
                }
              ];
            };

            config = testSystem.config;
          in
          assert !(config.launchd.user.agents ? strata);
          pkgs.runCommand "test-strata-darwin-disabled" { } "touch $out";
      };
    in
    {
      checks = nixosChecks // darwinChecks;
    };
}
