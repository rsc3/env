# AGENTS.md (env)

Configuration for the tools in use, linked into `~` by `install.sh`. This is a public repository: nothing machine-specific or private goes in (`make lint` enforces it).

- **One rule:** never add a config for a tool that isn't used. Every file must belong to exactly one entry in `tools.toml` (add the entry in the same commit), and `denylist.txt` names tools that must never appear.
- **Before committing:** `make lint` (shellcheck, `lua-language-server --check`, JSON, TOML, policy checks) and `make test-nvim`.
- **Per-machine files stay untracked:** git identity in `~/.gitconfig`, WezTerm settings in `~/.config/wezterm/local.lua`, `mise/config.toml`. Never run `git config --global` expecting it to land in `git/config`: if `~/.gitconfig` were removed, git would write through the symlink into this repository.
- **Links:** `nvim/` is one directory link (Neovim rewrites `nvim-pack-lock.json`; commit it after adding a plugin). Everything else is linked file by file, so state files (`mise.lock`, `uv-receipt.json`) stay out of the repository. systemd drop-in directories can be symlinks.
- **Installing:** run `./install.sh --dry-run` first. A target is replaced only when its content is identical; `--force` backs differing files up to `~/.local/state/env-backup/`.
- **mise:** `mise/conf.d/` is read as project config when you work in this repository, so run `mise trust ~/git/env/mise` once, or shims fail with "not trusted". Put a tool in the `conf.d` file whose number matches what it depends on.
- **Python-side tools:** Neovim's notebook and debug support runs from `uv tool` environments declared in `uv/tools.txt`. Pin any git dependency to a commit you have read.
- **Headless Neovim tests:** run `nvim --headless -c qa` once first so `vim.pack` finishes installing plugins; installing during a test script can hang it (`make test-nvim` does this).
- Push branches; don't open pull requests.
