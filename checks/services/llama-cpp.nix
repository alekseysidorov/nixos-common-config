{
  inputs,
  self,
  lib,
  ...
}:

{
  perSystem =
    {
      system,
      ...
    }:
    let
      pkgs = inputs.nixpkgs.legacyPackages.${system};
    in
    lib.optionalAttrs (system == "aarch64-darwin") {
      checks =
        let
          # Cover scalar, boolean, and repeated settings; the model path's
          # space catches accidental shell-string parsing in the launchd argv.
          settings = {
            ctx-size = 32768;
            flash-attn = "on";
            host = "127.0.0.1";
            model = "/models/Qwen 4.gguf";
            no-mmap = true;
            port = 9931;
            threads = [
              6
              12
            ];
          };

          enabledSystem = inputs.nix-darwin.lib.darwinSystem {
            inherit system;

            modules = [
              self.modules.darwin.llama-cpp
              {
                services.llama-cpp = {
                  enable = true;
                  inherit settings;
                };
                system.stateVersion = 6;
              }
            ];
          };

          enabled = enabledSystem.config;
          agent = enabled.launchd.user.agents.llama-cpp;
          serverExe = lib.getExe' pkgs.llama-cpp "llama-server";

          disabledSystem = inputs.nix-darwin.lib.darwinSystem {
            inherit system;

            modules = [
              self.modules.darwin.llama-cpp
              { system.stateVersion = 6; }
            ];
          };
        in
        {
          test-llama-cpp-darwin =
            assert
              agent.serviceConfig.ProgramArguments == [
                serverExe
                "--ctx-size"
                "32768"
                "--flash-attn"
                "on"
                "--host"
                "127.0.0.1"
                "--model"
                "/models/Qwen 4.gguf"
                "--no-mmap"
                "--port"
                "9931"
                "--threads"
                "6"
                "--threads"
                "12"
              ];
            assert agent.serviceConfig.RunAtLoad;
            assert agent.serviceConfig.KeepAlive.SuccessfulExit == false;
            assert agent.serviceConfig.ThrottleInterval == 300;
            # The pinned aarch64-darwin package enables Metal by default.
            assert builtins.elem "-DGGML_METAL:BOOL=TRUE" pkgs.llama-cpp.cmakeFlags;
            pkgs.runCommand "test-llama-cpp-darwin" { } "touch $out";

          test-llama-cpp-darwin-disabled =
            assert !(disabledSystem.config.launchd.user.agents ? "llama-cpp");
            pkgs.runCommand "test-llama-cpp-darwin-disabled" { } "touch $out";
        };
    };
}
