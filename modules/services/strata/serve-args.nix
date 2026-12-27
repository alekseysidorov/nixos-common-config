{
  lib,
  cfg,
}:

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
