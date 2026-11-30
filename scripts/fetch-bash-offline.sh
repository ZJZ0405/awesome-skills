#!/bin/sh
# fetch-bash-offline.sh — build the payload used by
# `awesome-skills bash --offline`.
#
# Run this on a networked Linux/macOS machine, then copy the output directory
# (or the release tarball that contains it) to the offline server. The payload
# contains static Linux binaries, bash-completion, and a prebuilt ble.sh.
#
# Usage:
#   sh scripts/fetch-bash-offline.sh [--arch x86_64|aarch64|all] [--out DIR]
#                                    [--dry-run] [--quiet]
#
# Default output: shell/bash/offline/<arch>/
# Network: this script downloads GitHub release assets. The resulting payload
# and `awesome-skills bash --offline` do not use the network.

set -eu

_self=$0
case $_self in
  */*) ;;
  *) _self=$(command -v "$_self" 2>/dev/null || printf '%s\n' "$_self") ;;
esac
ROOT=$(CDPATH= cd -- "$(dirname -- "$_self")/.." && pwd -P)
VERSIONS=$ROOT/shell/bash/versions.env
[ -f "$VERSIONS" ] || {
  printf 'error: missing %s\n' "$VERSIONS" >&2
  exit 1
}
. "$VERSIONS"

OUT=$ROOT/shell/bash/offline
ARCH_ARG=
DRY_RUN=0
QUIET=0

say() {
  [ "$QUIET" = 1 ] && return 0
  printf '%s\n' "$*"
}

warn() {
  printf '! %s\n' "$*" >&2
}

die() {
  printf 'error: %s\n' "$*" >&2
  exit 1
}

usage() {
  sed -n '2,19p' "$0" | sed 's/^# \{0,1\}//'
}

normalize_arch() {
  case ${1:-} in
    x86_64|amd64) printf 'x86_64\n' ;;
    aarch64|arm64) printf 'aarch64\n' ;;
    *) return 1 ;;
  esac
}

hash_file() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | awk '{print $1}'
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$1" | awk '{print $1}'
  else
    die "need sha256sum or shasum"
  fi
}

fetch_url() {
  _fetch_url=$1
  _fetch_dest=$2
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL --retry 2 "$_fetch_url" -o "$_fetch_dest"
  elif command -v wget >/dev/null 2>&1; then
    wget -q -O "$_fetch_dest" "$_fetch_url"
  else
    die "need curl or wget to download $_fetch_url"
  fi
}

extract_archive() {
  _extract_file=$1
  _extract_dest=$2
  mkdir -p "$_extract_dest"
  case $_extract_file in
    *.tar.gz|*.tgz)
      tar -xzf "$_extract_file" -C "$_extract_dest"
      ;;
    *.tar.xz)
      command -v xz >/dev/null 2>&1 || die "need xz to extract $_extract_file"
      xz -dc "$_extract_file" | tar -xf - -C "$_extract_dest"
      ;;
    *)
      die "unsupported archive: $_extract_file"
      ;;
  esac
}

first_dir() {
  find "$1" -mindepth 1 -maxdepth 1 -type d | LC_ALL=C sort | sed -n '1p'
}

write_manifest() {
  _wm_arch=$1
  _wm_dest=$2
  _wm_out=$_wm_dest/manifest.tsv
  {
    printf '# awesome-skills bash offline bundle\n'
    printf '# arch=%s\n' "$_wm_arch"
    printf '# generated=%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    printf '# path\tsha256\tarch\tversion\n'
    find "$_wm_dest" -type f ! -name manifest.tsv -print |
      LC_ALL=C sort |
      while IFS= read -r _wm_file; do
        _wm_rel=${_wm_file#"$_wm_dest"/}
        case $_wm_rel in
          bin/*) _wm_a=$_wm_arch ;;
          *) _wm_a=any ;;
        esac
        case $_wm_rel in
          bin/starship) _wm_v=$STARSHIP_VERSION ;;
          bin/fzf|fzf/*) _wm_v=$FZF_VERSION ;;
          bin/zoxide) _wm_v=$ZOXIDE_VERSION ;;
          bash-completion/*) _wm_v=$BASH_COMPLETION_VERSION ;;
          blesh/*) _wm_v=$BLE_VERSION ;;
          *) _wm_v= ;;
        esac
        printf '%s\t%s\t%s\t%s\n' \
          "$_wm_rel" "$(hash_file "$_wm_file")" "$_wm_a" "$_wm_v"
      done
  } >"$_wm_out"
}

build_arch() {
  _ba_arch=$1
  _ba_dest=$OUT/$_ba_arch

  case $_ba_arch in
    x86_64)
      _star_triple=x86_64-unknown-linux-musl
      _fzf_arch=amd64
      _zox_triple=x86_64-unknown-linux-musl
      ;;
    aarch64)
      _star_triple=aarch64-unknown-linux-musl
      _fzf_arch=arm64
      _zox_triple=aarch64-unknown-linux-musl
      ;;
    *)
      die "unsupported architecture: $_ba_arch"
      ;;
  esac

  _star_url=https://github.com/starship/starship/releases/download/v${STARSHIP_VERSION}/starship-${_star_triple}.tar.gz
  _fzf_url=https://github.com/junegunn/fzf/releases/download/v${FZF_VERSION}/fzf-${FZF_VERSION}-linux_${_fzf_arch}.tar.gz
  _zox_url=https://github.com/ajeetdsouza/zoxide/releases/download/v${ZOXIDE_VERSION}/zoxide-${ZOXIDE_VERSION}-${_zox_triple}.tar.gz
  _bc_url=https://github.com/scop/bash-completion/releases/download/${BASH_COMPLETION_VERSION}/bash-completion-${BASH_COMPLETION_VERSION}.tar.xz
  _ble_url=https://github.com/akinomyoga/ble.sh/releases/download/v${BLE_VERSION}/ble-${BLE_VERSION}-2.tar.xz

  if [ "$DRY_RUN" = 1 ]; then
    say "offline/$_ba_arch:"
    say "  $_star_url"
    say "  $_fzf_url"
    say "  $_zox_url"
    say "  $_bc_url"
    say "  $_ble_url"
    return 0
  fi

  say "building offline/$_ba_arch"
  rm -rf "$_ba_dest"
  mkdir -p "$_ba_dest/bin" "$_ba_dest/bash-completion" "$_ba_dest/blesh"
  _ba_tmp=$(mktemp -d "${TMPDIR:-/tmp}/awesome-skills-offline.XXXXXX")

  # starship: verify the published .sha256 before extracting.
  _star_archive=$_ba_tmp/starship.tar.gz
  _star_sum=$_ba_tmp/starship.sha256
  fetch_url "$_star_url" "$_star_archive"
  if fetch_url "$_star_url.sha256" "$_star_sum"; then
    _star_expected=$(awk 'NR == 1 { print $1 }' "$_star_sum")
    _star_actual=$(hash_file "$_star_archive")
    [ "$_star_expected" = "$_star_actual" ] ||
      die "starship checksum mismatch for $_ba_arch"
  else
    warn "starship checksum missing; continuing with HTTPS only"
  fi
  extract_archive "$_star_archive" "$_ba_tmp/starship"
  [ -f "$_ba_tmp/starship/starship" ] || die "starship binary missing from archive"
  cp "$_ba_tmp/starship/starship" "$_ba_dest/bin/starship"
  chmod 755 "$_ba_dest/bin/starship"

  _fzf_archive=$_ba_tmp/fzf.tar.gz
  fetch_url "$_fzf_url" "$_fzf_archive"
  extract_archive "$_fzf_archive" "$_ba_tmp/fzf"
  [ -f "$_ba_tmp/fzf/fzf" ] || die "fzf binary missing from archive"
  cp "$_ba_tmp/fzf/fzf" "$_ba_dest/bin/fzf"
  chmod 755 "$_ba_dest/bin/fzf"

  # ble.sh's fzf integration (especially the prebuilt 0.4.0 release) expects
  # fzf's shell integration files next to the binary's share directory.
  mkdir -p "$_ba_dest/fzf/shell"
  for _fzf_shell in key-bindings.bash completion.bash; do
    _fzf_shell_url=https://raw.githubusercontent.com/junegunn/fzf/v${FZF_VERSION}/shell/${_fzf_shell}
    fetch_url "$_fzf_shell_url" "$_ba_dest/fzf/shell/$_fzf_shell"
    [ -s "$_ba_dest/fzf/shell/$_fzf_shell" ] ||
      die "fzf shell integration missing: $_fzf_shell"
  done

  _zox_archive=$_ba_tmp/zoxide.tar.gz
  fetch_url "$_zox_url" "$_zox_archive"
  extract_archive "$_zox_archive" "$_ba_tmp/zoxide"
  [ -f "$_ba_tmp/zoxide/zoxide" ] || die "zoxide binary missing from archive"
  cp "$_ba_tmp/zoxide/zoxide" "$_ba_dest/bin/zoxide"
  chmod 755 "$_ba_dest/bin/zoxide"

  _bc_archive=$_ba_tmp/bash-completion.tar.xz
  fetch_url "$_bc_url" "$_bc_archive"
  extract_archive "$_bc_archive" "$_ba_tmp/bash-completion"
  _bc_top=$(first_dir "$_ba_tmp/bash-completion")
  [ -n "$_bc_top" ] && [ -f "$_bc_top/bash_completion" ] ||
    die "bash-completion layout unexpected"
  # Keep the runtime tree only; the upstream tarball also carries tests,
  # documentation, and autotools files that the offline setup does not need.
  for _bc_part in bash_completion completions-core completions-fallback startup-core helpers-core; do
    if [ -e "$_bc_top/$_bc_part" ]; then
      cp -R "$_bc_top/$_bc_part" "$_ba_dest/bash-completion/"
    fi
  done
  [ -f "$_ba_dest/bash-completion/bash_completion" ] ||
    die "bash-completion runtime file missing"

  _ble_archive=$_ba_tmp/ble.tar.xz
  fetch_url "$_ble_url" "$_ble_archive"
  extract_archive "$_ble_archive" "$_ba_tmp/ble"
  _ble_top=$(first_dir "$_ba_tmp/ble")
  [ -n "$_ble_top" ] && [ -f "$_ble_top/ble.sh" ] ||
    die "ble.sh layout unexpected"
  cp -R "$_ble_top/." "$_ba_dest/blesh/"

  write_manifest "$_ba_arch" "$_ba_dest"
  rm -rf "$_ba_tmp"
  say "created offline/$_ba_arch ($(du -sh "$_ba_dest" | awk '{print $1}'))"
}

while [ $# -gt 0 ]; do
  case $1 in
    --arch)
      [ $# -ge 2 ] || die "--arch requires a value"
      ARCH_ARG=$2
      shift 2
      ;;
    --arch=*)
      ARCH_ARG=${1#*=}
      shift
      ;;
    --out)
      [ $# -ge 2 ] || die "--out requires a directory"
      OUT=$2
      shift 2
      ;;
    --out=*)
      OUT=${1#*=}
      shift
      ;;
    --all)
      ARCH_ARG=all
      shift
      ;;
    --dry-run|-n)
      DRY_RUN=1
      shift
      ;;
    --quiet|-q)
      QUIET=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      die "unknown option: $1 (try --help)"
      ;;
  esac
done

case $OUT in
  /*) ;;
  *) OUT=$(pwd)/$OUT ;;
esac

if [ -z "$ARCH_ARG" ]; then
  ARCH_ARG=$(normalize_arch "$(uname -m)") || die "unsupported architecture: $(uname -m)"
fi

case $ARCH_ARG in
  all) ARCH_LIST="x86_64 aarch64" ;;
  *) ARCH_LIST=$(normalize_arch "$ARCH_ARG") || die "unsupported architecture: $ARCH_ARG" ;;
esac
[ -n "$ARCH_LIST" ] || die "no architecture selected"

if [ "$DRY_RUN" = 0 ]; then
  mkdir -p "$OUT"
fi

for _arch in $ARCH_LIST; do
  build_arch "$_arch"
done
