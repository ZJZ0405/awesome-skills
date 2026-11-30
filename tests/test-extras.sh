#!/bin/sh
# Tests for the optional rtk/worktrunk/OpenResearch extras. Uses a fake payload
# and temporary HOME; never touches the network or the real ~/.local.

set -eu

_self=$0
case $_self in
  */*) ;;
  *) _self=$(command -v "$_self" 2>/dev/null || printf '%s\n' "$_self") ;;
esac
REPO=$(CDPATH= cd -- "$(dirname -- "$_self")/.." && pwd -P)
INSTALL=$REPO/extras/install.sh
CLI=$REPO/bin/awesome-skills

TESTROOT=$(mktemp -d "${TMPDIR:-/tmp}/awesome-skills-extras-test.XXXXXX")
trap 'rm -rf "$TESTROOT"' EXIT HUP INT TERM

PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'ok   %s\n' "$1"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$1"; }

hash_of() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | awk '{print $1}'
  else
    shasum -a 256 "$1" | awk '{print $1}'
  fi
}

expect_ok() { _d=$1; shift; if "$@" >/dev/null 2>&1; then pass "$_d"; else fail "$_d"; fi; }
expect_fail() { _d=$1; shift; if "$@" >/dev/null 2>&1; then fail "$_d"; else pass "$_d"; fi; }
expect_file() { if [ -f "$2" ]; then pass "$1"; else fail "$1 ($2 missing)"; fi; }
expect_absent() { if [ -e "$2" ] || [ -L "$2" ]; then fail "$1 ($2 exists)"; else pass "$1"; fi; }
expect_contains() { if grep -Fq "$2" "$3" 2>/dev/null; then pass "$1"; else fail "$1"; fi; }

case $(uname -m) in
  x86_64|amd64) ARCH=x86_64 ;;
  aarch64|arm64) ARCH=aarch64 ;;
  *) ARCH=$(uname -m) ;;
esac

printf 'awesome-skills extras tests\n'
printf 'repo: %s\n\n' "$REPO"

EXT=$TESTROOT/extras
mkdir -p "$EXT/rtk/$ARCH" "$EXT/worktrunk/$ARCH"
printf '#!/bin/sh\necho "rtk 1.2.1"\n' >"$EXT/rtk/$ARCH/rtk"
printf '#!/bin/sh\necho "wt v0.83.0"\n' >"$EXT/worktrunk/$ARCH/wt"
printf '#!/bin/sh\nexit 0\n' >"$EXT/worktrunk/$ARCH/git-wt"
chmod +x "$EXT/rtk/$ARCH/rtk" "$EXT/worktrunk/$ARCH/wt" "$EXT/worktrunk/$ARCH/git-wt"
{
  printf '# tool\tversion\tarch\tpath\tsha256\n'
  printf 'rtk\t1.2.1\t%s\trtk/%s/rtk\t%s\n' "$ARCH" "$ARCH" "$(hash_of "$EXT/rtk/$ARCH/rtk")"
  printf 'worktrunk\t0.83.0\t%s\tworktrunk/%s/wt\t%s\n' "$ARCH" "$ARCH" "$(hash_of "$EXT/worktrunk/$ARCH/wt")"
  printf 'worktrunk\t0.83.0\t%s\tworktrunk/%s/git-wt\t%s\n' "$ARCH" "$ARCH" "$(hash_of "$EXT/worktrunk/$ARCH/git-wt")"
} >"$EXT/manifest.tsv"

H1=$TESTROOT/h1
mkdir -p "$H1"
run_extras() {
  env HOME="$H1" AWESOME_EXTRAS_ROOT="$EXT" AWESOME_SKILLS_VENDOR="$TESTROOT/vendor" \
    "$INSTALL" "$@"
}

expect_ok "list: shows payload" run_extras list
expect_ok "install: rtk + worktrunk" run_extras install rtk,worktrunk --bin "$H1/bin" --quiet
expect_file "install: rtk" "$H1/bin/rtk"
expect_file "install: wt" "$H1/bin/wt"
expect_file "install: git-wt" "$H1/bin/git-wt"
expect_contains "install: rtk version" "rtk 1.2.1" "$H1/bin/rtk"
expect_contains "install: wt version" "wt v0.83.0" "$H1/bin/wt"

expect_ok "install: idempotent" run_extras install rtk,worktrunk --bin "$H1/bin" --quiet
expect_file "install: still present" "$H1/bin/rtk"

BAD=$TESTROOT/bad
cp -R "$EXT" "$BAD"
printf 'tamper\n' >>"$BAD/rtk/$ARCH/rtk"
H2=$TESTROOT/h2
mkdir -p "$H2"
expect_fail "checksum: tampered payload refused" \
  env HOME="$H2" AWESOME_EXTRAS_ROOT="$BAD" "$INSTALL" install rtk --bin "$H2/bin" --quiet
expect_absent "checksum: no rtk written" "$H2/bin/rtk"

V=$TESTROOT/vendor/OpenResearch
mkdir -p "$V/ui"
printf '[workspace]\n' >"$V/Cargo.toml"
printf '# fake README\n' >"$V/README.md"
W=$TESTROOT/vendor/who-ate-my-flops
mkdir -p "$W/.claude-plugin" "$W/skills/init"
printf '{"name":"openperfagent"}\n' >"$W/.claude-plugin/marketplace.json"
printf '# fake skill\n' >"$W/skills/init/SKILL.md"
H3=$TESTROOT/h3
mkdir -p "$H3"
expect_ok "openresearch: stage source" \
  env HOME="$H3" AWESOME_EXTRAS_ROOT="$EXT" AWESOME_SKILLS_VENDOR="$TESTROOT/vendor" \
  "$INSTALL" install openresearch --openresearch-dir "$H3/or" --quiet
expect_file "openresearch: Cargo.toml copied" "$H3/or/Cargo.toml"
expect_file "openresearch: marker" "$H3/or/.awesome-skills-openresearch"
expect_ok "openresearch: uninstall" \
  env HOME="$H3" AWESOME_EXTRAS_ROOT="$EXT" AWESOME_SKILLS_VENDOR="$TESTROOT/vendor" \
  "$INSTALL" uninstall openresearch --openresearch-dir "$H3/or" --quiet
expect_absent "openresearch: directory removed" "$H3/or"

H5=$TESTROOT/h5
mkdir -p "$H5"
expect_ok "who-ate: stage source" \
  env HOME="$H5" AWESOME_EXTRAS_ROOT="$EXT" AWESOME_SKILLS_VENDOR="$TESTROOT/vendor" \
  "$INSTALL" install who-ate-my-flops --who-ate-dir "$H5/flops" --quiet
expect_file "who-ate: marketplace.json copied" "$H5/flops/.claude-plugin/marketplace.json"
expect_file "who-ate: marker" "$H5/flops/.awesome-skills-who-ate-my-flops"
expect_ok "who-ate: uninstall" \
  env HOME="$H5" AWESOME_EXTRAS_ROOT="$EXT" AWESOME_SKILLS_VENDOR="$TESTROOT/vendor" \
  "$INSTALL" uninstall who-ate-my-flops --who-ate-dir "$H5/flops" --quiet
expect_absent "who-ate: directory removed" "$H5/flops"

expect_ok "uninstall: rtk + worktrunk" run_extras uninstall rtk,worktrunk --bin "$H1/bin" --quiet
expect_absent "uninstall: rtk removed" "$H1/bin/rtk"
expect_absent "uninstall: wt removed" "$H1/bin/wt"
expect_absent "uninstall: git-wt removed" "$H1/bin/git-wt"

# CLI integration: install skills and extras in one command.
H4=$TESTROOT/h4
mkdir -p "$H4"
expect_ok "cli: install --with-extras" \
  env HOME="$H4" AWESOME_EXTRAS_ROOT="$EXT" \
  "$CLI" install --tool claude-code --skill handoff --with-extras rtk,worktrunk --quiet
expect_file "cli: skill installed" "$H4/.claude/skills/handoff/SKILL.md"
expect_file "cli: rtk installed" "$H4/.local/bin/rtk"
expect_file "cli: wt installed" "$H4/.local/bin/wt"

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]
