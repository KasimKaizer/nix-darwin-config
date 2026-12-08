{
  config,
  lib,
  pkgs,
  mcpServers,
}:
let
  searchProviders = [
    "exa"
    "parallel"
  ];
  readSecret =
    name: "!${lib.getExe' pkgs.coreutils "cat"} ${lib.escapeShellArg config.sops.secrets.${name}.path}";
in
{
  programs.pi-coding-agent = {
    enable = true;
    extraPackages = lib.lists.singleton pkgs.nodejs;
    mutableSettings = true;

    settings.packages = [
      "npm:@tintinweb/pi-subagents@0.26.3"
      "npm:pi-web-access@0.48.0"
    ];
  };

  home.file."${config.programs.pi-coding-agent.configDir}/web-search.json".source =
    (pkgs.formats.json { }).generate "pi-web-search.json"
      {
        exaApiKey = readSecret "zed_exa_api_key";
        parallelApiKey = readSecret "feynman_parallel_api_key";
        webSearch.allowedProviders = searchProviders;
        searchRouting = {
          providers = searchProviders;
          fallbackOn = [
            "transient"
            "quota"
            "network"
            "invalid-response"
            "empty"
            "domain-miss"
          ];
        };
        fetch.allowedModes = [
          "readable"
          "raw"
        ];
        fetchRouting.providers = lib.lists.singleton "http";
      };

  sops.secrets = {
    zed_exa_api_key = { };
    feynman_parallel_api_key = { };
  };

  sops.templates."pi-mcp.json" = {
    path = "${config.programs.pi-coding-agent.configDir}/mcp.json";
    mode = "0600";
    content = builtins.toJSON { mcpServers = removeAttrs mcpServers [ "grep_app" ]; } + "\n";
  };
}
