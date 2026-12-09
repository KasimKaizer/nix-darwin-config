# Agent instructions

## Edit the configuration

1. Run `git status --short`. Search for the requested name and aliases with `rg`.
2. Read the module that defines the setting and check its `default.nix` import list. For a new setting, use the [module map](modules/home/agents/skills/nix-darwin-home-manager/SKILL.md#classify).
3. For Nix edits, read the [Nix conventions](NIX-STYLE.md). Use Nix MCP to verify package names and options.
4. Edit the module that defines the setting. Import any new module. Leave unrelated files alone.
5. If you add a Nix file, ask before running `git add -N`. If the file stays untracked, report that flake evaluation excludes it.
6. Run the [verification checks](#verify-the-changes). Once the Nix checks pass, tell the user to run `nixswitch`. Never run `nixswitch` yourself.

## Verify the changes

Run `git diff --check`. If `git status --short` shows staged changes, also run `git diff --cached --check`.

For Nix changes, run these commands in order. Replace `<hostname>` with the target host's key in `flake.nix`.

1. `nix fmt`
2. `nix flake check --no-build`
3. `nix eval .#darwinConfigurations.<hostname>.config.system.build.toplevel.drvPath`

For Homebrew changes, evaluate the target host's `homebrew.brews` and `homebrew.casks` before you recommend `nixswitch`. Homebrew uses `cleanup = "zap"` to remove undeclared packages.

If you add overlapping packages to one `home.packages` profile, run the [package collision check](modules/home/agents/skills/nix-darwin-home-manager/SKILL.md#package-profile-collision-checks).

When you need to build, prefer `nix build --no-link`. Report any checks you skip.

## Guardrails

- Declare Homebrew changes in Nix. Do not run `brew install`, `brew tap`, or `mas install`.
- Change managed macOS defaults in `modules/darwin/`, not with `defaults write`.
- Edit Zed and VS Code settings in `modules/home/editors/`. Edit agent configuration and skills in `modules/home/agents/`. Do not edit deployed copies.
- Keep secret values out of this repo. Store them in the private vault at `inputs.nix-secrets`. Follow the [SOPS guide](modules/home/agents/skills/nix-darwin-home-manager/references/secrets.md) for `sops.secrets`, `sops.templates`, and `config.sops.placeholder.*`. Never read vault paths with `builtins.readFile` or decrypt vault contents into chat. Use the SOPS editor, a file, or standard input to keep plaintext out of shell arguments and history.
- Keep `darwinConfigurations` and explicit module imports unless the user requests a migration. Leave `home.stateVersion` and `system.stateVersion` unchanged.
- Get explicit user approval before you stage, commit, push, or run a destructive Git command. Ask before you run `nixup` or `nixgc`.

## Git commits

- Prefer `<area>: <Capitalized imperative summary>` without a final period. Example: `agents/opencode: Stage OpenAI OAuth in sandbox`.
- Commit one logical change at a time. Add a short body if the subject omits why the change is needed or what it must preserve.
- Before you stage, check `git status --short` and `git diff --cached`. Stage only approved changes. Get approval before you include pre-existing edits.
- Before you commit, check `git diff --cached` for secrets and unrelated changes. Run the relevant verification checks.
