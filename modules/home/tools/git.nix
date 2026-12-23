{ lib, pkgs, ... }:
let
  rexGitDiff = pkgs.writeShellScriptBin "rex-git-diff" /* bash */ ''
    set -eu
    exec "''${REX_BIN_DIR:+$REX_BIN_DIR/}rex" split -b "''${REX_BLOCK:?Run rex-git-diff inside Rex}" \
      --split=right --ratio 55 --label "Diff" -c "$PWD" -- \
      ${lib.getExe pkgs.tuicr} -w
  '';
in
{
  home.packages = lib.lists.singleton rexGitDiff;

  programs.git = {
    enable = true;
    settings = {
      init.defaultBranch = "main";
      user = {
        name = "Kasim Kaizer";
        email = "155087257+KasimKaizer@users.noreply.github.com";
      };
    };
    signing.format = "openpgp";
  };

  programs.gh = {
    enable = true;
    settings = {
      git_protocol = "https";
      prompt = "enabled";
      aliases.co = "pr checkout";
    };
  };

  programs.lazygit = {
    enable = true;
  };

  programs.tuicr = {
    enable = true;
    settings = {
      theme = "tokyo-night-storm";
      diff_view = "unified";
      wrap = true;
      show_file_list = false;
      include_untracked = true;
    };
  };

  programs.worktrunk = {
    enable = true;
    enableZshIntegration = true;
    settings.merge.squash = false;
  };
}
