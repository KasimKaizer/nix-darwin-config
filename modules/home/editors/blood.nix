{ pkgs, ... }:
let
  tsSrc = pkgs.fetchzip {
    url = "https://github.com/anomalyco/tree-sitter-blood/archive/53868306130cb4039580b2d12bf9d57684f93ab8.tar.gz";
    hash = "sha256-5QUow1++wPsIuoDDuCIO/WQfLENPzgGqlgAFRE8BxIc=";
  };
  upstream = pkgs.fetchzip {
    url = "https://github.com/anomalyco/blood/archive/0d07ddcf89721ce27cff19f8a346029fc0f28937.tar.gz";
    hash = "sha256-cKTClYp7lGg7g7yUDybvZFtJP488VRgGp9hx7z3NXhI=";
  };
  grammarArgs = {
    language = "blood";
    version = "0.1.0";
    src = tsSrc;
  };
  grammar = (pkgs.tree-sitter.buildGrammar.override { stdenv = pkgs.stdenv; }) grammarArgs;
  wasm =
    (pkgs.tree-sitter.buildGrammar.override { stdenv = pkgs.pkgsCross.wasi32.stdenv; })
      grammarArgs;
  blood =
    pkgs.runCommand "blood-0.0.22"
      {
        src = pkgs.fetchurl {
          url = "https://github.com/anomalyco/blood/releases/download/v0.0.22/blood-0.0.22-macos-arm64.tar.gz";
          hash = "sha256-wlmQ7/F4ffChvgSmYXP19Gwy0MnJB2bsOyinDW8X1cQ=";
        };
      }
      ''
        mkdir -p $out/bin $out/zed/grammars
        tar xzf $src -C $out
        ln -s ../blood ../blood-dev $out/bin
        cp -r ${upstream}/editors/zed/* $out/zed/
        cp ${wasm}/parser.wasm $out/zed/grammars/blood.wasm
      '';
in
{
  home.packages = [ blood ];
  home.file = {
    "Library/Application Support/Zed/extensions/installed/blood".source = "${blood}/zed";
    ".vscode/extensions/anomalyco.blood-0.1.0".source = "${upstream}/editors/textmate";
  };
  xdg.configFile = {
    "helix/runtime/grammars/blood.so".source = "${grammar}/parser";
    "helix/runtime/queries/blood".source = "${grammar}/queries";
  };
}
