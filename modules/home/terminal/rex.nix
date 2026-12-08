{
  config,
  lib,
  pkgs,
  flakeDir,
  homeDirectory,
  ...
}:
let
  projectRoots = [
    "${homeDirectory}/Developer/projects"
    "${homeDirectory}/Developer/web-projects"
    "${homeDirectory}/Developer/IdeaProjects"
    "${homeDirectory}/Developer/Exercism"
  ];
in
{
  # Keep the app's bundled CLI first even after zsh's PATH setup.
  programs.zsh.initContent = lib.mkOrder 2100 /* zsh */ ''
    if [[ -n "$REX_BIN_DIR" ]]; then
      export PATH="$REX_BIN_DIR:$PATH"
    fi

    if [[ -n "$REX_BLOCK" ]]; then
      zmodload zsh/complist
      zstyle ':completion:*:*:cd:*' menu select

      rex_cd_space() {
        zle .self-insert
        if [[ $LBUFFER == 'cd ' && -z $RBUFFER ]]; then
          zle list-choices
        fi
      }

      zle -N rex_cd_space
      bindkey -M viins ' ' rex_cd_space
    fi
  '';

  xdg.configFile."rex/init.lua".text = /* lua */ ''
    local terminal = "com.superlogical.terminal"
    local home = ${builtins.toJSON homeDirectory}
    local flake_dir = ${builtins.toJSON flakeDir}
    local project_roots = ${lib.generators.toLua { } projectRoots}
    local state_dir = ${builtins.toJSON "${config.xdg.stateHome}/rex"}
    local session_dir = state_dir .. "/project-sessions"

    local function checked(value, err)
      if value == nil then error(tostring(err), 0) end
      return value
    end

    local function basename(path)
      return path:match("([^/]+)$") or path
    end

    local function directory_item(path, icon, detail)
      local display_path = path
      if path:sub(1, #home + 1) == home .. "/" then
        display_path = "~" .. path:sub(#home + 1)
      end
      return { id = path, title = basename(path), subtitle = display_path, icon = icon, detail = detail }
    end

    local function read_file(path)
      local file = io.open(path, "r")
      if not file then return nil end
      local contents = file:read("*a")
      file:close()
      return contents
    end

    local function open_directory(item)
      local resolved = rex.exec{
        "${lib.getExe' pkgs.coreutils "realpath"}", "--canonicalize-existing", "--zero", "--", item.id,
      }
      if not resolved or not resolved.ok then error("This directory no longer exists", 0) end
      local path = resolved.stdout:sub(1, -2)
      local directory = rex.exec{ "${lib.getExe' pkgs.coreutils "test"}", "-d", path }
      if not directory or not directory.ok then error("This path is not a directory", 0) end
      local digest = checked(rex.exec({ "${lib.getExe' pkgs.coreutils "sha256sum"}" }, { stdin = path }))
      if not digest.ok then error("Cannot calculate Rex session key", 0) end
      local session_key = assert(digest.stdout:match("^%x+"))
      local mapping = session_dir .. "/" .. session_key
      local previous_id = read_file(mapping)
      if not previous_id then
        local legacy = read_file(state_dir .. "/project-sessions.json")
        if legacy then previous_id = checked(rex.json.decode(legacy))[path] end
      end

      local mkdir = rex.exec{ "${lib.getExe' pkgs.coreutils "mkdir"}", "--parents", "--mode=700", session_dir }
      if not mkdir or not mkdir.ok then error("Cannot create Rex project state directory", 0) end

      local sessions = checked(rex.call("session.list"))
      for _, session in ipairs(sessions.sessions or {}) do
        if session.session_id == previous_id then
          rex.client.queue("session.select", { session_id = previous_id })
          return
        end
      end

      local label = item.title
      if item.detail then label = label .. " · " .. item.detail end
      for _, session in ipairs(sessions.sessions or {}) do
        if session.label == label then
          label = label .. " (" .. basename(path:match("^(.*)/[^/]+$") or "/") .. ")"
          break
        end
      end

      local created = checked(rex.call("session.create", {
        idempotency_key = session_key .. (previous_id or ""),
        label = label,
        initial_windows = { { layout = rex.layout.block{
          flavor = "com.superlogical.terminal.shell",
          options = { cwd = path },
        } } },
      }))
      -- Each directory has its own mapping so concurrent opens never replace
      -- the mapping for another project or worktree.
      local temp = checked(rex.exec{ "${lib.getExe' pkgs.coreutils "mktemp"}", "--", mapping .. ".XXXXXXXX" })
      if not temp.ok then error("Cannot write Rex project session mapping", 0) end
      local temporary = temp.stdout:gsub("\n$", "")
      local output = assert(io.open(temporary, "w"))
      assert(output:write(created.session_id))
      assert(output:close())
      assert(os.rename(temporary, mapping))

      rex.client.queue("session.select", { session_id = created.session_id })
    end

    local function pick_directory(title, items)
      local path, reason, detail = rex.ui.pick{ title = title, placeholder = "Filter", items = items }
      if not path then
        if reason and reason ~= "cancelled" then error(detail or ("Could not open picker: " .. reason), 0) end
        return
      end
      for _, item in ipairs(items) do
        if item.id == path then
          open_directory(item)
          return
        end
      end
    end

    rex.action{
      name = "project_picker",
      title = "Switch Project…",
      run = function(ctx)
        if not ctx.block_id then error("Focus a terminal first", 0) end
        local items = { directory_item(flake_dir, "folder") }
        local seen = { [flake_dir] = true }
        for _, root in ipairs(project_roots) do
          local listing = checked(rex.block.call(terminal, "list_dir", { block_id = ctx.block_id, path = root }))
          for _, entry in ipairs(listing.entries or {}) do
            local path = root .. "/" .. entry.name
            if entry.name:sub(1, 1) ~= "." and not seen[path] then
              table.insert(items, directory_item(path, "folder"))
              seen[path] = true
            end
          end
        end
        table.sort(items, function(a, b) return a.title:lower() < b.title:lower() end)
        pick_directory("Switch project", items)
      end,
    }

    rex.action{
      name = "worktree_picker",
      title = "Switch Git Worktree…",
      run = function(ctx)
        if not ctx.block_id then error("Focus a terminal first", 0) end
        local process = checked(rex.block.call(terminal, "process", { block_id = ctx.block_id }))
        local path = (process.foreground or {}).cwd or (process.child or {}).cwd
        if not path or path == "" then error("Cannot determine the terminal directory", 0) end
        local result = checked(rex.exec({
          "${lib.getExe pkgs.git}", "worktree", "list", "--porcelain", "-z",
        }, { cwd = path }))
        if not result.ok then error("The focused terminal is not in a Git repository", 0) end

        local items = {}
        for record in result.stdout:gmatch("(.-)%z%z") do
          local worktree = record:match("^worktree ([^%z]+)")
          if worktree and not record:find("%zprunable") and not record:find("%zbare") then
            local branch = record:match("%zbranch refs/heads/([^%z]+)")
            local detail = branch or basename(worktree:match("^(.*)/[^/]+$") or "/")
            table.insert(items, directory_item(worktree, "branch", detail))
          end
        end
        pick_directory("Switch Git worktree", items)
      end,
    }

    rex.bind("ctrl+cmd+p", "project_picker")
    rex.bind("ctrl+cmd+t", "worktree_picker")
  '';
}
