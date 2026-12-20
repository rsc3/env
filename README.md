# env

Configuration files for the tools I actually use, linked into place by one idempotent script. Modelled on [wilson/env](https://github.com/wilson/env), with one hard rule: **a config for a tool I don't use never goes in.**

## What is here

| Path | Tool | Linked to |
| --- | --- | --- |
| `home/.bashrc`, `.bash_profile`, `.bash_logout`, `.bashrc.d/` | Bash | `~/` |
| `home/sgconfig.yml` | ast-grep | `~/sgconfig.yml` |
| `git/` | git (shared settings; identity stays in `~/.gitconfig`) | `~/.config/git` |
| `nvim/` | Neovim | `~/.config/nvim` |
| `wezterm/` | WezTerm | `~/.config/wezterm` |
| `mise/` | mise (the declarative tool list) | `~/.config/mise` |
| `uv/`, `pip/` | uv, and the raw-pip guard | `~/.config/{uv,pip}` |
| `environment.d/`, `systemd/user/` | session `PATH`; OOM drop-ins for VS Code and WezTerm | `~/.config/...` |
| `bin/` | `womtool`, `cromwell` wrappers | `~/.local/bin` |

`tools.toml` is the registry: every file here must belong to exactly one entry that says where the tool comes from (`mise:`, `rpm:`, `standalone:`, `manual:`). `denylist.txt` names tools that must never appear (zsh, mpv, neovide, opentofu…).

## Install

```sh
git clone <this repo> ~/git/env
mise trust ~/git/env/mise        # once, so mise accepts the repo's config when you work in it
~/git/env/install.sh --dry-run   # preview
~/git/env/install.sh             # link, install mise and uv tools, sync Neovim, reload systemd
```

Stages: `links`, `mise`, `uvtools`, `neovim`, `systemd` (`--only`, `--skip`). `nvim/` is linked as one directory (Neovim rewrites its plugin lockfile itself); everything else is linked file by file, so directories such as `~/.config/mise` stay real and keep their state files (`mise.lock`, `uv-receipt.json`). A link target is replaced only if its content is identical to the repository copy; a differing file is skipped with a warning, and `--force` backs it up to `~/.local/state/env-backup/` first. The script never installs OS packages and never touches secrets.

## Neovim as an IDE

Plugins are declared in `nvim/custom/packages.lua` (`vim.pack`), language servers and linters in `nvim/custom/languages.lua`, tools in `mise/conf.d/10-neovim.toml`.

| Need | How |
| --- | --- |
| Editor + terminal + agent panes in one tab | `wezterm/layouts.lua`: `Ctrl-Shift-L` then `d` (dev), `a` (stacked agents), `i` (editor + terminal) |
| Find files, grep, buffers, symbols, git log | [snacks.nvim](https://github.com/folke/snacks.nvim) pickers: `\sf` `\sg` `\sw` `\sb` `\sr` `\sd` `\ss` `\sh` |
| File tree | snacks explorer: `\e` |
| Git UI | lazygit through snacks: `\gg` (log `\gl`, branches `\gb`) |
| WDL | syntax from vim-wdl; `womtool validate` runs on save through nvim-lint |
| Python debugging | nvim-dap + nvim-dap-python under `\d` (`\db` breakpoint, `\dc` continue, `\dn` `\di` `\do` step, `\ds` scopes, `\dt` test method) |
| Notebooks | [jupyter_ascending.nvim](https://github.com/ritschalex/jupyter_ascending.nvim): edit `name.sync.py`, a paired `name.sync.ipynb` stays in sync in the browser; `\jx` runs the cell, `\jX` all cells, `\jr` restarts the kernel |

The Python side lives in `uv tool` environments listed in `uv/tools.txt` (installed by `install.sh`'s `uvtools` stage), so nothing is added to a project or notebook environment. Register an existing environment as a notebook kernel with `<env>/bin/python -m ipykernel install --user --name <name>`.

Notebook workflow: `python -m jupyter_ascending.scripts.make_pair --base example` (run with the jupyterlab tool's Python), start the server from Neovim (`:JupyterStartServer`) or with `jupyter notebook`, open `example.sync.ipynb` in the browser, and edit `example.sync.py`. The `jupyter_ascending` PyPI release is unmaintained and only supports Jupyter 6; use the GitHub fork.

## Per-machine files (untracked)

| File | Purpose |
| --- | --- |
| `~/.gitconfig` | `user.name` / `user.email` |
| `wezterm/local.lua` | per-machine WezTerm settings, e.g. `TMPDIR` (copy `wezterm/local.lua.example`) |
| `mise/config.toml`, `mise/config.local.toml` | `mise use --global` installs and overrides |

Anything specific to one machine (mounts, hardware fixes, NAS and cloud project names) stays out of this repository.

## Development

```sh
make lint          # shellcheck, Lua (lua-language-server --check), JSON, TOML, and the policy checks
make verify-host   # are the rpm:/standalone: tools in tools.toml installed on this machine?
make test-nvim     # headless Neovim smoke test: LSPs attach, snacks pickers work, key maps and the WDL linter respond
```

`make lint-policy` fails on a file with no `tools.toml` entry, a denylisted path, an unknown `mise:` tool, or a machine constant or secret (home paths, `/mnt`, private IPs, email addresses, token patterns).

## Licence

BSD 3-Clause. `nvim/` and `wezterm/` derive from wilson/env (see `NOTICE`).
