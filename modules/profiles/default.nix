myCommonInputs:
{ ... }:
{
  imports = [
    ./agents-dev.nix
    ./base-dev.nix
    ./dev-tools.nix
    ./fonts.nix
    ./localization.nix
    ./networking.nix
    ./nix-dev.nix
    ./rust-dev.nix
    ./serial-dev.nix
  ];
}
