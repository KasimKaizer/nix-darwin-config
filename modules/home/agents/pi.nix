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

  # Router preset read by `llama serve --models-preset`. Section name is the model ID in Pi.
  # `-c` is pinned so --fit cannot silently shrink the window, and mmproj is skipped for text-only use.
  llamaModels = pkgs.writeText "llama-models.ini" ''
    version = 1

    [gemma4-e4b]
    hf-repo = llmfan46/gemma-4-E4B-it-ultra-uncensored-heretic-GGUF:Q4_K_M
    no-mmproj = true
    jinja = true
    ctx-size = 32768
    n-gpu-layers = all
    parallel = 1
    flash-attn = on
    cache-type-k = q8_0
    cache-type-v = q8_0
    cache-ram = 2048
    load-on-startup = false
  '';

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

      # The default 16k reserve eats a 32k local window before any work happens.
      compaction.modelOverrides."llama.cpp/gemma4-e4b" = {
        reserveTokens = 4096;
        keepRecentTokens = 6000;
      };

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

  # Built-in llama.cpp provider discovers models over this URL without `/login`.
  home.sessionVariables.LLAMA_BASE_URL = "http://127.0.0.1:9931";

  # Run the router only while you need it: foreground, Ctrl-C stops the server.
  home.shellAliases.llama-local = "llama serve --models-preset ${config.programs.pi-coding-agent.configDir}/llama-models.ini";

  home.file."${config.programs.pi-coding-agent.configDir}/llama-models.ini".source = llamaModels;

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
