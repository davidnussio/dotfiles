-- Rex configuration, migrated from zellij (~/.config/zellij/config.kdl)
-- and Ghostty. Ghostty had no key bindings to migrate.

-- cmd+k clears the terminal (by choice); the session picker moves to shift+cmd+k.
rex.bind("cmd+k", "com.superlogical.terminal.clear")
rex.bind("shift+cmd+k", "session.switch")

-- Previous/next session, like cmd+shift+[ and ] for tabs.
rex.bind("ctrl+cmd+[", "session.previous")
rex.bind("ctrl+cmd+]", "session.next")

-- zellij normal mode (config.kdl:31-41). Alt navigation stays out of
-- Neovim's ctrl+h/j/k/l path.
-- rex.bind("alt+h", "pane.focus", { direction = "left" })
-- rex.bind("alt+left", "pane.focus", { direction = "left" })
-- rex.bind("alt+l", "pane.focus", { direction = "right" })
-- rex.bind("alt+j", "pane.focus", { direction = "down" })
-- rex.bind("alt+down", "pane.focus", { direction = "down" })
-- rex.bind("alt+k", "pane.focus", { direction = "up" })
-- rex.bind("alt+up", "pane.focus", { direction = "up" })
-- rex.bind("alt+n", "pane.split.auto")
-- rex.bind("alt+z", "pane.zoom")
-- rex.bind("alt+t", "client.tab.new")
-- rex.bind("alt+[", "client.tab.previous")
-- rex.bind("alt+]", "client.tab.next")

-- Layouts, ported from ~/.config/zellij/layouts. Each one adds its tabs to
-- the current session, in the directory of the focused pane.
--   palette: "Open layout…"     shell: rex do layout name=dev [cwd=DIR]
-- A tab is { label, pane } and focus = true picks the tab shown at the end.
-- A pane is a command ({ "nvim" }), nothing for a shell, or a split:
--   split("horizontal", a, b) puts a and b side by side (zellij "vertical"),
--   split("vertical", a, b) puts a above b; an optional ratio comes last.
local function split(dir, a, b, ratio)
  return { split = { dir, ratio or 0.5, a or {}, b or {} } }
end

local layouts = {
  dev = {
    { "ai", { "claude" } },
    { "editor", { "nvim" } },
    { "terminal" },
    { "finder", { "yazi" }, focus = true },
    { "git", { "lazygit" } },
  },
  term = {
    { "editor", { "nvim" } },
    { "terminal", focus = true },
    { "git", { "lazygit" } },
  },
  finder = {
    { "finder", { "yazi" } },
    { "terminal" },
  },
  -- watch isn't installed: viddy (in mise.toml) refreshes every 2 seconds.
  ["macos-forensics"] = {
    { "overview", { "btop" }, focus = true },
    { "processes", split("horizontal", { "procs" }, split("vertical", { "viddy", "-n", "2", "lsof" }, nil)) },
    { "network", split("horizontal", { "nettop" }, { "viddy", "-n", "2", "lsof -nP -iTCP" }) },
    { "filesystem", split("horizontal", { "sudo", "fs_usage", "-w", "-f", "filesystem" }, { "viddy", "-n", "2", "df -h" }) },
    { "memory", split("horizontal", { "vm_stat", "2" }, { "viddy", "-n", "2", "memory_pressure" }) },
    { "logs", { "log", "stream", "--style", "compact" } },
    { "investigate" },
  },
}

local terminal = "com.superlogical.terminal"

local function pane(command, cwd)
  return rex.layout.block({
    flavor = terminal .. ".shell",
    options = { command = command, cwd = cwd },
  })
end

local function build(spec, cwd)
  if spec.split then
    local dir, ratio, a, b = unpack(spec.split)
    return rex.layout[dir](ratio, build(a, cwd), build(b, cwd))
  end
  -- { "cmd", "arg" } runs a command, an empty table starts a shell
  return pane(spec[1] and spec or nil, cwd)
end

local function focused_cwd(block_id)
  if not block_id then
    return nil
  end
  local r = rex.block.call(terminal, "pwd", { block_id = block_id })
  if not r or not r.pwd then
    return nil
  end
  -- file://host/path -> /path
  return (r.pwd:gsub("^file://[^/]*", ""))
end

local function open_layout(ctx, name, cwd, show)
  local tabs = layouts[name]
  if not tabs then
    local names = {}
    for k in pairs(layouts) do
      names[#names + 1] = k
    end
    table.sort(names)
    error("unknown layout " .. tostring(name) .. " (have: " .. table.concat(names, ", ") .. ")")
  end
  cwd = cwd or focused_cwd(ctx.block_id)
  local focus_id
  for _, tab in ipairs(tabs) do
    local spec = tab[2] or {}
    local res, err = rex.session.new_window({
      session_id = ctx.session_id,
      window_label = tab[1],
      layout = build(spec, cwd),
      focus = false,
    })
    if not res then
      error(err)
    end
    if tab.focus then
      focus_id = res.window_id
    end
  end
  if focus_id then
    rex.session.focus_window({ session_id = ctx.session_id, window_id = focus_id })
    -- The app keeps its own selected tab: ask it to show this one. pcall
    -- because there is no app to ask when the action runs headless.
    -- show=false skips it (rx selects the session itself).
    if show ~= false then
      pcall(rex.client.queue, "session.select", { session_id = ctx.session_id, window_id = focus_id })
    end
  end
end

rex.action({
  name = "layout",
  title = "Open layout…",
  category = "Layouts",
  args = { name = "string?", cwd = "string?", show = "boolean?" },
  run = function(ctx, args)
    args = args or {}
    if args.name then
      return open_layout(ctx, args.name, args.cwd, args.show)
    end
    local items = {}
    for k in pairs(layouts) do
      items[#items + 1] = k
    end
    table.sort(items)
    local choice = rex.ui.pick({ title = "Layout", items = items })
    if choice then
      open_layout(ctx, choice, args.cwd)
    end
  end,
})

-- Layout names, for the rx fish function: rex do layouts --json
rex.action({
  name = "layouts",
  title = "List layouts",
  category = "Layouts",
  run = function()
    local names = {}
    for k in pairs(layouts) do
      names[#names + 1] = k
    end
    table.sort(names)
    return names
  end,
})
