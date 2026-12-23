{
  config,
  lib,
  pkgs,
  flakeDir,
  ...
}:
let
  homeDirectory = config.home.homeDirectory;
  jsonFormat = pkgs.formats.json { };

  remote =
    url: token:
    {
      inherit url;
    }
    // lib.optionalAttrs (token != null) {
      headers.Authorization = "Bearer ${token}";
    };

  mcpServers = {
    context7 = remote "https://mcp.context7.com/mcp" config.sops.placeholder.zed_context7_api_key;
    grep_app = remote "https://mcp.grep.app" null;
    browser-use = {
      command = lib.getExe pkgs.uv;
      args = [
        "tool"
        "run"
        "--from"
        "git+https://github.com/browser-use/browser-use.git@f109c3840bbbc707277928d5ffc0b3d3626f261b"
        "browser-use"
        "--cli-mcp"
      ];
    };
  };

  toCodex =
    _: server:
    removeAttrs server [ "headers" ]
    // lib.optionalAttrs (server ? headers) { http_headers = server.headers; };

  toCopilot =
    _: server:
    server
    // {
      type = if server ? url then "http" else "local";
      tools = lib.lists.singleton "*";
    };

  toAntigravity =
    _: server:
    if server ? url then removeAttrs server [ "url" ] // { serverUrl = server.url; } else server;

  codexConfig = import ./codex.nix {
    inherit
      lib
      pkgs
      homeDirectory
      flakeDir
      ;
    mcpServers = lib.mapAttrs toCodex mcpServers;
  };

  piConfig = import ./pi.nix {
    inherit
      config
      lib
      pkgs
      mcpServers
      ;
  };
in
{
  imports = [
    codexConfig
    piConfig
  ];

  # Grok exposes Plan mode as a launch flag.
  home.shellAliases.grok = "grok --no-plan";

  home.packages = lib.lists.singleton pkgs.uv;

  home.file.".copilot/settings.json".source = jsonFormat.generate "copilot-settings.json" {
    defaultMode = "autopilot";
    defaultPermissionMode = "assisted";
    disabledMcpServers = [
      "github-mcp-server"
      "githubiq"
      "workiq"
      "github-copilot-browser"
    ];
  };

  home.activation.antigravitySettings = lib.hm.dag.entryAfter [ "linkGeneration" ] (
    lib.hm.generators.mkImpureConfigMerger {
      inherit pkgs;
      format = "json";
      empty = "{}";
      jqOperation = "$dynamic + $static";
      path = "${homeDirectory}/.gemini/antigravity-cli/settings.json";
      staticSettings = jsonFormat.generate "antigravity-settings.json" {
        agentMode = "auto";
      };
    }
  );

  sops.secrets.zed_context7_api_key = { };

  sops.templates = {
    "copilot-mcp-config.json" = {
      path = "${homeDirectory}/.copilot/mcp-config.json";
      mode = "0600";
      content = builtins.toJSON { mcpServers = lib.mapAttrs toCopilot mcpServers; } + "\n";
    };

    "grok-managed-config.toml" = {
      path = "${homeDirectory}/.grok/managed_config.toml";
      mode = "0600";
      file = (pkgs.formats.toml { }).generate "grok-managed-config.toml" {
        features = {
          ask_user_question = false;
          image_gen = true;
          video_gen = false;
        };

        mcp_servers = mcpServers;

        plugins.disabled = lib.lists.singleton "browser-use";

        skills.disabled = [
          "build-with-ai"
          "game-assets"
          "imagine-video"
          "resume-claude"
          "resume-codex"
          "resume-cursor"
          "resume-grok"
        ];

        ui.permission_mode = "auto";
      };
    };

    "antigravity-mcp-config.json" = {
      path = "${homeDirectory}/.gemini/config/mcp_config.json";
      mode = "0600";
      content = builtins.toJSON { mcpServers = lib.mapAttrs toAntigravity mcpServers; } + "\n";
    };
  };
}
