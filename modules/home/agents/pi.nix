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

  rexGitLog = pkgs.writeShellScript "rex-git-log" ''
    set -eu
    exec "''${REX_BIN_DIR:+$REX_BIN_DIR/}rex" split -b "''${REX_BLOCK:?Run rex-git-log inside Rex}" \
      --split=right --keep-open --label "Git Log" -c "$PWD" -- \
      ${lib.getExe pkgs.git} --no-pager log --graph --decorate --oneline --all
  '';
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
      defaultProvider = "bansos";
      defaultModel = "deepseek-v4.1-flash-free";
      defaultThinkingLevel = "high";
      hideThinkingBlock = true;

      packages = [
        "npm:@narumitw/pi-usage"
        "npm:@tintinweb/pi-subagents"
        "npm:pi-bansos"
        "npm:pi-background"
        "npm:pi-context-view"
        "npm:pi-github-copilot-auto"
        "npm:pi-web-access"
      ];
    };
  };

  home.file."${config.programs.pi-coding-agent.configDir}/extensions/rex.ts".text = /* typescript */ ''
    import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";

    export default function (pi: ExtensionAPI) {
      pi.registerCommand("diff", {
        description: "Open the Git diff in tuicr in a Rex split",
        handler: async (_args, ctx) => {
          const { code, stderr } = await pi.exec("rex-git-diff", [], { cwd: ctx.cwd });
          if (code !== 0) ctx.ui.notify(stderr.trim() || "Could not open the diff pane.", "error");
        },
      });

      pi.registerCommand("glog", {
        description: "Open the Git log in a Rex split",
        handler: async (_args, ctx) => {
          const { code, stderr } = await pi.exec("${rexGitLog}", [], { cwd: ctx.cwd });
          if (code !== 0) ctx.ui.notify(stderr.trim() || "Could not open the log pane.", "error");
        },
      });
    }
  '';

  home.activation.piSubagentsSettings = lib.hm.dag.entryAfter [ "linkGeneration" ] (
    lib.hm.generators.mkImpureConfigMerger {
      inherit pkgs;
      format = "json";
      empty = "{}";
      jqOperation = "$dynamic + $static";
      path = "${config.programs.pi-coding-agent.configDir}/subagents.json";
      staticSettings = (pkgs.formats.json { }).generate "pi-subagents-settings.json" {
        showModel = true;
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
