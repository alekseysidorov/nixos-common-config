{ ... }:

let
  baseAgentsPackages =
    pkgs: with pkgs; [
      codex
    ];
in

{
  flake.modules = {
    homeManager.agentsDev =
      { pkgs, ... }:
      {
        home.packages = baseAgentsPackages pkgs;
      };

    nixos.agentsDev =
      { pkgs, ... }:
      {
        environment.systemPackages = baseAgentsPackages pkgs;
      };

    darwin.agentsDev =
      { pkgs, ... }:
      {
        environment.systemPackages = baseAgentsPackages pkgs;
      };
  };
}
