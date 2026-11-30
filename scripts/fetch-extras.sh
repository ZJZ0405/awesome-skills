#!/bin/sh
# fetch-extras.sh — build the optional rtk/worktrunk payload used by
# `awesome-skills extras install`.
#
# Run this on a networked machine before packing/installing offline:
#   sh scripts/fetch-extras.sh --all
#
# Output:
#   extras/rtk/<arch>/rtk
#   extras/worktrunk/<arch>/{wt,git-wt}
#   extras/manifest.tsv

set -eu

_self=$0
case $_self in
  */*) ;;
  *) _self=$(command -v "$_self" 2>/dev/null || printf '%s\n' "$_self") ;;
esac
ROOT=$(CDPATH= cd -- "$(dirname -- "$_self")/.." && pwd -P)
VERSIONS=$ROOT/extras/versions.env
[ -f "$VERSIONS" ] || {
  printf 'error: missing %s\n' "$VERSIONS" >&2
  exit 1
}
. "$VERSIONS"

OUT=$ROOT/extras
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
  sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'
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
    *.tar.gz|*.tgz) tar -xzf "$_extract_file" -C "$_extract_dest" ;;
    *.tar.xz|*.txz) tar -xJf "$_extract_file" -C "$_extract_dest" ;;
    *) die "unsupported archive: $_extract_file" ;;
  esac
}

extract_member() {
  _em_file=$1
  _em_member=$2
  _em_dest=$3
  _em_dir=$(dirname "$_em_dest")
  mkdir -p "$_em_dir"
  _em_tmp=$(mktemp -d "${TMPDIR:-/tmp}/awesome-extras-extract.XXXXXX")
  extract_archive "$_em_file" "$_em_tmp"
  _em_src=$(find "$_em_tmp" -type f -name "$_em_member" | sed -n '1p')
  [ -n "$_em_src" ] || {
    rm -rf "$_em_tmp"
    die "no $_em_member in $(basename "$_em_file")"
  }
  cp "$_em_src" "$_em_dest"
  chmod 755 "$_em_dest"
  rm -rf "$_em_tmp"
}

write_manifest() {
  _wm_out=$OUT/manifest.tsv
  {
    printf '# tool\tversion\tarch\tpath\tsha256\n'
    for _wm_tool in rtk worktrunk; do
      case $_wm_tool in
        rtk) _wm_ver=$RTK_VERSION ;;
        worktrunk) _wm_ver=$WORKTRUNK_VERSION ;;
      esac
      find "$OUT/$_wm_tool" -type f ! -name README.md -print 2>/dev/null | LC_ALL=C sort |
        while IFS= read -r _wm_file; do
          _wm_rel=${_wm_file#"$OUT"/}
          _wm_arch=$(printf '%s\n' "$_wm_rel" | awk -F/ '{print $2}')
          printf '%s\t%s\t%s\t%s\t%s\n' \
            "$_wm_tool" "$_wm_ver" "$_wm_arch" "$_wm_rel" "$(hash_file "$_wm_file")"
        done
    done
  } >"$_wm_out"
}

build_arch() {
  _ba_arch=$1
  case $_ba_arch in
    x86_64)
      _rtk_asset=rtk-x86_64-unknown-linux-musl.tar.gz
      _wt_asset=worktrunk-x86_64-unknown-linux-musl.tar.xz
      ;;
    aarch64)
      _rtk_asset=rtk-aarch64-unknown-linux-musl.tar.gz
      _wt_asset=worktrunk-aarch64-unknown-linux-musl.tar.xz
      ;;
    *) die "unsupported architecture: $_ba_arch" ;;
  esac

  _rtk_url=https://github.com/rtk-ai/rtk/releases/download/v${RTK_VERSION}/$_rtk_asset
  _rtk_sums=https://github.com/rtk-ai/rtk/releases/download/v${RTK_VERSION}/checksums.txt
  _wt_url=https://github.com/max-sixty/worktrunk/releases/download/v${WORKTRUNK_VERSION}/$_wt_asset
  _wt_sums=https://github.com/max-sixty/worktrunk/releases/download/v${WORKTRUNK_VERSION}/sha256.sum

  if [ "$DRY_RUN" = 1 ]; then
    say "extras/$_ba_arch:"
    say "  $_rtk_url"
    say "  $_wt_url"
    return 0
  fi

  say "building extras/$_ba_arch"
  _ba_tmp=$(mktemp -d "${TMPDIR:-/tmp}/awesome-extras.XXXXXX")
  mkdir -p "$OUT/rtk/$_ba_arch" "$OUT/worktrunk/$_ba_arch"

  _rtk_archive=$_ba_tmp/rtk.tar.gz
  _rtk_checksums=$_ba_tmp/rtk-checksums.txt
  fetch_url "$_rtk_url" "$_rtk_archive"
  fetch_url "$_rtk_sums" "$_rtk_checksums"
  _rtk_expected=$(awk -v a="$_rtk_asset" '{n=$2; sub(/^\*/, "", n); if (n == a) {print $1; exit}}' "$_rtk_checksums")
  [ -n "$_rtk_expected" ] || die "no rtk checksum for $_rtk_asset"
  [ "$(hash_file "$_rtk_archive")" = "$_rtk_expected" ] ||
    die "rtk checksum mismatch for $_ba_arch"
  extract_member "$_rtk_archive" rtk "$OUT/rtk/$_ba_arch/rtk"

  _wt_archive=$_ba_tmp/worktrunk.tar.xz
  _wt_checksums=$_ba_tmp/worktrunk-sha256.sum
  fetch_url "$_wt_url" "$_wt_archive"
  fetch_url "$_wt_sums" "$_wt_checksums"
  _wt_expected=$(awk -v a="$_wt_asset" '{n=$2; sub(/^\*/, "", n); if (n == a) {print $1; exit}}' "$_wt_checksums")
  [ -n "$_wt_expected" ] || die "no worktrunk checksum for $_wt_asset"
  [ "$(hash_file "$_wt_archive")" = "$_wt_expected" ] ||
    die "worktrunk checksum mismatch for $_ba_arch"
  extract_member "$_wt_archive" wt "$OUT/worktrunk/$_ba_arch/wt"
  extract_member "$_wt_archive" git-wt "$OUT/worktrunk/$_ba_arch/git-wt"

  rm -rf "$_ba_tmp"
  say "created extras/$_ba_arch"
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

[ "$DRY_RUN" = 1 ] || mkdir -p "$OUT"
for _arch in $ARCH_LIST; do
  build_arch "$_arch"
done
[ "$DRY_RUN" = 1 ] || write_manifest
[ "$DRY_RUN" = 1 ] || say "manifest: $OUT/manifest.tsv"
