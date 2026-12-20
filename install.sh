#!/bin/sh
# Idempotent installer for this repository (modelled on wilson/env's install.sh).
#
# Stages:
#   links    symlink config into place (see "Link map" below)
#   mise     install the tools declared in mise/conf.d/*.toml
#   uvtools  install the uv tools listed in uv/tools.txt that are missing (never upgrades)
#   neovim   sync Neovim plugins (vim.pack) and Tree-sitter parsers
#   systemd  reload the user manager so linked units and drop-ins take effect
#
# It never installs OS packages and never touches secrets or per-machine files.
#
# Link map (every entry is a symlink back into this repository):
#   nvim                                -> ${XDG_CONFIG_HOME:-~/.config}/nvim, as one directory link
#                                          (Neovim rewrites nvim-pack-lock.json itself)
#   wezterm mise uv pip git             -> ${XDG_CONFIG_HOME:-~/.config}/<dir>/<file>, file by file
#                                          (the directories stay real, so state files such as
#                                          mise.lock or uv-receipt.json are never touched;
#                                          .gitignore, *.example and uv/tools.txt are not linked)
#   environment.d/*, systemd/user/*     -> ${XDG_CONFIG_HOME:-~/.config}/<dir>/<entry>
#   home/<entry>                        -> ~/<entry>   (names keep their leading dot)
#   bin/*                               -> ~/.local/bin/<entry>
#
# An existing target is replaced only when its content is identical to the
# repository copy. A differing target is skipped with a warning unless --force
# is given, which first moves it into ${XDG_STATE_HOME:-~/.local/state}/env-backup/.
set -eu

ENV_DIR="$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)"
CONFIG_DIR="${XDG_CONFIG_HOME:-${HOME}/.config}"
CONFIG_DIR="${CONFIG_DIR%/}"
STATE_DIR="${XDG_STATE_HOME:-${HOME}/.local/state}"
BIN_DIR="${HOME}/.local/bin"
BACKUP_DIR="${STATE_DIR%/}/env-backup/$(date +%Y%m%d-%H%M%S)"

ALL_STAGES="links mise uvtools neovim systemd"
ONLY_STAGES=""
SKIP_STAGES=""
DRY_RUN=0
FORCE=0
LINK_CHANGES=0

usage() {
  cat << 'EOF'
Usage: install.sh [options]

Options:
  --only <stages>  Run only the listed stages (comma-separated or repeatable)
  --skip <stages>  Skip the listed stages
  --force          Back up and replace link targets whose content differs
  -n, --dry-run    Print what would change, change nothing
  -h, --help       Show this help

Stages: links, mise, uvtools, neovim, systemd
EOF
}

info() { printf '==> %s\n' "$*"; }
warn() { printf 'Warning: %s\n' "$*" >&2; }
dry()  { printf '[dry-run] %s\n' "$*"; }

is_valid_stage() {
  case " ${ALL_STAGES} " in
    *" ${1} "*) return 0 ;;
    *) return 1 ;;
  esac
}

append_stages() {
  _target="$1"
  _raw="$2"
  case "${_raw}" in
    ""|,*|*,|*,,*) printf 'Error: invalid stage list: %s\n' "${_raw}" >&2; exit 1 ;;
  esac
  _old_ifs="${IFS}"
  IFS=","
  set -f
  # shellcheck disable=SC2086
  set -- ${_raw}
  set +f
  IFS="${_old_ifs}"
  for _stage in "$@"; do
    if ! is_valid_stage "${_stage}"; then
      printf 'Error: unknown stage: %s (valid: %s)\n' "${_stage}" "${ALL_STAGES}" >&2
      exit 1
    fi
    if [ "${_target}" = "only" ]; then
      ONLY_STAGES="${ONLY_STAGES} ${_stage}"
    else
      SKIP_STAGES="${SKIP_STAGES} ${_stage}"
    fi
  done
}

should_run() {
  if [ -n "${ONLY_STAGES}" ]; then
    case " ${ONLY_STAGES} " in *" $1 "*) return 0 ;; *) return 1 ;; esac
  fi
  case " ${SKIP_STAGES} " in *" $1 "*) return 1 ;; *) return 0 ;; esac
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --only) [ "$#" -ge 2 ] || { echo "Error: --only needs a stage list" >&2; exit 1; }
            append_stages only "$2"; shift 2 ;;
    --only=*) append_stages only "${1#--only=}"; shift ;;
    --skip) [ "$#" -ge 2 ] || { echo "Error: --skip needs a stage list" >&2; exit 1; }
            append_stages skip "$2"; shift 2 ;;
    --skip=*) append_stages skip "${1#--skip=}"; shift ;;
    --force) FORCE=1; shift ;;
    -n|--dry-run) DRY_RUN=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) printf 'Error: unknown argument: %s\n' "$1" >&2; usage >&2; exit 1 ;;
  esac
done

# link_one <source in repo> <target path>
link_one() {
  _src="$1"
  _dst="$2"

  if [ -L "${_dst}" ] && [ "$(readlink "${_dst}")" = "${_src}" ]; then
    return 0
  fi

  if [ -e "${_dst}" ] || [ -L "${_dst}" ]; then
    # A dangling or foreign symlink, or a real file/dir: keep it only if different.
    if [ -L "${_dst}" ] && [ ! -e "${_dst}" ]; then
      _same=0
    elif diff -r "${_src}" "${_dst}" >/dev/null 2>&1; then
      _same=1
    else
      _same=0
    fi
    if [ "${_same}" -eq 0 ]; then
      if [ "${FORCE}" -eq 0 ]; then
        warn "${_dst} differs from ${_src#"${ENV_DIR}"/}; left alone (use --force to back it up and replace)"
        return 0
      fi
      if [ "${DRY_RUN}" -eq 1 ]; then
        dry "would back up ${_dst} to ${BACKUP_DIR}/ and link it"
        LINK_CHANGES=$((LINK_CHANGES + 1))
        return 0
      fi
      mkdir -p "${BACKUP_DIR}"
      mv "${_dst}" "${BACKUP_DIR}/$(basename "${_dst}")"
      info "backed up ${_dst} to ${BACKUP_DIR}/"
    elif [ "${DRY_RUN}" -eq 1 ]; then
      dry "would replace identical ${_dst} with a link to ${_src#"${ENV_DIR}"/}"
      LINK_CHANGES=$((LINK_CHANGES + 1))
      return 0
    else
      rm -rf -- "${_dst}"
    fi
  elif [ "${DRY_RUN}" -eq 1 ]; then
    dry "would link ${_dst} -> ${_src#"${ENV_DIR}"/}"
    LINK_CHANGES=$((LINK_CHANGES + 1))
    return 0
  fi

  mkdir -p "$(dirname "${_dst}")"
  ln -s "${_src}" "${_dst}"
  info "linked ${_dst} -> ${_src#"${ENV_DIR}"/}"
  LINK_CHANGES=$((LINK_CHANGES + 1))
}

link_tree() {
  # link_tree <repo dir> <target dir>: link every file below it, creating real directories.
  _list="$(mktemp)"
  find "$1" -type f ! -name .gitignore ! -name '*.example' ! -name tools.txt | sort > "${_list}"
  while IFS= read -r _f; do
    link_one "${_f}" "$2/${_f#"$1"/}"
  done < "${_list}"
  rm -f "${_list}"
}

link_entries() {
  # link_entries <repo dir> <target dir>: link each entry (including dotfiles) one level down.
  for _e in "$1"/* "$1"/.[!.]*; do
    [ -e "${_e}" ] || [ -L "${_e}" ] || continue
    link_one "${_e}" "$2/$(basename "${_e}")"
  done
}

stage_links() {
  info "Linking configuration"
  [ -d "${ENV_DIR}/nvim" ] && link_one "${ENV_DIR}/nvim" "${CONFIG_DIR}/nvim"
  for _d in wezterm mise uv pip git; do
    [ -d "${ENV_DIR}/${_d}" ] && link_tree "${ENV_DIR}/${_d}" "${CONFIG_DIR}/${_d}"
  done
  [ -d "${ENV_DIR}/environment.d" ] && link_entries "${ENV_DIR}/environment.d" "${CONFIG_DIR}/environment.d"
  [ -d "${ENV_DIR}/systemd/user" ] && link_entries "${ENV_DIR}/systemd/user" "${CONFIG_DIR}/systemd/user"
  [ -d "${ENV_DIR}/home" ] && link_entries "${ENV_DIR}/home" "${HOME}"
  [ -d "${ENV_DIR}/bin" ] && link_entries "${ENV_DIR}/bin" "${BIN_DIR}"
  if [ "${LINK_CHANGES}" -eq 0 ]; then
    info "Links already up to date"
  fi
}

stage_mise() {
  if ! command -v mise >/dev/null 2>&1; then
    warn "mise not found; skipping the mise stage (install it first: https://mise.jdx.dev)"
    return 0
  fi
  if [ "${DRY_RUN}" -eq 1 ]; then
    dry "would run: mise install"
    return 0
  fi
  info "Installing mise tools"
  mise install
}

stage_uvtools() {
  _list="${ENV_DIR}/uv/tools.txt"
  [ -f "${_list}" ] || return 0
  if ! command -v uv >/dev/null 2>&1; then
    warn "uv not found; skipping the uvtools stage"
    return 0
  fi
  _py="${ENV_UV_PYTHON:-3.13}"
  _tab="$(printf '\t')"
  _installed="$(uv tool list 2>/dev/null | awk 'NF && $1 !~ /^-/ {print $1}')"
  while IFS="${_tab}" read -r _name _with; do
    case "${_name}" in ""|"#"*) continue ;; esac
    if printf '%s\n' "${_installed}" | grep -qx "${_name}"; then
      continue
    fi
    if [ "${DRY_RUN}" -eq 1 ]; then
      dry "would run: uv tool install ${_name} (extra requirement: ${_with:-none})"
      continue
    fi
    info "Installing uv tool ${_name}"
    if [ -n "${_with}" ]; then
      uv tool install "${_name}" --python "${_py}" --exclude-newer "24 hours" --with "${_with}"
    else
      uv tool install "${_name}" --python "${_py}" --exclude-newer "24 hours"
    fi
  done < "${_list}"
}

stage_neovim() {
  if ! command -v nvim >/dev/null 2>&1; then
    warn "nvim not found; skipping Neovim plugin and Tree-sitter setup"
    return 0
  fi
  if [ "${DRY_RUN}" -eq 1 ]; then
    dry "would install, update and prune Neovim plugins via vim.pack, then install missing Tree-sitter parsers"
    return 0
  fi

  info "Installing, updating and pruning Neovim plugins via vim.pack"
  nvim --headless -c 'lua
    local inactive = {}
    for _, plug in ipairs(vim.pack.get(nil, { info = false })) do
      if not plug.active then
        inactive[#inactive + 1] = plug.spec.name
      end
    end
    if #inactive > 0 then
      io.write("Removing inactive Neovim plugins: " .. table.concat(inactive, ", ") .. "\n")
      io.flush()
      vim.pack.del(inactive)
    end
    vim.pack.update(nil, { force = true })
  ' -c 'qa!'
  printf '\n'

  if command -v tree-sitter >/dev/null 2>&1; then
    info "Ensuring Tree-sitter parsers are installed"
    nvim --headless -c 'lua
      local ok_langs, langs = pcall(require, "custom.languages")
      local ok_util, util = pcall(require, "tree-sitter-manager.util")
      if not (ok_langs and ok_util) then
        return
      end
      local missing = {}
      for _, parser in ipairs(langs.treesitter_parsers or {}) do
        if not util.is_installed(parser) then
          missing[#missing + 1] = parser
        end
      end
      if #missing > 0 then
        io.write("Installing missing Tree-sitter parsers: " .. table.concat(missing, ", ") .. "\n")
        io.flush()
        vim.cmd("TSInstallSync " .. table.concat(missing, " "))
      end
    ' -c 'qa!'
  else
    warn "tree-sitter CLI not found on PATH; skipping non-bundled parser installation"
  fi
}

stage_systemd() {
  if ! command -v systemctl >/dev/null 2>&1; then
    return 0
  fi
  if [ "${DRY_RUN}" -eq 1 ]; then
    dry "would run: systemctl --user daemon-reload"
    return 0
  fi
  info "Reloading the systemd user manager"
  systemctl --user daemon-reload
}

for _stage in ${ALL_STAGES}; do
  if should_run "${_stage}"; then
    "stage_${_stage}"
  fi
done
