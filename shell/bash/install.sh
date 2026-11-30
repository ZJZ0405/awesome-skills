#!/bin/sh
# awesome-skills bash — optional, networked setup for a comfortable bash
# environment. The skill installer itself remains offline; this command is
# opt-in and never runs during `awesome-skills install`.
#
# Usage:
#   awesome-skills bash [options]
#   sh shell/bash/install.sh [options]
#
# Options:
#   -n, --dry-run      Print actions; change nothing.
#       --config-only  Only write ~/.bashrc and starship.toml; no network.
#       --offline[=DIR] Install from a local payload; no network. Defaults to
#                       shell/bash/offline/<arch>; build with
#                       scripts/fetch-bash-offline.sh.
#       --no-system    Skip the system package manager.
#       --with-ble     Also install and source ble.sh (zsh-like editing).
#       --no-ble       Explicitly disable ble.sh (default; VS Code safe).
#       --status       Show what is currently configured.
#       --uninstall    Remove the managed ~/.bashrc block and starship.toml.
#   -q, --quiet        Only warnings and errors.
#   -h, --help
#   -V, --version
#
# Default mode uses the network for: the system package manager and the
# starship release tarball. --with-ble adds a shallow clone of ble.sh. Use
# --offline for a fully local install, or --config-only when the machine is
# offline and the tools are already installed.

set -eu

_self=$0
case $_self in
  */*) ;;
  *) _self=$(command -v "$_self" 2>/dev/null || printf '%s\n' "$_self") ;;
esac
while [ -L "$_self" ]; do
  _dir=$(CDPATH= cd -- "$(dirname -- "$_self")" && pwd -P)
  _link=$(readlink "$_self")
  case $_link in
    /*) _self=$_link ;;
    *) _self=$_dir/$_link ;;
  esac
done
ROOT=$(CDPATH= cd -- "$(dirname -- "$_self")/../.." && pwd -P)
VERSION=$(sed -n '1p' "$ROOT/VERSION" 2>/dev/null || printf 'dev')

[ -n "${HOME:-}" ] || {
  printf 'error: HOME is not set\n' >&2
  exit 1
}

BASHRC=${BASHRC:-$HOME/.bashrc}
CONFIG_HOME=${XDG_CONFIG_HOME:-$HOME/.config}
STARSHIP_CONFIG=$CONFIG_HOME/starship.toml
STATE_HOME=${XDG_STATE_HOME:-$HOME/.local/state}
STATE_DIR=$STATE_HOME/awesome-skills/bash
LOCAL_BIN=$HOME/.local/bin
BLE_REPO=$HOME/.local/share/ble.sh
BLE_INSTALL=$HOME/.local/share/blesh

MARK_START='# >>> awesome-skills bash >>>'
MARK_END='# <<< awesome-skills bash <<<'

DRY_RUN=0
CONFIG_ONLY=0
NO_SYSTEM=0
WITH_BLE=0
QUIET=0
STATUS=0
UNINSTALL=0
OFFLINE=0
OFFLINE_DIR=

case $(uname -m 2>/dev/null || printf unknown) in
  x86_64|amd64) ARCH=x86_64 ;;
  aarch64|arm64) ARCH=aarch64 ;;
  *) ARCH=$(uname -m 2>/dev/null || printf unknown) ;;
esac

TMP_DIR=$(mktemp -d "${TMPDIR:-/tmp}/awesome-skills-bash.XXXXXX")
trap 'rm -rf "$TMP_DIR"' EXIT HUP INT TERM

if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
  C_RESET=$(printf '\033[0m')
  C_DIM=$(printf '\033[2m')
  C_OK=$(printf '\033[32m')
  C_WARN=$(printf '\033[33m')
  C_ERR=$(printf '\033[31m')
  C_BOLD=$(printf '\033[1m')
else
  C_RESET= C_DIM= C_OK= C_WARN= C_ERR= C_BOLD=
fi

say() {
  [ "$QUIET" = 1 ] && return 0
  printf '%s\n' "$*"
}

info() {
  [ "$QUIET" = 1 ] && return 0
  printf '%s%s%s\n' "$C_DIM" "$*" "$C_RESET"
}

ok() {
  [ "$QUIET" = 1 ] && return 0
  printf '%s✓%s %s\n' "$C_OK" "$C_RESET" "$*"
}

warn() {
  printf '%s!%s %s\n' "$C_WARN" "$C_RESET" "$*" >&2
}

die() {
  printf '%serror:%s %s\n' "$C_ERR" "$C_RESET" "$*" >&2
  exit 1
}

pretty() {
  case ${1:-} in
    "$HOME"/*) printf '~/%s' "${1#"$HOME"/}" ;;
    *) printf '%s' "${1:-}" ;;
  esac
}

have() {
  command -v "$1" >/dev/null 2>&1
}

usage() {
  cat <<EOF
awesome-skills bash $VERSION — optional bash environment setup

USAGE
  awesome-skills bash [options]
  sh shell/bash/install.sh [options]

OPTIONS
  -n, --dry-run      Print actions; change nothing.
      --config-only  Only write ~/.bashrc and starship.toml; no network.
      --offline[=DIR] Install from a local payload; no network. Default:
                     shell/bash/offline/<arch>.
      --no-system    Skip the system package manager.
      --with-ble     Also install and source ble.sh (zsh-like editing).
      --no-ble       Explicitly disable ble.sh (default; VS Code safe).
      --status       Show what is currently configured.
      --uninstall    Remove the managed ~/.bashrc block and starship.toml.
  -q, --quiet        Only warnings and errors.
  -h, --help         Show this help.
  -V, --version      Show the repository version.

WHAT IT INSTALLS
  System packages (via apt/dnf/yum/zypper/pacman/apk):
    bash-completion, fzf, zoxide, git, curl, make, gawk
  User-local:
    starship (GitHub Releases)
    ble.sh (git clone + make install), only with --with-ble
  Config:
    a clearly marked block in ~/.bashrc
    ~/.config/starship.toml only when no starship config exists yet

  Default mode needs network access. Use --offline to install the same set
  from a local payload (built by scripts/fetch-bash-offline.sh), or
  --config-only when the tools are already installed. The regular
  \`awesome-skills install\` command never uses the network.

EXAMPLES
  awesome-skills bash --dry-run
  awesome-skills bash                     # VS Code-safe core
  awesome-skills bash --with-ble          # add syntax highlighting/autosuggestions
  awesome-skills bash --offline           # use bundled local payload
  awesome-skills bash --offline=/media/usb/bash-offline
  awesome-skills bash --no-ble            # explicit default (VS Code safe)
  awesome-skills bash --config-only
  awesome-skills bash --status
  awesome-skills bash --uninstall
EOF
}

# ---------------------------------------------------------------------------
# Paths and small helpers
# ---------------------------------------------------------------------------

# Resolve symlinks without relying on GNU readlink -f (macOS lacks it).
resolve_path() {
  _rp=$1
  while [ -L "$_rp" ]; do
    _rp_dir=$(CDPATH= cd -- "$(dirname -- "$_rp")" && pwd -P)
    _rp_link=$(readlink "$_rp")
    case $_rp_link in
      /*) _rp=$_rp_link ;;
      *) _rp=$_rp_dir/$_rp_link ;;
    esac
  done
  printf '%s\n' "$_rp"
}

backup_file() {
  _bf_src=$1
  [ -f "$_bf_src" ] || return 0
  _bf_ts=$(date +%Y%m%d-%H%M%S)-$$
  _bf_dest=$STATE_DIR/backups/$_bf_ts/$(basename "$_bf_src")
  mkdir -p "$(dirname "$_bf_dest")"
  cp -p "$_bf_src" "$_bf_dest"
  info "backup: $(pretty "$_bf_dest")"
}

fetch() {
  _fetch_url=$1
  _fetch_dest=$2
  if have curl; then
    curl -fsSL "$_fetch_url" -o "$_fetch_dest"
  elif have wget; then
    wget -q -O "$_fetch_dest" "$_fetch_url"
  else
    warn "need curl or wget to download $_fetch_url"
    return 1
  fi
}

as_root() {
  if [ "$(id -u)" = 0 ]; then
    "$@"
  elif have sudo; then
    sudo "$@"
  else
    return 1
  fi
}

sha256_file() {
  if have sha256sum; then
    sha256sum "$1" | awk '{print $1}'
  elif have shasum; then
    shasum -a 256 "$1" | awk '{print $1}'
  else
    die "need sha256sum or shasum to verify the offline payload"
  fi
}

# ---------------------------------------------------------------------------
# Offline payload
# ---------------------------------------------------------------------------

verify_offline_bundle() {
  [ -n "$OFFLINE_DIR" ] || die "offline payload directory is empty"
  [ -d "$OFFLINE_DIR" ] || die "offline payload not found: $OFFLINE_DIR"
  [ -f "$OFFLINE_DIR/manifest.tsv" ] || die "missing manifest: $OFFLINE_DIR/manifest.tsv"
  case $(uname -s 2>/dev/null || printf unknown) in
    Linux) ;;
    *) warn "offline payload contains Linux binaries; this machine is not Linux" ;;
  esac

  _vo_count=0
  _vo_tab=$(printf '\t')
  while IFS=$_vo_tab read -r _vo_path _vo_hash _vo_arch _vo_version; do
    case $_vo_path in
      ''|'#'*) continue ;;
      /*|..|../*|*/..|*/../*)
        die "unsafe path in offline manifest: $_vo_path"
        ;;
    esac
    if [ "$_vo_arch" != "any" ] && [ "$_vo_arch" != "$ARCH" ]; then
      die "offline payload is for $_vo_arch, this machine is $ARCH"
    fi
    [ -f "$OFFLINE_DIR/$_vo_path" ] || die "offline payload missing: $_vo_path"
    if [ "$DRY_RUN" = 1 ]; then
      say "  verify $_vo_path"
    else
      _vo_actual=$(sha256_file "$OFFLINE_DIR/$_vo_path")
      [ "$_vo_actual" = "$_vo_hash" ] ||
        die "checksum mismatch: $_vo_path"
    fi
    _vo_count=$((_vo_count + 1))
  done <"$OFFLINE_DIR/manifest.tsv"

  [ "$_vo_count" -gt 0 ] || die "offline manifest is empty: $OFFLINE_DIR/manifest.tsv"
  if [ "$DRY_RUN" = 1 ]; then
    say "  offline payload: $(pretty "$OFFLINE_DIR") ($_vo_count files)"
  fi
  return 0
}

install_offline_bin() {
  _iob_name=$1
  _iob_src=$OFFLINE_DIR/bin/$_iob_name
  if [ ! -f "$_iob_src" ]; then
    warn "offline payload has no bin/$_iob_name; skipping"
    return 0
  fi
  if [ "$DRY_RUN" = 1 ]; then
    say "  copy  $(pretty "$_iob_src") -> $(pretty "$LOCAL_BIN")/$_iob_name"
    return 0
  fi
  mkdir -p "$LOCAL_BIN"
  if [ -e "$LOCAL_BIN/$_iob_name" ] || [ -L "$LOCAL_BIN/$_iob_name" ]; then
    backup_file "$LOCAL_BIN/$_iob_name"
    rm -f "$LOCAL_BIN/$_iob_name"
  fi
  cp "$_iob_src" "$LOCAL_BIN/$_iob_name"
  chmod 755 "$LOCAL_BIN/$_iob_name"
  ok "$_iob_name: $(pretty "$LOCAL_BIN/$_iob_name")"
}

install_offline_tree() {
  _iot_name=$1
  _iot_src=$OFFLINE_DIR/$_iot_name
  _iot_dest=$HOME/.local/share/awesome-skills/$_iot_name
  if [ ! -d "$_iot_src" ]; then
    warn "offline payload has no $_iot_name/; skipping"
    return 0
  fi
  if [ "$DRY_RUN" = 1 ]; then
    say "  copy  $(pretty "$_iot_src") -> $(pretty "$_iot_dest")"
    return 0
  fi
  if [ -e "$_iot_dest" ] || [ -L "$_iot_dest" ]; then
    _iot_ts=$(date +%Y%m%d-%H%M%S)-$$
    _iot_backup=$STATE_DIR/backups/$_iot_ts/offline-$_iot_name
    mkdir -p "$(dirname "$_iot_backup")"
    mv "$_iot_dest" "$_iot_backup"
    info "backup: $(pretty "$_iot_backup")"
  fi
  mkdir -p "$(dirname "$_iot_dest")"
  cp -R "$_iot_src" "$_iot_dest"
  printf 'source=awesome-skills offline payload\n' >"$_iot_dest/.awesome-skills-managed"
  ok "$_iot_name: $(pretty "$_iot_dest")"
}

install_offline() {
  install_offline_bin starship
  install_offline_bin fzf
  install_offline_bin zoxide
  install_offline_tree bash-completion
  if [ "$WITH_BLE" = 1 ]; then
    install_offline_tree fzf
    install_offline_tree blesh
  else
    info "ble.sh: skipped (use --with-ble to enable)"
  fi
}

# ---------------------------------------------------------------------------
# Packages
# ---------------------------------------------------------------------------

pkg_install_group() {
  case $_PM in
    apt-get) as_root apt-get install -y "$@" ;;
    dnf|yum) as_root "$_PM" install -y "$@" ;;
    zypper) as_root zypper --non-interactive install "$@" ;;
    pacman) as_root pacman -S --needed --noconfirm "$@" ;;
    apk) as_root apk add "$@" ;;
    *) return 1 ;;
  esac
}

install_packages() {
  if [ "$OFFLINE" = 1 ]; then
    info "packages: skipped (offline payload)"
    return 0
  fi
  if [ "$CONFIG_ONLY" = 1 ]; then
    info "packages: skipped (--config-only)"
    return 0
  fi
  if [ "$NO_SYSTEM" = 1 ]; then
    info "packages: skipped (--no-system)"
    return 0
  fi

  if [ "$DRY_RUN" = 1 ]; then
    say "  pkg   install bash-completion fzf zoxide git curl make gawk (apt/dnf/...)"
    return 0
  fi

  if [ "$(id -u)" != 0 ] && ! have sudo; then
    warn "no sudo; skipping system packages (use --no-system to silence)"
    return 0
  fi

  if have apt-get; then
    _PM=apt-get
  elif have dnf; then
    _PM=dnf
  elif have yum; then
    _PM=yum
  elif have zypper; then
    _PM=zypper
  elif have pacman; then
    _PM=pacman
  elif have apk; then
    _PM=apk
  else
    warn "no supported package manager; install manually: bash-completion fzf zoxide git curl make gawk"
    return 0
  fi

  if pkg_install_group bash-completion fzf git curl make gawk; then
    ok "packages: bash-completion fzf git curl make gawk"
  else
    warn "package group failed; retrying individually"
    for _pkg in bash-completion fzf git curl make gawk; do
      if pkg_install_group "$_pkg"; then
        ok "package: $_pkg"
      else
        warn "could not install package: $_pkg"
      fi
    done
  fi

  if pkg_install_group zoxide; then
    ok "package: zoxide"
  else
    warn "could not install zoxide; install it manually or use --no-system"
  fi
}

# ---------------------------------------------------------------------------
# User-local binaries
# ---------------------------------------------------------------------------

install_starship() {
  [ "$CONFIG_ONLY" = 1 ] && return 0
  if have starship; then
    ok "starship: $(command -v starship)"
    return 0
  fi
  if [ -x "$LOCAL_BIN/starship" ]; then
    ok "starship: $(pretty "$LOCAL_BIN/starship") (add PATH in .bashrc)"
    return 0
  fi

  _os=$(uname -s 2>/dev/null || printf unknown)
  _arch=$(uname -m 2>/dev/null || printf unknown)
  case "$_os:$_arch" in
    Linux:x86_64|Linux:amd64) _triple=x86_64-unknown-linux-musl ;;
    Linux:aarch64|Linux:arm64) _triple=aarch64-unknown-linux-musl ;;
    Darwin:x86_64) _triple=x86_64-apple-darwin ;;
    Darwin:arm64) _triple=aarch64-apple-darwin ;;
    *)
      warn "starship: unsupported platform $_os/$_arch; install it manually"
      return 0
      ;;
  esac

  _url=https://github.com/starship/starship/releases/latest/download/starship-$_triple.tar.gz
  if [ "$DRY_RUN" = 1 ]; then
    say "  fetch $_url -> $(pretty "$LOCAL_BIN")/starship"
    return 0
  fi

  mkdir -p "$LOCAL_BIN"
  _tmp=$(mktemp "${TMPDIR:-/tmp}/awesome-skills-starship.XXXXXX")
  if ! fetch "$_url" "$_tmp"; then
    rm -f "$_tmp"
    warn "starship: download failed; install it manually"
    return 0
  fi
  if tar -xzf "$_tmp" -C "$LOCAL_BIN" 2>/dev/null; then
    chmod +x "$LOCAL_BIN/starship" 2>/dev/null || true
    if [ -x "$LOCAL_BIN/starship" ]; then
      ok "starship: $(pretty "$LOCAL_BIN/starship")"
    else
      warn "starship: archive did not contain the binary"
    fi
  else
    warn "starship: could not extract the archive"
  fi
  rm -f "$_tmp"
}

install_ble() {
  [ "$CONFIG_ONLY" = 1 ] && return 0
  [ "$OFFLINE" = 1 ] && return 0
  if [ "$WITH_BLE" = 0 ]; then
    info "ble.sh: skipped (use --with-ble to enable)"
    return 0
  fi
  if [ -f "$BLE_INSTALL/ble.sh" ]; then
    ok "ble.sh: $(pretty "$BLE_INSTALL")"
    return 0
  fi

  if [ "$DRY_RUN" = 1 ]; then
    say "  clone https://github.com/akinomyoga/ble.sh.git -> $(pretty "$BLE_REPO")"
    say "  make -C $(pretty "$BLE_REPO") install PREFIX=$(pretty "$HOME/.local")"
    return 0
  fi

  if ! have make; then
    warn "ble.sh: make is missing; install make or use --no-ble"
    return 0
  fi

  if [ ! -d "$BLE_REPO" ]; then
    if ! have git; then
      warn "ble.sh: git is missing; install git or use --no-ble"
      return 0
    fi
    if git clone --depth=1 --recursive --shallow-submodules \
      https://github.com/akinomyoga/ble.sh.git "$BLE_REPO" >/dev/null 2>&1; then
      ok "ble.sh: cloned"
    else
      warn "ble.sh: git clone failed; install it manually or use --no-ble"
      return 0
    fi
  elif [ -e "$BLE_REPO/.git" ] && [ ! -f "$BLE_REPO/contrib/contrib.mk" ]; then
    # Upgrading from an earlier checkout that was cloned without submodules.
    if have git && git -C "$BLE_REPO" submodule update --init --depth 1 >/dev/null 2>&1; then
      ok "ble.sh: initialized contrib submodule"
    else
      warn "ble.sh: could not initialize the contrib submodule"
    fi
  fi

  if [ ! -f "$BLE_REPO/Makefile" ] && [ ! -f "$BLE_REPO/GNUmakefile" ]; then
    warn "ble.sh: checkout looks incomplete: $(pretty "$BLE_REPO")"
    return 0
  fi
  if [ ! -f "$BLE_REPO/contrib/contrib.mk" ]; then
    warn "ble.sh: contrib submodule is missing; cannot build"
    return 0
  fi

  if have make; then
    if make -C "$BLE_REPO" install PREFIX="$HOME/.local" >/dev/null 2>&1; then
      if [ -f "$BLE_INSTALL/ble.sh" ]; then
        ok "ble.sh: $(pretty "$BLE_INSTALL")"
      else
        warn "ble.sh: make finished but $BLE_INSTALL/ble.sh is missing"
      fi
    else
      warn "ble.sh: make install failed"
    fi
  else
    warn "ble.sh: make is missing; cannot build ble.sh"
  fi
}

# ---------------------------------------------------------------------------
# Config
# ---------------------------------------------------------------------------

install_starship_config() {
  _src=$ROOT/shell/bash/starship.toml
  [ -f "$_src" ] || die "bundled starship.toml is missing: $_src"

  if [ "$DRY_RUN" = 1 ]; then
    say "  write $_src -> $(pretty "$STARSHIP_CONFIG") (only if absent)"
    return 0
  fi

  mkdir -p "$CONFIG_HOME"
  if [ -f "$STARSHIP_CONFIG" ]; then
    if head -n 1 "$STARSHIP_CONFIG" 2>/dev/null | grep -Fq 'Managed by awesome-skills'; then
      if cmp -s "$_src" "$STARSHIP_CONFIG"; then
        info "starship config: $(pretty "$STARSHIP_CONFIG") is up to date"
      else
        backup_file "$STARSHIP_CONFIG"
        cp "$_src" "$STARSHIP_CONFIG"
        ok "starship config: $(pretty "$STARSHIP_CONFIG")"
      fi
    else
      info "starship config: existing file kept: $(pretty "$STARSHIP_CONFIG")"
    fi
  else
    cp "$_src" "$STARSHIP_CONFIG"
    ok "starship config: $(pretty "$STARSHIP_CONFIG")"
  fi
}

render_block() {
  printf '%s\n' "$MARK_START"
  printf '# Managed by awesome-skills %s. Re-run: awesome-skills bash\n' "$VERSION"
  printf '# Remove this block: awesome-skills bash --uninstall\n'
  cat <<'EOF'
export PATH="$HOME/.local/bin:$PATH"

# bash-completion (offline payload first, then the distro copy)
if [ -f "$HOME/.local/share/awesome-skills/bash-completion/bash_completion" ]; then
  . "$HOME/.local/share/awesome-skills/bash-completion/bash_completion"
elif [ -f /usr/share/bash-completion/bash_completion ]; then
  . /usr/share/bash-completion/bash_completion
elif [ -f /etc/bash_completion ]; then
  . /etc/bash_completion
fi

# fzf key bindings and fuzzy completion
if command -v fzf >/dev/null 2>&1; then
  if fzf --bash >/dev/null 2>&1; then
    eval "$(fzf --bash)"
  elif [ -f /usr/share/doc/fzf/examples/key-bindings.bash ]; then
    . /usr/share/doc/fzf/examples/key-bindings.bash
  elif [ -f /usr/share/fzf/shell/key-bindings.bash ]; then
    . /usr/share/fzf/shell/key-bindings.bash
  fi
fi

# zoxide
if command -v zoxide >/dev/null 2>&1; then
  eval "$(zoxide init bash 2>/dev/null)" || true
fi

# starship
if command -v starship >/dev/null 2>&1; then
  eval "$(starship init bash 2>/dev/null)" || true
fi
EOF

  if [ "$WITH_BLE" = 1 ]; then
    cat <<'EOF'

# ble.sh must be sourced last; use --no-ble if VS Code shell integration breaks
if [ -z "${_ble_contrib_fzf_base:-}" ] && [ -d "$HOME/.local/share/awesome-skills/fzf" ]; then
  export _ble_contrib_fzf_base="$HOME/.local/share/awesome-skills/fzf"
fi
if [ -f "$HOME/.local/share/awesome-skills/blesh/ble.sh" ]; then
  . "$HOME/.local/share/awesome-skills/blesh/ble.sh"
elif [ -f "$HOME/.local/share/blesh/ble.sh" ]; then
  . "$HOME/.local/share/blesh/ble.sh"
elif [ -f "$HOME/.local/share/ble.sh/ble.sh" ]; then
  . "$HOME/.local/share/ble.sh/ble.sh"
fi
EOF
  fi

  printf '%s\n' "$MARK_END"
}

write_bashrc_block() {
  _dir=$(dirname "$BASHRC")
  if [ "$DRY_RUN" = 1 ]; then
    say "  write managed block in $(pretty "$BASHRC")"
    return 0
  fi

  [ -d "$_dir" ] || mkdir -p "$_dir"
  _new=$(mktemp "$_dir/.bashrc.awesome-skills.XXXXXX")
  if [ -f "$BASHRC" ]; then
    if ! awk -v start="$MARK_START" -v end="$MARK_END" '
      $0 == start { skip = 1; next }
      $0 == end { skip = 0; next }
      !skip { print }
    ' "$BASHRC" >"$_new"; then
      rm -f "$_new"
      die "could not read $BASHRC"
    fi
  fi

  if [ -s "$_new" ] && [ "$(tail -c 1 "$_new" | wc -l | tr -d ' ')" = 0 ]; then
    printf '\n' >>"$_new"
  fi
  render_block >>"$_new"

  if [ -f "$BASHRC" ] && cmp -s "$BASHRC" "$_new"; then
    rm -f "$_new"
    info "bashrc: $(pretty "$BASHRC") is up to date"
    return 0
  fi

  [ -f "$BASHRC" ] && backup_file "$BASHRC"
  chmod 644 "$_new" 2>/dev/null || true
  mv "$_new" "$BASHRC"
  ok "bashrc: managed block in $(pretty "$BASHRC")"
}

install_config() {
  install_starship_config
  write_bashrc_block
}

# ---------------------------------------------------------------------------
# Status / uninstall
# ---------------------------------------------------------------------------

cmd_status() {
  say "${C_BOLD}awesome-skills bash $VERSION${C_RESET}"
  say ""

  if [ -f "$BASHRC" ] && grep -Fq "$MARK_START" "$BASHRC"; then
    ok "managed block: $(pretty "$BASHRC")"
  else
    info "managed block: absent ($(pretty "$BASHRC"))"
  fi

  if [ -f "$STARSHIP_CONFIG" ]; then
    if head -n 1 "$STARSHIP_CONFIG" 2>/dev/null | grep -Fq 'Managed by awesome-skills'; then
      ok "starship config: $(pretty "$STARSHIP_CONFIG") (managed)"
    else
      info "starship config: $(pretty "$STARSHIP_CONFIG") (existing, left untouched)"
    fi
  else
    info "starship config: absent"
  fi

  for _cmd in starship fzf zoxide; do
    if have "$_cmd"; then
      ok "$_cmd: $(command -v "$_cmd")"
    elif [ -x "$LOCAL_BIN/$_cmd" ]; then
      info "$_cmd: $(pretty "$LOCAL_BIN/$_cmd") (not on PATH yet)"
    else
      warn "$_cmd: missing"
    fi
  done

  if [ -d "$HOME/.local/share/awesome-skills/fzf/shell" ]; then
    ok "fzf integration: $(pretty "$HOME/.local/share/awesome-skills/fzf/shell") (offline payload)"
  fi

  if [ -f "$HOME/.local/share/awesome-skills/blesh/ble.sh" ]; then
    ok "ble.sh: $(pretty "$HOME/.local/share/awesome-skills/blesh") (offline payload)"
  elif [ -f "$BLE_INSTALL/ble.sh" ]; then
    ok "ble.sh: $(pretty "$BLE_INSTALL")"
  elif [ -f "$BLE_REPO/ble.sh" ]; then
    info "ble.sh: checkout at $(pretty "$BLE_REPO") (not make-installed)"
  else
    warn "ble.sh: missing"
  fi

  if [ -f "$HOME/.local/share/awesome-skills/bash-completion/bash_completion" ]; then
    ok "bash-completion: $(pretty "$HOME/.local/share/awesome-skills/bash-completion") (offline payload)"
  elif [ -f /usr/share/bash-completion/bash_completion ] || [ -f /etc/bash_completion ]; then
    ok "bash-completion: installed"
  else
    warn "bash-completion: missing"
  fi
}

cmd_uninstall() {
  if [ -f "$BASHRC" ] && grep -Fq "$MARK_START" "$BASHRC"; then
    if [ "$DRY_RUN" = 1 ]; then
      say "  remove managed block from $(pretty "$BASHRC")"
    else
      _dir=$(dirname "$BASHRC")
      _new=$(mktemp "$_dir/.bashrc.awesome-skills.XXXXXX")
      if ! awk -v start="$MARK_START" -v end="$MARK_END" '
        $0 == start { skip = 1; next }
        $0 == end { skip = 0; next }
        !skip { print }
      ' "$BASHRC" >"$_new"; then
        rm -f "$_new"
        die "could not read $BASHRC"
      fi
      backup_file "$BASHRC"
      chmod 644 "$_new" 2>/dev/null || true
      mv "$_new" "$BASHRC"
      ok "removed managed block from $(pretty "$BASHRC")"
    fi
  else
    say "No managed block found in $(pretty "$BASHRC")."
  fi

  if [ -f "$STARSHIP_CONFIG" ] && head -n 1 "$STARSHIP_CONFIG" 2>/dev/null | grep -Fq 'Managed by awesome-skills'; then
    if [ "$DRY_RUN" = 1 ]; then
      say "  remove $(pretty "$STARSHIP_CONFIG")"
    else
      backup_file "$STARSHIP_CONFIG"
      rm -f "$STARSHIP_CONFIG"
      ok "removed $(pretty "$STARSHIP_CONFIG")"
    fi
  fi

  for _ut in bash-completion fzf blesh; do
    _ut_path=$HOME/.local/share/awesome-skills/$_ut
    if [ -f "$_ut_path/.awesome-skills-managed" ]; then
      if [ "$DRY_RUN" = 1 ]; then
        say "  remove $(pretty "$_ut_path")"
      else
        rm -rf "$_ut_path"
        ok "removed $(pretty "$_ut_path")"
      fi
    fi
  done
  [ "$DRY_RUN" = 1 ] || rmdir "$HOME/.local/share/awesome-skills" 2>/dev/null || true

  say ""
  info "Binaries and system packages were left installed."
  info "Remove them with your package manager if you no longer need them."
}

# ---------------------------------------------------------------------------
# Install
# ---------------------------------------------------------------------------

cmd_install() {
  say "${C_BOLD}awesome-skills bash $VERSION${C_RESET}"
  info "bashrc: $(pretty "$BASHRC")"
  info "mode:   $([ "$CONFIG_ONLY" = 1 ] && printf 'config-only' || printf 'install')"
  info "ble:    $([ "$WITH_BLE" = 1 ] && printf 'on' || printf 'off')"
  [ "$OFFLINE" = 1 ] && info "offline: $(pretty "$OFFLINE_DIR")"
  say ""

  if [ "$CONFIG_ONLY" = 1 ]; then
    install_config
  elif [ "$OFFLINE" = 1 ]; then
    verify_offline_bundle
    install_offline
    install_config
  else
    install_packages
    install_starship
    install_ble
    install_config
  fi

  if [ "$DRY_RUN" = 1 ]; then
    say ""
    say "Dry run: no changes made."
    return 0
  fi

  say ""
  ok "bash environment configured"
  info "Open a new terminal, or run: exec bash -l"
  info "VS Code: keep the login shell as bash and use the bash terminal profile."
  if [ "$WITH_BLE" = 1 ]; then
    info "If command decorations or cwd detection break, re-run with --no-ble."
  fi
  if ! have starship && [ ! -x "$LOCAL_BIN/starship" ]; then
    warn "starship is not on PATH; the .bashrc block will skip it."
  fi
  if ! have fzf && [ ! -x "$LOCAL_BIN/fzf" ]; then
    warn "fzf is not on PATH; the .bashrc block will skip it."
  fi
  if ! have zoxide && [ ! -x "$LOCAL_BIN/zoxide" ]; then
    warn "zoxide is not on PATH; the .bashrc block will skip it."
  fi
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------

while [ $# -gt 0 ]; do
  case $1 in
    install|apply)
      shift
      ;;
    -n|--dry-run)
      DRY_RUN=1
      shift
      ;;
    --config-only)
      CONFIG_ONLY=1
      shift
      ;;
    --offline)
      OFFLINE=1
      if [ $# -ge 2 ] && [ "${2#-}" = "$2" ]; then
        OFFLINE_DIR=$2
        shift 2
      else
        shift
      fi
      ;;
    --offline=*)
      OFFLINE=1
      OFFLINE_DIR=${1#*=}
      shift
      ;;
    --no-system)
      NO_SYSTEM=1
      shift
      ;;
    --with-ble)
      WITH_BLE=1
      shift
      ;;
    --no-ble)
      WITH_BLE=0
      shift
      ;;
    --status)
      STATUS=1
      shift
      ;;
    --uninstall)
      UNINSTALL=1
      shift
      ;;
    -q|--quiet)
      QUIET=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    -V|--version)
      printf '%s\n' "$VERSION"
      exit 0
      ;;
    -*)
      die "unknown option: $1 (try --help)"
      ;;
    *)
      die "unexpected argument: $1 (try --help)"
      ;;
  esac
done

if [ "$STATUS" = 1 ] && [ "$UNINSTALL" = 1 ]; then
  die "choose one of --status or --uninstall"
fi

if [ "$OFFLINE" = 1 ]; then
  NO_SYSTEM=1
  if [ -z "$OFFLINE_DIR" ]; then
    if [ -f "$ROOT/shell/bash/offline/manifest.tsv" ]; then
      OFFLINE_DIR=$ROOT/shell/bash/offline
    else
      OFFLINE_DIR=$ROOT/shell/bash/offline/$ARCH
    fi
  fi
  case $OFFLINE_DIR in
    /*) ;;
    *) OFFLINE_DIR=$(pwd)/$OFFLINE_DIR ;;
  esac
fi

case $BASHRC in
  /*) ;;
  *) BASHRC=$(pwd)/$BASHRC ;;
esac
BASHRC=$(resolve_path "$BASHRC")

if [ "$STATUS" = 1 ]; then
  cmd_status
  exit 0
fi
if [ "$UNINSTALL" = 1 ]; then
  cmd_uninstall
  exit 0
fi

cmd_install
