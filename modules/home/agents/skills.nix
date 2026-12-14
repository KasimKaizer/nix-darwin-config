{
  config,
  inputs,
  lib,
  ...
}:
let
  mattpocock = [
    # one-time setup
    # "mattpocock/engineering/ask-matt"
    "mattpocock/engineering/setup-matt-pocock-skills"

    # Interview
    "mattpocock/productivity/grilling"
    "mattpocock/productivity/grill-me"
    "mattpocock/engineering/grill-with-docs" # grilling and domain-modeling
    "mattpocock/engineering/triage"
    "mattpocock/engineering/wayfinder"
    "mattpocock/engineering/improve-codebase-architecture" # grilling and codebase-design

    # Build
    "mattpocock/engineering/tdd"
    "mattpocock/engineering/code-review"
    "mattpocock/engineering/implement" # tdd and code-review
    "mattpocock/engineering/implement-spec" # tdd and code-review

    # Vocabulary
    "mattpocock/engineering/domain-modeling"
    "mattpocock/engineering/codebase-design"

    # engineering and productivity
    "mattpocock/engineering/to-spec"
    "mattpocock/engineering/to-tickets"
    "mattpocock/engineering/prototype"
    "mattpocock/engineering/diagnosing-bugs"
    "mattpocock/engineering/research"
    "mattpocock/engineering/pr"
    "mattpocock/engineering/retro"
    "mattpocock/engineering/wizard"
    "mattpocock/productivity/handoff"
    "mattpocock/productivity/teach"
    # "mattpocock/productivity/to-questionnaire"
    "mattpocock/productivity/wait-what"
    "mattpocock/productivity/writing-for-agents"

    # skipped for now
    # "mattpocock/in-progress/chief-of-staff"
    # "mattpocock/in-progress/claude-handoff"
    # "mattpocock/in-progress/loop-me"
    # "mattpocock/in-progress/perfect-docs"
    # "mattpocock/in-progress/setup-ts-deep-modules"
    # "mattpocock/in-progress/software-factory"
    # "mattpocock/in-progress/writing-shape"
    # "mattpocock/in-progress/writing-beats"
    # "mattpocock/in-progress/writing-fragments"
  ];

  pstack = [
    "pstack/unslop"
    "pstack/technical-writing"
    "pstack/sharpen"
    "pstack/create-verification-skill"
    "pstack/create-formal-verification-skill"
    "pstack/maintain-verification-skill"
    "pstack/maintain-formal-verification-skill"
  ];

  uizze = [
    # "uizze/anti-ui-slop"
    # "uizze/image-to-ui"
    # "uizze/ui-design"
    # "uizze/ui-radar"
    # "uizze/uizze-ui"
  ];

  kasimkaizer = [
    "kasimkaizer/teach-me"
  ];

  browserUse = [ "browser-use/browser-use" ];

  skillTarget = dest: {
    enable = true;
    inherit dest;
    structure = "link";
  };
in
{
  imports = [ inputs.agent-skills-nix.homeManagerModules.default ];

  programs.agent-skills = {
    enable = true;

    sources = {
      local = {
        path = ./skills;
        filter.maxDepth = 1;
      };

      mattpocock = {
        # github:mattpocock/skills
        path = inputs.mattpocock-skills;
        subdir = "skills";
        idPrefix = "mattpocock";
        filter.maxDepth = 2;
      };

      pstack = {
        # github:backnotprop/pstack
        path = inputs.pstack;
        subdir = "skills";
        idPrefix = "pstack";
        filter.maxDepth = 1;
      };

      uizze = {
        # github:uizze/uizze
        path = inputs.uizze;
        subdir = "skills";
        idPrefix = "uizze";
        filter.maxDepth = 1;
      };

      kasimkaizer = {
        # github:KasimKaizer/skills — skills live at the repo root, not under skills/
        path = inputs.kasimkaizer-skills;
        idPrefix = "kasimkaizer";
        filter.maxDepth = 1;
      };

      browser-use = {
        # github:browser-use/browser-use
        path = inputs.browser-use;
        subdir = "browser_use/skills";
        idPrefix = "browser-use";
        filter.maxDepth = 1;
      };
    };

    skills = {
      enableAll = [ "local" ];
      # Antigravity looks for SKILL.md one directory below its skills root.
      explicit = lib.genAttrs (mattpocock ++ pstack ++ uizze ++ kasimkaizer ++ browserUse) (
        id:
        let
          inherit (lib.lists) head tail;
          parts = lib.splitString "/" id;
        in
        {
          from = head parts;
          path = lib.concatStringsSep "/" (tail parts);
          rename = baseNameOf id;
        }
      );
    };

    # symlink-tree keeps /.system. An existing ~/.codex/skills without
    # .agent-skills-managed.json aborts activation; see CAVEATS.md.
    targets = {
      codex.enable = true;
      pi = {
        enable = true;
        dest = "${config.programs.pi-coding-agent.configDir}/skills";
      };
      copilot = skillTarget ".copilot/skills";
      grok = skillTarget ".grok/skills";
      antigravity = skillTarget ".gemini/config/skills";
    };
  };
}
