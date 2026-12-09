# Nix conventions

## Modules

- Use `inputs`, `hostname`, `homeDirectory`, and `flakeDir` from `specialArgs`. Do not hardcode host facts or paths such as `/Users/ew`.
- Use `darwin`, not `macos`, in filenames and module names. Put `darwinModules` before other module types.
- Separate unrelated options with a blank line. Order categories as follows: environment variables, aliases, packages, XDG configuration, and program-specific configuration.
- Write category comments in uppercase without a period: `# DOCK`. Prefix multiline code strings with a language comment such as `/* bash */`.
- When both forms are equivalent, apply `lib.mkIf` to individual options rather than the whole set.
- Refer to configurable options through `config.*`. Use `let` for computed derivations, helpers, and reused executable paths.

## Expressions and packages

- Prefer `lib.lists.singleton` for a one-item list. Inherit library functions from their namespace, as in `inherit (lib.lists) head;`. Use `inherit (lib) name;` for top-level functions.
- Destructure attribute-set arguments to show which values the function uses.
- In aliases, prefer `${lib.getExe pkgs.<package>}` over a bare command name. If several aliases use the same executable, bind its path once.
- Define inline packages with `pkgs.callPackage` and destructured arguments. If the package definition is separate from the module's main task, put it in an imported file. For inline source, call `writeText` directly in `src`.
- Prefer an equivalent library function or module option over a `builtins.*` call. Keep necessary calls such as `builtins.toJSON`. If you need recursion, prefer `let` or an explicit fixpoint helper over `rec`.
- If a path must retain derivation context, use `"${path}"` instead of `toString`.

## Commands

- Prefer `nix build`, `nix eval`, and `nix flake check` over legacy commands such as `nix-build`. Pass flake references to `nix`. Do not call `builtins.getFlake`.
- To locate an input's source, run `nix flake archive --json` instead of searching `/nix/store`. Use the literal path from the output in a separate command.
- Prefer long options in scripts and documented commands. Short options are fine in interactive commands.
- If `jq` can process the command's JSON output, use `jq` instead of Python.
