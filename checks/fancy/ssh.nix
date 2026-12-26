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
      appleKeychainChecks = lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
        test-ssh-apple-keychain =
          let
            home = inputs.home-manager.lib.homeManagerConfiguration {
              inherit pkgs;

              modules = [
                self.modules.homeManager.myCommon
                {
                  nix.package = pkgs.nix;
                  home = {
                    username = "test";
                    homeDirectory = "/Users/test";
                    stateVersion = "26.05";
                  };

                  myCommon.fancy.ssh.enableAppleKeychainIntegration = true;
                }
              ];
            };

            config = home.config;
          in
          assert config.programs.ssh.enable;
          assert !config.programs.ssh.enableDefaultConfig;
          assert config.programs.ssh.settings."*".data.AddKeysToAgent == "yes";
          assert config.programs.ssh.settings."*".data.UseKeychain == "yes";
          assert config.launchd.agents.ssh-keychain-load.enable;
          assert
            config.launchd.agents.ssh-keychain-load.config.ProgramArguments == [
              "/usr/bin/ssh-add"
              "--apple-load-keychain"
            ];
          assert config.launchd.agents.ssh-keychain-load.config.RunAtLoad;
          pkgs.runCommand "test-ssh-apple-keychain" { } "touch $out";
      };

      gnomeKeyringChecks = lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
        test-ssh-gnome-keyring =
          let
            systemConfig = inputs.nixpkgs.lib.nixosSystem {
              inherit system;

              modules = [
                self.modules.nixos.myCommon
                {
                  system.stateVersion = "26.05";
                  myCommon.fancy.ssh.enableGnomeKeyringIntegration = true;
                }
              ];
            };

            config = systemConfig.config;
          in
          assert config.services.gnome.gnome-keyring.enable;
          assert config.services.gnome.gcr-ssh-agent.enable;
          assert !config.programs.ssh.startAgent;
          pkgs.runCommand "test-ssh-gnome-keyring" { } "touch $out";
      };
    in
    {
      checks = appleKeychainChecks // gnomeKeyringChecks;
    };
}
