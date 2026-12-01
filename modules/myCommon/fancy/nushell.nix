{ ... }:
let
  homeManagerModule =
    {
      config,
      lib,
      pkgs,
      ...
    }:

    let
      cfg = config.myCommon.fancy.nushell;
    in
    {
      key = "myCommon/fancy/nushell";
      options.myCommon.fancy.nushell = {
        enable = lib.mkEnableOption "the common Nushell environment";

        trampoline = {
          bash.enable = lib.mkEnableOption "the Bash to Nushell interactive trampoline";
          zsh.enable = lib.mkEnableOption "the Zsh to Nushell interactive trampoline";
        };
      };

      config = lib.mkIf cfg.enable (
        lib.mkMerge [
          {
            home.shell = {
              enableShellIntegration = lib.mkDefault true;
              enableNushellIntegration = lib.mkDefault true;
            };

            programs = {
              # Nushell uses fish for external completions.
              fish.enable = true;

              nushell = {
                enable = true;
                # Fancy nushell requires unstable channel.
                package = lib.mkDefault pkgs.unstable.nushell;

                # Adopt the 26.11 default: load the Home Manager session
                # environment (home.sessionVariables, home.sessionPath) in
                # env.nu when Nushell starts without it.
                loadSessionVariables = lib.mkDefault true;

                settings.completions.external = {
                  enable = true;

                  completer = lib.hm.nushell.mkNushellInline ''
                    {|place|
                      let command_line = $place.command
                      let command = ($command_line | get 0)
                      let executable = (which $command | get 0.path? | default null)
                      let is_nushell_script = if $executable == null {
                        false
                      } else {
                        try {
                          (open --raw $executable
                            | lines
                            | first
                            | str replace "#!" ""
                            | split words
                            | any {|part| ($part | path basename) in [nu nushell] })
                        } catch {
                          false
                        }
                      }

                      if $is_nushell_script {
                        let native_command = ($command_line | skip 1 | prepend main)
                        let source_path = ($executable | to nuon)
                        let query = ($native_command | str join " " | to nuon)
                        let source_dir = ($executable | path dirname)
                        let code = $"source ($source_path); ($query) | commandline complete --detailed | to json"

                        try {
                          ^${lib.getExe config.programs.nushell.package} --no-config-file --no-history --include-path $source_dir --commands $code
                          | from json
                        } catch {
                          []
                        }
                      } else {
                        ${lib.getExe pkgs.fish} --command $'complete "--do-complete=($command_line | str join " ")"'
                        | $"value(char tab)description(char newline)" + $in
                        | from tsv --flexible --no-infer
                      }
                    }
                  '';
                };

                extraConfig = ''
                  source ${pkgs.nu_scripts}/share/nu_scripts/custom-completions/just/just-completions.nu
                '';
              };

              direnv = {
                enableNushellIntegration = true;
              };

              starship = {
                enable = true;
                presets = [ "pure-preset" ];

                settings = {
                  format = lib.concatStrings [
                    "$env_var"
                    "$username"
                    "$hostname"
                    "$directory"
                    "$nix_shell"
                    "$git_branch"
                    "$git_state"
                    "$git_status"
                    "$cmd_duration"
                    "$line_break"
                    "$character"
                  ];

                  character = {
                    success_symbol = "[\\$](purple)";
                    error_symbol = "[\\$](red)";
                    vimcmd_symbol = "[\\$](green)";
                  };

                  hostname = {
                    ssh_only = true;
                    format = "[$hostname](purple) ";
                  };

                  env_var = {
                    variable = "PROMPT_NAME";
                    style = "bright-black";
                    format = "[($env_value)]($style)";
                  };
                };
              };
            };
          }

          (lib.mkIf cfg.trampoline.bash.enable {
            programs.bash = {
              enable = true;

              # Home Manager places initExtra behind its interactive-shell guard.
              # A shell started with `-c` (for example, an agent terminal) must
              # forward that command to Nushell; `exec nu` alone would drop it.
              # Zed prefixes the command with `exec </dev/null`, which Nushell
              # does not understand, so strip that prefix first.
              initExtra = lib.mkOrder 200 ''
                if [[ -t 0 && -t 1 ]]; then
                  if [[ -n ''${BASH_EXECUTION_STRING-} ]]; then
                    nu_command=''${BASH_EXECUTION_STRING#exec </dev/null$'\n'}
                    exec ${lib.getExe config.programs.nushell.package} -c "$nu_command"
                  fi
                  exec ${lib.getExe config.programs.nushell.package}
                fi
              '';
            };

            # Escape hatch that bypasses Bash's rc file and therefore
            # does not trigger the trampoline again.
            programs.nushell.shellAliases.bashInteractive = "exec bash --norc -i";
          })

          (lib.mkIf cfg.trampoline.zsh.enable {
            programs.zsh = {
              enable = true;

              # initContent is written to .zshrc and therefore only runs
              # for interactive Zsh sessions. Forward `-c` commands to Nushell
              # instead of dropping them in the trampoline, stripping Zed's
              # `exec </dev/null` prefix that Nushell cannot parse.
              initContent = lib.mkOrder 200 ''
                if [[ -t 0 && -t 1 ]]; then
                  if [[ -n ''${ZSH_EXECUTION_STRING-} ]]; then
                    nu_command=''${ZSH_EXECUTION_STRING#exec </dev/null$'\n'}
                    exec ${lib.getExe config.programs.nushell.package} -c "$nu_command"
                  fi
                  exec ${lib.getExe config.programs.nushell.package}
                fi
              '';
            };

            # Escape hatch that bypasses .zshrc and therefore the trampoline.
            programs.nushell.shellAliases.zshInteractive = "exec zsh --no-rcs -i";
          })

          # On Darwin, programs.man.package defaults to null, so the man cache
          # enabled by fish is a no-op that only produces a warning.
          (lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
            programs.man.generateCaches = false;
          })
        ]
      );
    };
in
{
  flake.modules.homeManager.myCommon.imports = [
    homeManagerModule
  ];
}
