{
  config,
  pkgs,
  lib,
  ...
}:
# Zed is installed as a Homebrew cask (see modules/darwin/homebrew.nix). Only its
# config is managed here.
#
# Design: the repo holds the PERMANENT baseline, but
# ~/.config/zed must stay a set of normal, writable files so Zed can rewrite them
# and so settings can be tweaked on the fly while experimenting. So instead of
# symlinking read-only store files (home.file / xdg.configFile), every `nixswitch`
# COPIES the baseline into place, overwriting any ad-hoc experiments. Anything you
# want to keep goes into this repo.
#
# Exception: settings.json holds API keys. It is rendered by sops-nix templates
# (placeholders → secrets at activation) and symlinked into place — same pattern
# as ssh-config / exercism-user.json. Never written to the Nix store in plaintext.
let
  zedDir = "${config.home.homeDirectory}/.config/zed";

  # Non-secret files. Tokens are expanded now (build time); no secrets involved.
  subst =
    lib.replaceStrings
      [
        "@ZED_DIR@"
        "@BLOOD@"
        "@CODEX@"
        "@PYTHON@"
        "@UV@"
      ]
      [
        zedDir
        "${config.home.profileDirectory}/bin/blood"
        (lib.getExe pkgs.codex)
        "${pkgs.python3}/bin/python3"
        (lib.getExe pkgs.uv)
      ];

  settingsContent = builtins.readFile ./zed/settings.json;

  tasksFile = pkgs.writeText "zed-tasks.json" (subst (builtins.readFile ./zed/tasks.json));
  toggleFile = pkgs.writeTextFile {
    name = "zed-toggle-disable-ai.py";
    executable = true;
    text = subst (builtins.readFile ./zed/toggle_disable_ai.py);
  };
  keymapFile = ./zed/keymap.json;
in
{
  # ssh_box_user is declared in tools/ssh.nix.
  # Render settings.json with secrets substituted in-process by sops-nix
  sops.templates."zed-settings.json" = {
    path = "${zedDir}/settings.json";
    mode = "0600";
    content =
      lib.replaceStrings
        [
          "@ZED_SSH_BOX_USER@"
          "@ZED_CONTEXT7_API_KEY@"
        ]
        [
          config.sops.placeholder.ssh_box_user
          config.sops.placeholder.zed_context7_api_key
        ]
        (subst settingsContent);
  };

  # Primary editor tooling. Shared language servers and formatters used by both
  # Zed and Helix live here
  home.packages = with pkgs; [
    # Python
    python3
    uv
    pyrefly
    ruff
    python3Packages.pytest
    python3Packages.pytest-cov
    (python3Packages.debugpy.overridePythonAttrs (previousAttrs: {
      # Nixpkgs uses an absolute LLDB path, but this test expects bare `lldb`.
      disabledTests = (previousAttrs.disabledTests or [ ]) ++ [ "test_lldb_command" ];
    }))
    # Nix
    nixd
    nixfmt
    # Shell
    bash-language-server
    shfmt
    # Go
    go
    gopls
    delve
    # Java for Zed's language server and Gradle wrappers.
    temurin-bin-25
    # TypeScript / JavaScript
    nodejs
    prettier
    typescript
    # Markdown
    markdown-oxide
    # Azure IaC (Zed's Bicep extension installs its server with `dotnet tool`).
    # Microsoft's prebuilt SDK: source builds of .NET often miss the darwin cache.
    dotnetCorePackages.sdk_8_0-bin
    terraform
    terraform-ls
  ];

  home.activation.zedConfig = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    zedDir="${zedDir}"
    ${pkgs.coreutils}/bin/mkdir -p "$zedDir"

    # Non-secret configs: overwrite the baseline, keep them writable.
    # settings.json is owned by sops.templates."zed-settings.json" (above).
    ${pkgs.coreutils}/bin/install -m 0644 ${keymapFile} "$zedDir/keymap.json"
    ${pkgs.coreutils}/bin/install -m 0644 ${tasksFile} "$zedDir/tasks.json"
    ${pkgs.coreutils}/bin/install -m 0755 ${toggleFile} "$zedDir/toggle_disable_ai.py"
  '';
}
