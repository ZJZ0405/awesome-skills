#!/bin/sh
# extras/install.sh — optional standalone tools for awesome-skills.
#
# Installs rtk, worktrunk (wt + git-wt), and stages/builds OpenResearch.
# rtk/worktrunk binaries come from extras/manifest.tsv; OpenResearch comes
# from vendor/OpenResearch and keeps its own upstream build flow.
#
# Usage:
#   awesome-skills extras [list|status]
#   awesome-skills extras install [rtk,worktrunk,openresearch|all] [options]
#   awesome-skills extras uninstall [rtk,worktrunk,openresearch|all] [options]
#
# Options:
#   --bin DIR                 binary directory (default: ~/.local/bin)
#   --openresearch-dir DIR    source/build directory
#                             (default: ~/.local/share/awesome-skills/openresearch)
#   --build                   build OpenResearch after staging it
#   --dry-run                 print the plan; change nothing
#   --force                   replace an existing OpenResearch checkout
#   --quiet                   only warnings and errors
#   -h, --help
#
# Network: rtk/worktrunk installs are local. OpenResearch --build runs pnpm and
# cargo and may fetch dependencies; without --build it only copies the source.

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
ROOT=$(CDPATH= cd -- "$(dirname -- "$_self")/.." && pwd -P)
EXTRAS_ROOT=${AWESOME_EXTRAS_ROOT:-$ROOT/extras}
VENDOR_ROOT=${AWESOME_SKILLS_VENDOR:-$ROOT/vendor}
VERSION=$(sed -n '1p' "$ROOT/VERSION" 2>/dev/null || printf 'dev')
VERSIONS_FILE=${AWESOME_EXTRAS_VERSIONS:-$ROOT/extras/versions.env}
[ -f "$VERSIONS_FILE" ] || {
  printf 'error: missing %s\n' "$VERSIONS_FILE" >&2
  exit 1
}
. "$VERSIONS_FILE"

BIN=${BIN:-$HOME/.local/bin}
OPENRESEARCH_DIR=${OPENRESEARCH_DIR:-$HOME/.local/share/awesome-skills/openresearch}
WHO_ATE_DIR=${WHO_ATE_DIR:-$HOME/.local/share/awesome-skills/who-ate-my-flops}
DATA=${XDG_DATA_HOME:-$HOME/.local/share}/awesome-skills/extras
STATE=$DATA/state.tsv
BACKUPS=$DATA/backups
MANIFEST=$EXTRAS_ROOT/manifest.tsv

DRY_RUN=0
QUIET=0
FORCE=0
BUILD=0
CMD=
NAMES=

case $(uname -m 2>/dev/null || printf unknown) in
  x86_64|amd64) ARCH=x86_64 ;;
  aarch64|arm64) ARCH=aarch64 ;;
  *) ARCH=$(uname -m 2>/dev/null || printf unknown) ;;
esac

say() {
  [ "$QUIET" = 1 ] && return 0
  printf '%s\n' "$*"
}

info() {
  [ "$QUIET" = 1 ] && return 0
  printf '  %s\n' "$*"
}

ok() {
  [ "$QUIET" = 1 ] && return 0
  printf 'ok: %s\n' "$*"
}

warn() {
  printf '! %s\n' "$*" >&2
}

die() {
  printf 'error: %s\n' "$*" >&2
  exit 1
}

have() {
  command -v "$1" >/dev/null 2>&1
}

hash_file() {
  if have sha256sum; then
    sha256sum "$1" | awk '{print $1}'
  elif have shasum; then
    shasum -a 256 "$1" | awk '{print $1}'
  else
    die "need sha256sum or shasum"
  fi
}

usage() {
  cat <<EOF
awesome-skills extras $VERSION

USAGE
  awesome-skills extras list
  awesome-skills extras status
  awesome-skills extras install [NAMES] [options]
  awesome-skills extras uninstall [NAMES] [options]

NAMES
  rtk, worktrunk, openresearch, who-ate-my-flops, or all (default: all)

OPTIONS
  --bin DIR                 binary directory (default: ~/.local/bin)
  --openresearch-dir DIR    OpenResearch source/build directory
  --who-ate-dir DIR         who-ate-my-flops source directory
  --build                   run pnpm/cargo after staging OpenResearch
  --dry-run                 print the plan; change nothing
  --force                   replace an existing staged source checkout
  --quiet                   only warnings and errors
  -h, --help

rtk/worktrunk are copied from extras/manifest.tsv (built by
scripts/fetch-extras.sh --all). OpenResearch and who-ate-my-flops are copied
from vendor/; OpenResearch --build follows its upstream pnpm + cargo flow.
EOF
}

normalize_names() {
  _nn_names=$1
  [ -n "$_nn_names" ] || _nn_names=all
  _nn_out=
  _nn_ifs=$IFS
  IFS=','
  for _nn_name in $_nn_names; do
    IFS=$_nn_ifs
    _nn_name=$(printf '%s' "$_nn_name" | tr -d ' ')
    case $_nn_name in
      '') ;;
      all) _nn_out="$_nn_out rtk worktrunk openresearch who-ate-my-flops" ;;
      rtk|worktrunk|openresearch|who-ate-my-flops) _nn_out="$_nn_out $_nn_name" ;;
      *) die "unknown extra: $_nn_name (choose rtk, worktrunk, openresearch, who-ate-my-flops, all)" ;;
    esac
    IFS=','
  done
  IFS=$_nn_ifs
  _nn_out=$(printf '%s\n' $_nn_out | awk '!seen[$0]++')
  printf '%s\n' "$_nn_out"
}

want() {
  printf '%s\n' "$NAMES" | grep -Fxq "$1"
}

manifest_lookup() {
  _ml_tool=$1
  _ml_name=$2
  [ -f "$MANIFEST" ] || die "missing $MANIFEST; run scripts/fetch-extras.sh --all on a networked machine"
  _ml_tab=$(printf '\t')
  awk -F "$_ml_tab" -v t="$_ml_tool" -v a="$ARCH" -v n="$_ml_name" '
    $1 == t && $3 == a && $4 ~ ("(^|/)" n "$") { print $4 "\t" $5; exit }
  ' "$MANIFEST"
}

verify_tool() {
  _vt_tool=$1
  _vt_count=0
  for _vt_name in rtk worktrunk; do
    [ "$_vt_tool" = "$_vt_name" ] || continue
    case $_vt_tool in
      rtk) _vt_members="rtk" ;;
      worktrunk) _vt_members="wt git-wt" ;;
    esac
    for _vt_member in $_vt_members; do
      _vt_line=$(manifest_lookup "$_vt_tool" "$_vt_member")
      [ -n "$_vt_line" ] || die "$_vt_tool/$_vt_member has no $ARCH payload in manifest"
      _vt_path=$(printf '%s\n' "$_vt_line" | cut -f1)
      _vt_sha=$(printf '%s\n' "$_vt_line" | cut -f2)
      [ -f "$EXTRAS_ROOT/$_vt_path" ] || die "missing payload: $_vt_path"
      if [ "$DRY_RUN" = 1 ]; then
        say "  verify $_vt_path"
      else
        [ "$(hash_file "$EXTRAS_ROOT/$_vt_path")" = "$_vt_sha" ] ||
          die "checksum mismatch: $_vt_path"
      fi
      _vt_count=$((_vt_count + 1))
    done
  done
  [ "$_vt_count" -gt 0 ] || die "no payload selected"
}

backup_existing() {
  _be_path=$1
  [ -e "$_be_path" ] || [ -L "$_be_path" ] || return 0
  if [ "$DRY_RUN" = 1 ]; then
    say "  would back up $_be_path"
    return 0
  fi
  _be_ts=$(date +%Y%m%d-%H%M%S)-$$
  _be_dest=$BACKUPS/$_be_ts/$(basename "$_be_path")
  mkdir -p "$(dirname "$_be_dest")"
  mv "$_be_path" "$_be_dest"
  info "backup: $_be_dest"
}

state_put() { # tool name path sha version
  [ "$DRY_RUN" = 1 ] && return 0
  mkdir -p "$DATA"
  _sp_name=$2
  _sp_path=$3
  _sp_tmp=$STATE.tmp.$$
  if [ -f "$STATE" ]; then
    awk -F "$(printf '\t')" -v n="$_sp_name" -v p="$_sp_path" '$2 != n || $3 != p' "$STATE" >"$_sp_tmp"
  else
    : >"$_sp_tmp"
  fi
  printf '%s\t%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "$4" "$5" >>"$_sp_tmp"
  mv "$_sp_tmp" "$STATE"
}

install_member() { # tool name relpath
  _im_tool=$1
  _im_name=$2
  _im_rel=$3
  _im_src=$EXTRAS_ROOT/$_im_rel
  _im_dest=$BIN/$_im_name
  _im_sha=$(hash_file "$_im_src")
  if [ "$DRY_RUN" = 1 ]; then
    say "  copy $_im_rel -> $_im_dest"
    return 0
  fi
  mkdir -p "$BIN"
  if [ -f "$_im_dest" ] && [ "$(hash_file "$_im_dest")" = "$_im_sha" ]; then
    info "$_im_name already installed"
    state_put "$_im_tool" "$_im_name" "$_im_dest" "$_im_sha" "$VERSION"
    return 0
  fi
  backup_existing "$_im_dest"
  cp "$_im_src" "$_im_dest"
  chmod 755 "$_im_dest"
  state_put "$_im_tool" "$_im_name" "$_im_dest" "$_im_sha" "$VERSION"
  ok "$_im_name -> $_im_dest"
}

install_rtk() {
  _ir_line=$(manifest_lookup rtk rtk)
  [ -n "$_ir_line" ] || die "rtk has no $ARCH payload"
  _ir_rel=$(printf '%s\n' "$_ir_line" | cut -f1)
  install_member rtk rtk "$_ir_rel"
  if [ "$DRY_RUN" = 0 ] && [ -x "$BIN/rtk" ]; then
    info "$("$BIN/rtk" --version 2>&1 | head -1)"
  fi
}

install_worktrunk() {
  _iw_wt=$(manifest_lookup worktrunk wt)
  _iw_git=$(manifest_lookup worktrunk git-wt)
  [ -n "$_iw_wt" ] || die "worktrunk has no $ARCH payload"
  install_member worktrunk wt "$(printf '%s\n' "$_iw_wt" | cut -f1)"
  if [ -n "$_iw_git" ]; then
    install_member worktrunk git-wt "$(printf '%s\n' "$_iw_git" | cut -f1)"
  else
    info "git-wt not present in this worktrunk payload"
  fi
  if [ "$DRY_RUN" = 0 ] && [ -x "$BIN/wt" ]; then
    info "$("$BIN/wt" --version 2>&1 | head -1)"
  fi
}

install_openresearch() {
  _io_src=$VENDOR_ROOT/OpenResearch
  _io_dest=$OPENRESEARCH_DIR
  [ -d "$_io_src" ] || die "missing OpenResearch source: $_io_src"

  if [ "$DRY_RUN" = 1 ]; then
    say "  copy $_io_src -> $_io_dest"
    if [ "$BUILD" = 1 ]; then
      say "  build: pnpm --dir $_io_dest/ui install && pnpm --dir $_io_dest/ui build"
      say "  build: cargo build --release --manifest-path $_io_dest/Cargo.toml"
    fi
    return 0
  fi

  if [ -d "$_io_dest" ] && [ -f "$_io_dest/.awesome-skills-openresearch" ] && [ "$FORCE" = 0 ]; then
    info "OpenResearch already staged at $_io_dest (use --force to refresh)"
  else
    if [ -e "$_io_dest" ] || [ -L "$_io_dest" ]; then
      backup_existing "$_io_dest"
    fi
    mkdir -p "$(dirname "$_io_dest")"
    cp -R "$_io_src" "$_io_dest"
    printf 'source=awesome-skills vendor/OpenResearch\nversion=%s\n' "$VERSION" \
      >"$_io_dest/.awesome-skills-openresearch"
    state_put openresearch openresearch "$_io_dest" "" "$VERSION"
    ok "OpenResearch staged at $_io_dest"
  fi

  if [ "$BUILD" = 1 ]; then
    have pnpm || die "pnpm is required for --build"
    have cargo || die "cargo is required for --build"
    info "pnpm install + build (network may be needed)"
    (cd "$_io_dest/ui" && pnpm install && pnpm build) || die "OpenResearch UI build failed"
    info "cargo build --release"
    (cd "$_io_dest" && cargo build --release) || die "OpenResearch Rust build failed"
    _io_orx=$_io_dest/target/release/orx
    [ -x "$_io_orx" ] || die "built orx not found: $_io_orx"
    mkdir -p "$BIN"
    backup_existing "$BIN/orx"
    cp "$_io_orx" "$BIN/orx"
    chmod 755 "$BIN/orx"
    state_put openresearch orx "$BIN/orx" "$(hash_file "$BIN/orx")" "$VERSION"
    ok "orx -> $BIN/orx"
  else
    info "upstream build:"
    info "  cd $_io_dest/ui && pnpm install && pnpm build"
    info "  cd $_io_dest && cargo build --release"
    info "or use: awesome-skills extras install openresearch --build"
  fi
}

install_who_ate() {
  _wa_src=$VENDOR_ROOT/who-ate-my-flops
  _wa_dest=$WHO_ATE_DIR
  [ -d "$_wa_src" ] || die "missing who-ate-my-flops source: $_wa_src"

  if [ "$DRY_RUN" = 1 ]; then
    say "  copy $_wa_src -> $_wa_dest"
    say "  Claude Code: /plugin marketplace add $_wa_dest"
    say "  Claude Code: /plugin install who-ate-my-flops@openperfagent"
    say "  Codex: codex plugin marketplace add $_wa_dest"
    say "  Codex: codex plugin add who-ate-my-flops@openperfagent"
    return 0
  fi

  if [ -d "$_wa_dest" ] && [ -f "$_wa_dest/.awesome-skills-who-ate-my-flops" ] && [ "$FORCE" = 0 ]; then
    info "who-ate-my-flops already staged at $_wa_dest (use --force to refresh)"
  else
    if [ -e "$_wa_dest" ] || [ -L "$_wa_dest" ]; then
      backup_existing "$_wa_dest"
    fi
    mkdir -p "$(dirname "$_wa_dest")"
    cp -R "$_wa_src" "$_wa_dest"
    printf 'source=awesome-skills vendor/who-ate-my-flops\nversion=%s\n' "$VERSION" \
      >"$_wa_dest/.awesome-skills-who-ate-my-flops"
    state_put who-ate-my-flops who-ate-my-flops "$_wa_dest" "" "$VERSION"
    ok "who-ate-my-flops staged at $_wa_dest"
  fi

  info "upstream plugin install:"
  info "  Claude Code: /plugin marketplace add $_wa_dest"
  info "  Claude Code: /plugin install who-ate-my-flops@openperfagent"
  info "  Codex: codex plugin marketplace add $_wa_dest"
  info "  Codex: codex plugin add who-ate-my-flops@openperfagent"
}

cmd_list() {
  say "awesome-skills extras $VERSION"
  say ""
  printf '%-16s %-10s %s\n' "NAME" "VERSION" "PAYLOAD"
  printf '%-16s %-10s %s\n' "----" "-------" "-------"
  for _cl_tool in rtk worktrunk; do
    case $_cl_tool in
      rtk) _cl_ver=$RTK_VERSION ;;
      worktrunk) _cl_ver=$WORKTRUNK_VERSION ;;
    esac
    _cl_ok=no
    if [ -f "$MANIFEST" ] && grep -Fq "$_cl_tool$(printf '\t')" "$MANIFEST" 2>/dev/null; then
      _cl_ok=yes
    fi
    printf '%-16s %-10s %s (%s)\n' "$_cl_tool" "$_cl_ver" "$_cl_ok" "$ARCH"
  done
  printf '%-16s %-10s %s\n' "openresearch" "vendor" "source"
  printf '%-16s %-10s %s\n' "who-ate-my-flops" "$WHO_ATE_MY_FLOPS_VERSION" "source"
  say ""
  info "manifest: $MANIFEST"
  info "source:   $ROOT/vendor/OpenResearch"
  info "source:   $ROOT/vendor/who-ate-my-flops"
}

cmd_status() {
  say "awesome-skills extras status"
  say ""
  for _cs_cmd in rtk wt git-wt orx; do
    if have "$_cs_cmd"; then
      ok "$_cs_cmd: $(command -v "$_cs_cmd")"
    elif [ -x "$BIN/$_cs_cmd" ]; then
      info "$_cs_cmd: $BIN/$_cs_cmd (not on PATH yet)"
    else
      info "$_cs_cmd: not installed"
    fi
  done
  if [ -f "$OPENRESEARCH_DIR/.awesome-skills-openresearch" ]; then
    ok "OpenResearch: $OPENRESEARCH_DIR"
  else
    info "OpenResearch: not staged"
  fi
  if [ -f "$WHO_ATE_DIR/.awesome-skills-who-ate-my-flops" ]; then
    ok "who-ate-my-flops: $WHO_ATE_DIR"
  else
    info "who-ate-my-flops: not staged"
  fi
}

uninstall_one() {
  _uo_tool=$1
  [ -f "$STATE" ] || return 0
  _uo_tab=$(printf '\t')
  _uo_tmp=$STATE.tmp.$$
  : >"$_uo_tmp"
  while IFS=$_uo_tab read -r _uo_kind _uo_name _uo_path _uo_sha _uo_ver; do
    if [ "$_uo_kind" != "$_uo_tool" ]; then
      printf '%s\t%s\t%s\t%s\t%s\n' "$_uo_kind" "$_uo_name" "$_uo_path" "$_uo_sha" "$_uo_ver" >>"$_uo_tmp"
      continue
    fi
    if [ "$_uo_kind" = openresearch ] && [ "$_uo_name" = openresearch ]; then
      if [ -f "$_uo_path/.awesome-skills-openresearch" ]; then
        if [ "$DRY_RUN" = 1 ]; then
          say "  remove $_uo_path"
        else
          rm -rf "$_uo_path"
          ok "removed $_uo_path"
        fi
      else
        warn "skip unmanaged OpenResearch dir: $_uo_path"
        printf '%s\t%s\t%s\t%s\t%s\n' "$_uo_kind" "$_uo_name" "$_uo_path" "$_uo_sha" "$_uo_ver" >>"$_uo_tmp"
      fi
      continue
    fi
    if [ "$_uo_kind" = who-ate-my-flops ] && [ "$_uo_name" = who-ate-my-flops ]; then
      if [ -f "$_uo_path/.awesome-skills-who-ate-my-flops" ]; then
        if [ "$DRY_RUN" = 1 ]; then
          say "  remove $_uo_path"
        else
          rm -rf "$_uo_path"
          ok "removed $_uo_path"
        fi
      else
        warn "skip unmanaged who-ate-my-flops dir: $_uo_path"
        printf '%s\t%s\t%s\t%s\t%s\n' "$_uo_kind" "$_uo_name" "$_uo_path" "$_uo_sha" "$_uo_ver" >>"$_uo_tmp"
      fi
      continue
    fi
    if [ -e "$_uo_path" ] || [ -L "$_uo_path" ]; then
      if [ "$DRY_RUN" = 1 ]; then
        say "  remove $_uo_path"
      elif [ "$(hash_file "$_uo_path" 2>/dev/null || true)" = "$_uo_sha" ]; then
        rm -f "$_uo_path"
        ok "removed $_uo_path"
      else
        warn "modified since install; kept: $_uo_path"
        printf '%s\t%s\t%s\t%s\t%s\n' "$_uo_kind" "$_uo_name" "$_uo_path" "$_uo_sha" "$_uo_ver" >>"$_uo_tmp"
      fi
    fi
  done <"$STATE"
  [ "$DRY_RUN" = 1 ] || mv "$_uo_tmp" "$STATE"
  [ "$DRY_RUN" = 1 ] || rmdir "$DATA" 2>/dev/null || true
}

cmd_install() {
  say "awesome-skills extras $VERSION"
  info "names:  $(printf '%s ' $NAMES)"
  info "arch:   $ARCH"
  info "bin:    $BIN"
  say ""

  if want rtk; then verify_tool rtk; fi
  if want worktrunk; then verify_tool worktrunk; fi

  if want rtk; then install_rtk; fi
  if want worktrunk; then install_worktrunk; fi
  if want openresearch; then install_openresearch; fi
  if want who-ate-my-flops; then install_who_ate; fi

  if [ "$DRY_RUN" = 1 ]; then
    say ""
    say "Dry run: no changes made."
    return 0
  fi
  say ""
  ok "extras installed"
  if want rtk; then info "next: rtk init --global   # optional agent instructions/hooks"; fi
  if want worktrunk; then info "next: wt config shell install   # enable cd-on-switch"; fi
  if want who-ate-my-flops; then
    info "next: add $WHO_ATE_DIR as a Claude Code / Codex plugin marketplace"
  fi
}

# ---------------------------------------------------------------------------
# CLI
# ---------------------------------------------------------------------------

[ $# -gt 0 ] || set -- list
CMD=$1
shift

case $CMD in
  install|uninstall)
    if [ $# -gt 0 ] && [ "${1#-}" = "$1" ]; then
      NAMES=$1
      shift
    fi
    ;;
  list|status)
    ;;
  -h|--help|help)
    usage
    exit 0
    ;;
  *)
    die "unknown command: $CMD (try --help)"
    ;;
esac

while [ $# -gt 0 ]; do
  case $1 in
    --bin)
      [ $# -ge 2 ] || die "--bin requires a value"
      BIN=$2
      shift 2
      ;;
    --bin=*)
      BIN=${1#*=}
      shift
      ;;
    --openresearch-dir)
      [ $# -ge 2 ] || die "--openresearch-dir requires a value"
      OPENRESEARCH_DIR=$2
      shift 2
      ;;
    --openresearch-dir=*)
      OPENRESEARCH_DIR=${1#*=}
      shift
      ;;
    --who-ate-dir)
      [ $# -ge 2 ] || die "--who-ate-dir requires a value"
      WHO_ATE_DIR=$2
      shift 2
      ;;
    --who-ate-dir=*)
      WHO_ATE_DIR=${1#*=}
      shift
      ;;
    --build)
      BUILD=1
      shift
      ;;
    --dry-run|-n)
      DRY_RUN=1
      shift
      ;;
    --force|-f)
      FORCE=1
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

case $CMD in
  list) cmd_list ;;
  status) cmd_status ;;
  install)
    NAMES=$(normalize_names "$NAMES")
    cmd_install
    ;;
  uninstall)
    NAMES=$(normalize_names "$NAMES")
    for _u_tool in $NAMES; do
      uninstall_one "$_u_tool"
    done
    ;;
esac
