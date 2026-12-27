# Contract checks for named Strata instances on each platform's service manager.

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
        services.strata.instances = {
          alpha = {
            profile = "alpha-profile";
            host = "127.0.0.1";
            port = 8123;
          };
          beta = {
            profile = "beta-profile";
            port = 8124;
            openFirewall = true;
          };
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

                    { system.stateVersion = "26.05"; }
                  ];
                };

                config = testSystem.config;
                alpha = config.systemd.services.strata-alpha;
                beta = config.systemd.services.strata-beta;
              in
              assert
                alpha.serviceConfig.ExecStart
                == "${strataExe} serve --profile alpha-profile --host 127.0.0.1 --port 8123";
              assert beta.serviceConfig.ExecStart == "${strataExe} serve --profile beta-profile --port 8124";
              assert alpha.serviceConfig.User == "strata";
              assert alpha.serviceConfig.Restart == "always";
              assert builtins.elem "multi-user.target" alpha.wantedBy;
              assert config.users.users.strata.isSystemUser;
              assert builtins.elem pkgs.strata-cli config.environment.systemPackages;
              assert config.networking.firewall.allowedTCPPorts == [ 8124 ];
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
              assert !(config.systemd.services ? "strata-alpha");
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
            alpha = config.launchd.user.agents.strata-alpha;
            beta = config.launchd.user.agents.strata-beta;
          in
          assert
            alpha.serviceConfig.ProgramArguments == [
              strataExe
              "serve"
              "--profile"
              "alpha-profile"
              "--host"
              "127.0.0.1"
              "--port"
              "8123"
            ];
          assert
            beta.serviceConfig.ProgramArguments == [
              strataExe
              "serve"
              "--profile"
              "beta-profile"
              "--port"
              "8124"
            ];
          assert alpha.serviceConfig.KeepAlive;
          assert alpha.serviceConfig.RunAtLoad;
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
          assert !(config.launchd.user.agents ? "strata-alpha");
          pkgs.runCommand "test-strata-darwin-disabled" { } "touch $out";
      };
    in
    {
      checks = nixosChecks // darwinChecks;
    };
}
