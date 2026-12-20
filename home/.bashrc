# .bashrc

# Source global definitions
if [ -f /etc/bashrc ]; then
    . /etc/bashrc
fi

# User specific environment
if ! [[ "$PATH" =~ "$HOME/.local/bin:$HOME/bin:" ]]; then
    PATH="$HOME/.local/bin:$HOME/bin:$PATH"
fi
export PATH

# Uncomment the following line if you don't like systemctl's auto-paging feature:
# export SYSTEMD_PAGER=

# User specific aliases and functions
if [ -d ~/.bashrc.d ]; then
    for rc in ~/.bashrc.d/*; do
        if [ -f "$rc" ]; then
            . "$rc"
        fi
    done
fi
unset rc

export PATH

# mise (Tier 3 tools). Not in toolbox/podman containers, which share this home.
if [[ -x ~/.local/bin/mise && ! -f /run/.containerenv ]]; then
    eval "$(~/.local/bin/mise activate bash)"
fi

# Added by Antigravity CLI installer — its PATH line was redundant; ~/.local/bin is
# added under "User specific environment" above.

# Block raw pip in interactive shells — use `uv pip` (or `mise use -g` for tools).
# Non-interactive shells and `python -m pip` are blocked by ~/.config/pip/pip.conf.
_block_raw_pip() {
    printf 'Raw pip is disabled on this machine — use "uv pip" (e.g. "uv pip install -p <venv>"), "uv tool", "uvx", or "mise use -g".\n' >&2
    return 127
}
pip()     { _block_raw_pip; }
pip3()    { _block_raw_pip; }
pip3.14() { _block_raw_pip; }

