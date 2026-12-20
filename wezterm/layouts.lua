-- Tab layouts: build an editor + terminal + agent arrangement in the CURRENT tab.
-- The active pane becomes the editor (nvim is started in it unless nvim is already
-- running there); new panes inherit its working directory. Agent panes are skipped
-- when their program isn't installed.
--
--   dev     editor left 60%; agent top-right, terminal bottom-right
--   agents  editor left 45%; one pane per installed agent stacked on the right
--   ide     editor on top, terminal strip below (no agent)
local wezterm = require 'wezterm'

local M = {}

-- Programs started in agent panes, in stacking order. Override per call for tests.
M.agents = { 'claude', 'agy', 'codex' }

-- Run programs through a login shell, so PATH matches a terminal (mise shims, ~/.local/bin)
-- even when WezTerm itself was started before those were on the session PATH.
local function login_shell()
  return os.getenv('SHELL') or '/bin/sh'
end

local function installed(program)
  local ok = wezterm.run_child_process { login_shell(), '-lc', 'command -v ' .. program }
  return ok
end

local function agent_command(program)
  return { login_shell(), '-lc', 'exec ' .. program }
end

local function cwd_of(pane)
  local url = pane:get_current_working_dir()
  if not url then
    return nil
  end
  return type(url) == 'userdata' and url.file_path or tostring(url):gsub('^file://[^/]*', '')
end

local function start_editor(pane)
  local process = pane:get_foreground_process_name() or ''
  local name = process:match('([^/\\]+)$')
  if name ~= 'nvim' and name ~= 'vim' then
    pane:send_text('nvim\n')
  end
end

local function present_agents(agents)
  local found = {}
  for _, program in ipairs(agents or M.agents) do
    if installed(program) then
      found[#found + 1] = program
    end
  end
  return found
end

function M.dev(pane, agents)
  local cwd = cwd_of(pane)
  local found = present_agents(agents)
  local right = pane:split { direction = 'Right', size = 0.4, cwd = cwd, args = found[1] and agent_command(found[1]) or nil }
  right:split { direction = 'Bottom', size = 0.35, cwd = cwd }
  start_editor(pane)
  pane:activate()
end

function M.agents_layout(pane, agents)
  local cwd = cwd_of(pane)
  local found = present_agents(agents)
  if #found == 0 then
    wezterm.log_warn('layouts.agents: no agent program found on PATH')
    return
  end
  local column = pane:split { direction = 'Right', size = 0.55, cwd = cwd, args = agent_command(found[1]) }
  for i = 2, #found do
    -- The new pane takes (n-i+1)/(n-i+2) of the space left, so all agent panes end up equal.
    column = column:split { direction = 'Bottom', size = (#found - i + 1) / (#found - i + 2), cwd = cwd, args = agent_command(found[i]) }
  end
  start_editor(pane)
  pane:activate()
end

function M.ide(pane)
  local cwd = cwd_of(pane)
  pane:split { direction = 'Bottom', size = 0.25, cwd = cwd }
  start_editor(pane)
  pane:activate()
end

return M
