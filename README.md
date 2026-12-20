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
~/git/env/install.sh             # link, install mise tools, sync Neovim, reload systemd
```

Stages: `links`, `mise`, `neovim`, `systemd` (`--only`, `--skip`). `nvim/` is linked as one directory (Neovim rewrites its plugin lockfile itself); everything else is linked file by file, so directories such as `~/.config/mise` stay real and keep their state files (`mise.lock`, `uv-receipt.json`). A link target is replaced only if its content is identical to the repository copy; a differing file is skipped with a warning, and `--force` backs it up to `~/.local/state/env-backup/` first. The script never installs OS packages and never touches secrets.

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
```

`make lint-policy` fails on a file with no `tools.toml` entry, a denylisted path, an unknown `mise:` tool, or a machine constant or secret (home paths, `/mnt`, private IPs, email addresses, token patterns).

## Licence

BSD 3-Clause. `nvim/` and `wezterm/` derive from wilson/env (see `NOTICE`).
