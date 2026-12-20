.PHONY: all lint lint-sh lint-lua lint-json lint-toml lint-policy verify-host test-nvim install

all: lint

lint: lint-sh lint-lua lint-json lint-toml lint-policy

lint-sh:
	shellcheck install.sh bin/*
	shellcheck -s bash -e SC1090,SC1091,SC2076 home/.bashrc home/.bash_profile home/.bash_logout home/.bashrc.d/*
	sh -n install.sh

lint-lua:
	cd nvim && lua-language-server --check . --checklevel=Error
	lua-language-server --check wezterm --checklevel=Error

lint-json:
	jq empty nvim/.luarc.json nvim/custom/fonts.json nvim/nvim-pack-lock.json
	@echo "JSON validation OK"

lint-toml:
	@python3 -c 'import sys, tomllib; [tomllib.load(open(p, "rb")) for p in sys.argv[1:]]' \
		tools.toml mise/conf.d/*.toml uv/uv.toml
	@echo "TOML validation OK"

# Every file belongs to a tool we use; no machine constants or secrets.
lint-policy:
	python3 scripts/check-repo.py

# On a machine: is each rpm:/standalone: tool in tools.toml actually installed?
verify-host:
	@python3 scripts/check-repo.py --verify-host

# Headless Neovim smoke test. The first invocation lets vim.pack finish installing plugins.
test-nvim:
	nvim --headless -c qa
	nvim --headless -S scripts/nvim-smoke.lua

install:
	./install.sh
