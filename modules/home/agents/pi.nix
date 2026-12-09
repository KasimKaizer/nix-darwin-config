{
  config,
  lib,
  pkgs,
  mcpServers,
}:
let
  searchProviders = [
    "keenable"
    "exa"
    "parallel"
  ];
  readSecret =
    name: "!${lib.getExe' pkgs.coreutils "cat"} ${lib.escapeShellArg config.sops.secrets.${name}.path}";
in
{
  programs.pi-coding-agent = {
    enable = true;
    configDir = "${config.xdg.configHome}/pi";

    # Pi launched outside a Home Manager shell still needs the XDG profile path.
    package = pkgs.callPackage (
      {
        makeWrapper,
        pi-coding-agent,
        symlinkJoin,
      }:
      symlinkJoin {
        name = "pi-coding-agent-configured-${pi-coding-agent.version}";
        inherit (pi-coding-agent) meta;
        paths = lib.lists.singleton pi-coding-agent;
        nativeBuildInputs = lib.lists.singleton makeWrapper;
        postBuild = /* bash */ ''
          wrapProgram "$out/bin/pi" \
            --set-default PI_CODING_AGENT_DIR ${lib.escapeShellArg config.programs.pi-coding-agent.configDir}
        '';
      }
    ) { };
    extraPackages = lib.lists.singleton pkgs.nodejs;
    mutableSettings = true;

    settings = {
      defaultProvider = "openai-codex";
      defaultModel = "gpt-6.2-sol";
      defaultThinkingLevel = "high";

      packages = [
        "npm:@narumitw/pi-usage@0.70.5"
        "npm:@tintinweb/pi-subagents@0.26.3"
        "npm:pi-web-access@0.48.0"
      ];
    };
  };

  home.activation.piSubagentsSettings = lib.hm.dag.entryAfter [ "linkGeneration" ] (
    lib.hm.generators.mkImpureConfigMerger {
      inherit pkgs;
      format = "json";
      empty = "{}";
      jqOperation = "$dynamic + $static";
      path = "${config.programs.pi-coding-agent.configDir}/subagents.json";
      staticSettings = (pkgs.formats.json { }).generate "pi-subagents-settings.json" {
        workflowToolExposure = "skill";
      };
    }
  );

  home.file."${config.programs.pi-coding-agent.configDir}/web-search.json".source =
    (pkgs.formats.json { }).generate "pi-web-search.json"
      {
        exaApiKey = readSecret "zed_exa_api_key";
        keenableApiKey = readSecret "keenable_api_key";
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
    keenable_api_key = { };
    feynman_parallel_api_key = { };
  };

  sops.templates."pi-mcp.json" = {
    path = "${config.programs.pi-coding-agent.configDir}/mcp.json";
    mode = "0600";
    content =
      builtins.toJSON {
        mcpServers = removeAttrs mcpServers [ "grep_app" ] // {
          context7 = mcpServers.context7 // {
            exposure = "direct";
          };
        };
      }
      + "\n";
  };
}
