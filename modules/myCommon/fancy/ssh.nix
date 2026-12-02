{ ... }:
let
  appleKeychainOptions =
    { lib, ... }:
    {
      key = "myCommon/fancy/ssh/apple-keychain";
      options.myCommon.fancy.ssh.enableAppleKeychainIntegration =
        lib.mkEnableOption "Apple Keychain integration for SSH";
    };

  appleKeychainModule =
    {
      config,
      lib,
      ...
    }:
    {
      config = lib.mkIf config.myCommon.fancy.ssh.enableAppleKeychainIntegration {
        programs.ssh = {
          enable = true;
          enableDefaultConfig = false;
          settings."*" = {
            ForwardAgent = false;
            AddKeysToAgent = "yes";
            Compression = false;
            ServerAliveInterval = 0;
            ServerAliveCountMax = 3;
            HashKnownHosts = false;
            UserKnownHostsFile = "~/.ssh/known_hosts";
            ControlMaster = "no";
            ControlPath = "~/.ssh/master-%r@%n:%p";
            ControlPersist = "no";
            UseKeychain = "yes";
          };
        };

        # macOS owns the agent through launchd. Load Keychain identities into
        # that agent at login so non-OpenSSH clients can authenticate too.
        launchd.agents.ssh-keychain-load = {
          enable = true;
          config = {
            ProgramArguments = [
              "/usr/bin/ssh-add"
              "--apple-load-keychain"
            ];
            RunAtLoad = true;
          };
        };
      };
    };

  gnomeKeyringOptions =
    { lib, ... }:
    {
      key = "myCommon/fancy/ssh/gnome-keyring";
      options.myCommon.fancy.ssh.enableGnomeKeyringIntegration =
        lib.mkEnableOption "GNOME Keyring integration for SSH";
    };

  gnomeKeyringModule =
    {
      config,
      lib,
      ...
    }:
    {
      config = lib.mkIf config.myCommon.fancy.ssh.enableGnomeKeyringIntegration {
        services.gnome.gnome-keyring.enable = true;
        services.gnome.gcr-ssh-agent.enable = true;
        programs.ssh.startAgent = false;
      };
    };
in
{
  flake.modules = {
    homeManager.myCommon.imports = [
      appleKeychainOptions
      appleKeychainModule
    ];

    nixos.myCommon.imports = [
      gnomeKeyringOptions
      gnomeKeyringModule
    ];
  };
}
