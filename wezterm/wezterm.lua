-- Derived from wilson/env@0fdffb2 wezterm/wezterm.lua (BSD 3-Clause, (c) 2026 Wilson Bilkovich;
-- see LICENSE.wilson-env). Upstream: https://github.com/wilson/env/blob/master/wezterm/wezterm.lua
-- Local changes are marked "local:"; everything else tracks upstream verbatim.
local wezterm = require 'wezterm'
local config = wezterm.config_builder()

-- local: JetBrains Mono ships inside WezTerm (upstream uses IBM Plex Mono at 14pt on macOS).
config.font = wezterm.font('JetBrains Mono', {weight = 'Regular'})
config.font_size = 12.0

-- local: upstream opens 200x55; that is wider than the laptop panel, so let KWin size it.

config.color_scheme = 'Moonfly (Gogh)'

config.audible_bell = 'Disabled'

-- local: per-machine settings live in ~/.config/wezterm/local.lua (untracked; see
-- local.lua.example). It returns a function that receives `config`, e.g. to point
-- TMPDIR at a disk-backed directory instead of a RAM-backed /tmp.
config.set_environment_variables = {}
local has_local, local_settings = pcall(require, 'local')
if has_local and type(local_settings) == 'function' then
  local_settings(config)
end

-- Lua core lacks a "merge properties with object and return the new object" function.
local function merge(t1, t2)
  local newobj = {}
  for k, v in pairs(t1) do newobj[k] = v end
  for k, v in pairs(t2) do newobj[k] = v end
  return newobj
end

-- Always open new tabs in ${HOME}, vs. using OSC 7 to inherit the CWD.
local spawn_new_tab = {
  key = 't',
  action = wezterm.action.SpawnCommandInNewTab {
    cwd = wezterm.home_dir,
    domain = 'CurrentPaneDomain',
  },
}

local close_tab = {
  -- If we are in vim or nvim, map Cmd-w and Ctrl-Shift-w to close the current buffer
  -- In other contexts, it behaves as normal, and closes the current WezTerm tab
  key = 'w',
  action = wezterm.action_callback(function(window, pane)
    local process = pane:get_foreground_process_name()
    local basename = process and process:match('([^/\\]+)$')

    -- This explicitly does not detect nvimdiff / nvimdiff2 at the moment
    if basename == 'vim' or basename == 'nvim' then
      -- Just :bd, so we can't close unmodified buffers by accident
      pane:send_text('\x1b:bd\r')
    else
      -- Fallback to standard terminal behavior
      window:perform_action(wezterm.action.CloseCurrentTab { confirm = true }, pane)
    end
  end),
}

local apply_tab_title = wezterm.action_callback(function(window, _pane, line)
  -- `line` is nil on cancel (Ctrl-C, or Escape when empty) and "" on empty Enter (resets title).
  if line then
    window:active_tab():set_title(line)
  end
end)

local rename_tab = {
  key = 'i',
  action = wezterm.action_callback(function(window, pane)
    window:perform_action(
      wezterm.action.PromptInputLine {
        description = 'Rename tab (empty to reset)',
        initial_value = window:active_tab():get_title(),
        action = apply_tab_title,
      },
      pane
    )
  end),
}

-- local: layout launcher (see layouts.lua). Ctrl-Shift-L then one key builds an editor +
-- terminal + agent arrangement in the current tab; it replaces the debug overlay binding,
-- which is still reachable from the command palette (Ctrl-Shift-P).
local layouts = require 'layouts'
local function layout_action(build)
  return wezterm.action_callback(function(_window, pane)
    build(pane)
  end)
end

local open_layout_menu = wezterm.action.ActivateKeyTable {
  name = 'layout',
  one_shot = true,
  timeout_milliseconds = 3000,
}

config.key_tables = {
  layout = {
    { key = 'd', action = layout_action(layouts.dev) },
    { key = 'a', action = layout_action(layouts.agents_layout) },
    { key = 'i', action = layout_action(layouts.ide) },
    { key = 'p', action = wezterm.action.PaneSelect { mode = 'Activate' } },
    { key = 's', action = wezterm.action.PaneSelect { mode = 'SwapWithActive' } },
    { key = 'z', action = wezterm.action.TogglePaneZoomState },
    { key = 'r', action = wezterm.action.RotatePanes 'Clockwise' },
    { key = 'x', action = wezterm.action.CloseCurrentPane { confirm = true } },
    { key = 'Escape', action = 'PopKeyTable' },
  },
}

local move_tab_left = wezterm.action.MoveTabRelative(-1)
local move_tab_right = wezterm.action.MoveTabRelative(1)

-- local: on KDE the SUPER (Meta) rows are mostly dead weight: KWin grabs Meta+T (tile
-- editor) before WezTerm sees it. Use the CTRL|SHIFT rows; SUPER kept to match upstream.
config.keys = {
  merge({ mods = 'SUPER' }, spawn_new_tab),
  merge({ mods = 'CTRL|SHIFT' }, spawn_new_tab),
  merge({ mods = 'SUPER' }, close_tab),
  merge({ mods = 'CTRL|SHIFT' }, close_tab),
  merge({ mods = 'SUPER' }, rename_tab),
  merge({ mods = 'CTRL|SHIFT' }, rename_tab),
  { key = 'l', mods = 'CTRL|SHIFT', action = open_layout_menu },
  { key = 'L', mods = 'CTRL|SHIFT', action = open_layout_menu },
  -- Move active tab left/right: Cmd-[ / Cmd-] on macOS, Ctrl-Shift-{ / Ctrl-Shift-} elsewhere.
  -- Punctuation is not shift-normalized by WezTerm, so mirror its default key permutation
  -- across shifted/unshifted representations for X11/Wayland/macOS/Windows consistency.
  { key = '[', mods = 'SUPER', action = move_tab_left },
  { key = ']', mods = 'SUPER', action = move_tab_right },
  { key = '{', mods = 'CTRL|SHIFT', action = move_tab_left },
  { key = '}', mods = 'CTRL|SHIFT', action = move_tab_right },
  { key = '[', mods = 'CTRL|SHIFT', action = move_tab_left },
  { key = ']', mods = 'CTRL|SHIFT', action = move_tab_right },
  { key = '{', mods = 'CTRL', action = move_tab_left },
  { key = '}', mods = 'CTRL', action = move_tab_right },
}

return config
