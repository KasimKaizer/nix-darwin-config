{
  config,
  lib,
  pkgs,
  flakeDir,
  ...
}:
let
  homeDirectory = config.home.homeDirectory;

  remote = url: token: {
    transport = "http";
    inherit url;
    headers = lib.optionalAttrs (token != null) {
      Authorization = "Bearer ${token}";
    };
  };

  # Shared by the remaining agent clients. Each client adapts this shape.
  mcpServers = {
    context7 = remote "https://mcp.context7.com/mcp" config.sops.placeholder.zed_context7_api_key;
    grep_app = remote "https://mcp.grep.app" null;
  };

  toCopilot = _: server: {
    type = "http";
    inherit (server) url headers;
    tools = [ "*" ];
  };

  codexConfig = import ./codex.nix {
    inherit
      lib
      pkgs
      homeDirectory
      flakeDir
      ;
  };
in
{
  imports = [ codexConfig ];

  # sops-nix renders templates after this activation entry. Ensure target
  # directories exist even for clients that have not been launched yet.
  home.activation.mcpConfigDirectories = lib.hm.dag.entryBefore [ "sops-nix" ] ''
    $DRY_RUN_CMD ${pkgs.coreutils}/bin/mkdir -p \
      "${homeDirectory}/.codex" \
      "${homeDirectory}/.copilot"
  '';

  sops.secrets = {
    zed_context7_api_key = { };
  };

  # home.file would store the sops placeholder literally. Templates substitute it
  # at activation, so the Context7 bearer token is the vault secret.
  sops.templates."copilot-mcp-config.json" = {
    path = "${homeDirectory}/.copilot/mcp-config.json";
    mode = "0600";
    content =
      builtins.toJSON {
        mcpServers = lib.mapAttrs toCopilot mcpServers;
      }
      + "\n";
  };
}
