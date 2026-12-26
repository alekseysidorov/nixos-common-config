# The serve invocation shared by every realization: `strata serve --profile
# <ref>` plus explicit --host/--port overrides when the operator sets them.
# One source of truth keeps the launchd and systemd units on one command.
lib: cfg:
[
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
]
