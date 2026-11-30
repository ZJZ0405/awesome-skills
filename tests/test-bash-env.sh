#!/bin/sh
# Regression tests for the optional bash environment setup. Uses throwaway
# HOME directories; --config-only and --dry-run keep the suite offline.
#
# Run: sh tests/test-bash-env.sh

set -eu

_self=$0
case $_self in
  */*) ;;
  *) _self=$(command -v "$_self" 2>/dev/null || printf '%s\n' "$_self") ;;
esac
REPO=$(CDPATH= cd -- "$(dirname -- "$_self")/.." && pwd -P)
INSTALL=$REPO/shell/bash/install.sh
CLI=$REPO/bin/awesome-skills
WRAPPER=$REPO/install.sh
MARK_START='# >>> awesome-skills bash >>>'
MARK_END='# <<< awesome-skills bash <<<'

TESTROOT=$(mktemp -d "${TMPDIR:-/tmp}/awesome-skills-bash-test.XXXXXX")
trap 'rm -rf "$TESTROOT"' EXIT HUP INT TERM

PASS=0
FAIL=0

pass() {
  PASS=$((PASS + 1))
  printf 'ok   %s\n' "$1"
}

fail() {
  FAIL=$((FAIL + 1))
  printf 'FAIL %s\n' "$1"
}

run_home() {
  _rh_home=$1
  shift
  HOME=$_rh_home \
    XDG_CONFIG_HOME=$_rh_home/.config \
    XDG_STATE_HOME=$_rh_home/.local/state \
    "$INSTALL" "$@"
}

run_q() {
  run_home "$@" >/dev/null 2>&1
}

run_out() {
  run_home "$@" 2>&1
}

expect_ok() {
  _desc=$1
  shift
  if "$@" >/dev/null 2>&1; then pass "$_desc"; else fail "$_desc"; fi
}

expect_fail() {
  _desc=$1
  shift
  if "$@" >/dev/null 2>&1; then fail "$_desc"; else pass "$_desc"; fi
}

expect_file() {
  if [ -f "$2" ]; then pass "$1"; else fail "$1 ($2 missing)"; fi
}

expect_absent() {
  if [ -e "$2" ] || [ -L "$2" ]; then fail "$1 ($2 exists)"; else pass "$1"; fi
}

expect_contains() {
  if grep -Fq "$2" "$3" 2>/dev/null; then pass "$1"; else fail "$1"; fi
}

expect_not_contains() {
  if grep -Fq "$2" "$3" 2>/dev/null; then fail "$1"; else pass "$1"; fi
}

expect_count() {
  _actual=$(grep -Fc "$2" "$3" 2>/dev/null || true)
  [ -n "$_actual" ] || _actual=0
  if [ "$_actual" = "$4" ]; then pass "$1"; else fail "$1 (got $_actual, want $4)"; fi
}

hash_of() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | awk '{print $1}'
  else
    shasum -a 256 "$1" | awk '{print $1}'
  fi
}

printf 'awesome-skills bash tests\n'
printf 'repo: %s\n\n' "$REPO"

# ---------------------------------------------------------------------------
# 1. Config-only install
# ---------------------------------------------------------------------------
H1=$TESTROOT/h1
mkdir -p "$H1"
printf 'export KEEP=1\n' >"$H1/.bashrc"

expect_ok "config: install" run_q "$H1" --config-only --with-ble --quiet
expect_file "config: bashrc exists" "$H1/.bashrc"
expect_contains "config: existing content kept" "export KEEP=1" "$H1/.bashrc"
expect_contains "config: start marker" "$MARK_START" "$H1/.bashrc"
expect_contains "config: end marker" "$MARK_END" "$H1/.bashrc"
expect_contains "config: fzf hook" "fzf --bash" "$H1/.bashrc"
expect_contains "config: zoxide hook" "zoxide init bash" "$H1/.bashrc"
expect_contains "config: starship hook" "starship init bash" "$H1/.bashrc"
expect_contains "config: ble.sh hook" "ble.sh" "$H1/.bashrc"
expect_count "config: exactly one managed block" "$MARK_START" "$H1/.bashrc" 1
expect_file "config: starship.toml" "$H1/.config/starship.toml"
expect_contains "config: starship config marker" "Managed by awesome-skills" "$H1/.config/starship.toml"
expect_absent "config: no user binaries installed" "$H1/.local/bin"

# ---------------------------------------------------------------------------
# 2. Idempotence
# ---------------------------------------------------------------------------
cp "$H1/.bashrc" "$TESTROOT/h1.before"
expect_ok "idempotent: second install" run_q "$H1" --config-only --with-ble --quiet
if cmp -s "$TESTROOT/h1.before" "$H1/.bashrc"; then
  pass "idempotent: bashrc unchanged"
else
  fail "idempotent: bashrc changed"
fi
expect_count "idempotent: one marker after re-run" "$MARK_START" "$H1/.bashrc" 1

# ---------------------------------------------------------------------------
# 3. Status and backup
# ---------------------------------------------------------------------------
STATUS_OUT=$(run_out "$H1" --status)
case $STATUS_OUT in
  *"managed block"*) pass "status: reports managed block" ;;
  *) fail "status: reports managed block" ;;
esac

BACKUP=$(find "$H1/.local/state/awesome-skills/bash/backups" -name '.bashrc' -print 2>/dev/null | sed -n '1p')
if [ -n "$BACKUP" ] && grep -Fq 'export KEEP=1' "$BACKUP"; then
  pass "backup: original bashrc saved"
else
  fail "backup: original bashrc saved"
fi

# ---------------------------------------------------------------------------
# 4. --no-ble
# ---------------------------------------------------------------------------
H2=$TESTROOT/h2
mkdir -p "$H2"
expect_ok "no-ble: install" run_q "$H2" --config-only --no-ble --quiet
expect_contains "no-ble: fzf still configured" "fzf --bash" "$H2/.bashrc"
expect_not_contains "no-ble: no ble.sh hook" "ble.sh" "$H2/.bashrc"
expect_count "no-ble: one managed block" "$MARK_START" "$H2/.bashrc" 1

# ---------------------------------------------------------------------------
# 5. Dry run changes nothing
# ---------------------------------------------------------------------------
H3=$TESTROOT/h3
mkdir -p "$H3"
printf 'export KEEP=3\n' >"$H3/.bashrc"
cp "$H3/.bashrc" "$TESTROOT/h3.before"

expect_ok "dry-run: succeeds" run_q "$H3" --config-only --dry-run --quiet
if cmp -s "$TESTROOT/h3.before" "$H3/.bashrc"; then
  pass "dry-run: bashrc unchanged"
else
  fail "dry-run: bashrc unchanged"
fi
expect_absent "dry-run: no starship config" "$H3/.config/starship.toml"
expect_absent "dry-run: no state directory" "$H3/.local/state"

# ---------------------------------------------------------------------------
# 6. Existing starship config is never overwritten
# ---------------------------------------------------------------------------
H4=$TESTROOT/h4
mkdir -p "$H4/.config"
printf 'format = "custom"\n' >"$H4/.config/starship.toml"
expect_ok "starship: install with existing config" run_q "$H4" --config-only --quiet
expect_contains "starship: existing config kept" 'format = "custom"' "$H4/.config/starship.toml"
expect_not_contains "starship: existing config not marked managed" \
  "Managed by awesome-skills" "$H4/.config/starship.toml"

# ---------------------------------------------------------------------------
# 7. Missing .bashrc is created
# ---------------------------------------------------------------------------
H5=$TESTROOT/h5
mkdir -p "$H5"
expect_ok "missing: install without bashrc" run_q "$H5" --config-only --quiet
expect_file "missing: bashrc created" "$H5/.bashrc"
expect_contains "missing: managed block" "$MARK_START" "$H5/.bashrc"
expect_not_contains "default: ble.sh is off" "ble.sh" "$H5/.bashrc"

# ---------------------------------------------------------------------------
# 8. Symlinked .bashrc keeps the link
# ---------------------------------------------------------------------------
H6=$TESTROOT/h6
mkdir -p "$H6/dotfiles"
printf 'export KEEP=6\n' >"$H6/dotfiles/bashrc"
ln -s dotfiles/bashrc "$H6/.bashrc"
expect_ok "symlink: install" run_q "$H6" --config-only --quiet
if [ -L "$H6/.bashrc" ]; then
  pass "symlink: .bashrc still a symlink"
else
  fail "symlink: .bashrc still a symlink"
fi
expect_contains "symlink: target has managed block" "$MARK_START" "$H6/dotfiles/bashrc"
expect_contains "symlink: target keeps content" "export KEEP=6" "$H6/dotfiles/bashrc"

# ---------------------------------------------------------------------------
# 9. Uninstall removes only the managed block and managed starship config
# ---------------------------------------------------------------------------
expect_ok "uninstall: succeeds" run_q "$H1" --uninstall --quiet
expect_not_contains "uninstall: marker removed" "$MARK_START" "$H1/.bashrc"
expect_contains "uninstall: user content kept" "export KEEP=1" "$H1/.bashrc"
expect_absent "uninstall: managed starship config removed" "$H1/.config/starship.toml"

expect_ok "uninstall: user-owned starship config untouched" run_q "$H4" --uninstall --quiet
expect_contains "uninstall: user starship config kept" 'format = "custom"' "$H4/.config/starship.toml"

# ---------------------------------------------------------------------------
# 10. Full install path with stubbed network/build tools
# ---------------------------------------------------------------------------
H7=$TESTROOT/h7
STUB2=$TESTROOT/stub-full
mkdir -p "$H7" "$STUB2"

cat >"$STUB2/git" <<'EOF'
#!/bin/sh
for _last in "$@"; do :; done
mkdir -p "$_last/contrib"
printf 'all:\n\t@true\n' >"$_last/Makefile"
printf '# fake contrib\n' >"$_last/contrib/contrib.mk"
EOF
cat >"$STUB2/make" <<'EOF'
#!/bin/sh
_prefix=
while [ $# -gt 0 ]; do
  case $1 in
    PREFIX=*) _prefix=${1#PREFIX=}; shift ;;
    *) shift ;;
  esac
done
mkdir -p "$_prefix/share/blesh"
printf '# fake ble.sh\n' >"$_prefix/share/blesh/ble.sh"
EOF
cat >"$STUB2/curl" <<'EOF'
#!/bin/sh
_dest=
while [ $# -gt 0 ]; do
  case $1 in
    -o) _dest=$2; shift 2 ;;
    -*) shift ;;
    *) shift ;;
  esac
done
_work=$(mktemp -d)
printf '#!/bin/sh\necho "starship 9.9.9"\n' >"$_work/starship"
chmod +x "$_work/starship"
tar -czf "$_dest" -C "$_work" starship
rm -rf "$_work"
EOF
chmod +x "$STUB2/git" "$STUB2/make" "$STUB2/curl"

expect_ok "full: install with stubbed downloads" \
  env HOME="$H7" XDG_CONFIG_HOME="$H7/.config" XDG_STATE_HOME="$H7/.local/state" \
  PATH="$STUB2:/usr/bin:/bin" "$INSTALL" --no-system --with-ble --quiet
expect_file "full: starship installed" "$H7/.local/bin/starship"
expect_file "full: ble.sh installed" "$H7/.local/share/blesh/ble.sh"
expect_contains "full: bashrc loads ble.sh" "ble.sh must be sourced last" "$H7/.bashrc"
expect_count "full: one managed block" "$MARK_START" "$H7/.bashrc" 1

# ---------------------------------------------------------------------------
# 11. Offline payload
# ---------------------------------------------------------------------------
H8=$TESTROOT/h8
OFF=$TESTROOT/offline
mkdir -p "$H8" "$OFF/bin" "$OFF/bash-completion" "$OFF/blesh" "$OFF/fzf/shell"

printf '#!/bin/sh\necho "starship 9.9.9"\n' >"$OFF/bin/starship"
printf '#!/bin/sh\necho "fzf 9.9.9"\n' >"$OFF/bin/fzf"
printf '#!/bin/sh\necho "zoxide 9.9.9"\n' >"$OFF/bin/zoxide"
printf '# fake bash completion\n' >"$OFF/bash-completion/bash_completion"
printf '# fake fzf key bindings\n' >"$OFF/fzf/shell/key-bindings.bash"
printf '# fake fzf completion\n' >"$OFF/fzf/shell/completion.bash"
printf '# fake ble.sh\n' >"$OFF/blesh/ble.sh"
chmod +x "$OFF/bin/starship" "$OFF/bin/fzf" "$OFF/bin/zoxide"

case $(uname -m) in
  x86_64|amd64) OFF_ARCH=x86_64 ;;
  aarch64|arm64) OFF_ARCH=aarch64 ;;
  *) OFF_ARCH=$(uname -m) ;;
esac

{
  printf '# test offline bundle\n'
  printf '# arch=%s\n' "$OFF_ARCH"
  printf 'bin/starship\t%s\t%s\t9.9.9\n' "$(hash_of "$OFF/bin/starship")" "$OFF_ARCH"
  printf 'bin/fzf\t%s\t%s\t9.9.9\n' "$(hash_of "$OFF/bin/fzf")" "$OFF_ARCH"
  printf 'bin/zoxide\t%s\t%s\t9.9.9\n' "$(hash_of "$OFF/bin/zoxide")" "$OFF_ARCH"
  printf 'bash-completion/bash_completion\t%s\tany\t9.9.9\n' "$(hash_of "$OFF/bash-completion/bash_completion")"
  printf 'fzf/shell/key-bindings.bash\t%s\tany\t9.9.9\n' "$(hash_of "$OFF/fzf/shell/key-bindings.bash")"
  printf 'fzf/shell/completion.bash\t%s\tany\t9.9.9\n' "$(hash_of "$OFF/fzf/shell/completion.bash")"
  printf 'blesh/ble.sh\t%s\tany\t9.9.9\n' "$(hash_of "$OFF/blesh/ble.sh")"
} >"$OFF/manifest.tsv"

expect_ok "offline: install" \
  env HOME="$H8" XDG_CONFIG_HOME="$H8/.config" XDG_STATE_HOME="$H8/.local/state" \
  "$INSTALL" --offline="$OFF" --with-ble --quiet
expect_file "offline: starship" "$H8/.local/bin/starship"
expect_file "offline: fzf" "$H8/.local/bin/fzf"
expect_file "offline: zoxide" "$H8/.local/bin/zoxide"
expect_file "offline: bash-completion" "$H8/.local/share/awesome-skills/bash-completion/bash_completion"
expect_file "offline: fzf shell integration" "$H8/.local/share/awesome-skills/fzf/shell/key-bindings.bash"
expect_file "offline: ble.sh" "$H8/.local/share/awesome-skills/blesh/ble.sh"
expect_contains "offline: bashrc uses payload completion" \
  "awesome-skills/bash-completion/bash_completion" "$H8/.bashrc"
expect_contains "offline: bashrc points ble at fzf integration" \
  "_ble_contrib_fzf_base=" "$H8/.bashrc"
expect_contains "offline: bashrc uses payload ble.sh" \
  "awesome-skills/blesh/ble.sh" "$H8/.bashrc"

BAD=$TESTROOT/offline-bad
cp -R "$OFF" "$BAD"
printf 'tamper\n' >>"$BAD/bin/fzf"
H9=$TESTROOT/h9
mkdir -p "$H9"
expect_fail "offline: checksum mismatch is refused" \
  env HOME="$H9" XDG_CONFIG_HOME="$H9/.config" XDG_STATE_HOME="$H9/.local/state" \
  "$INSTALL" --offline="$BAD" --quiet
expect_absent "offline: checksum failure writes no config" "$H9/.bashrc"

expect_ok "offline: uninstall removes payload trees" \
  env HOME="$H8" XDG_CONFIG_HOME="$H8/.config" XDG_STATE_HOME="$H8/.local/state" \
  "$INSTALL" --uninstall --quiet
expect_absent "offline: bash-completion tree removed" "$H8/.local/share/awesome-skills/bash-completion"
expect_absent "offline: fzf integration tree removed" "$H8/.local/share/awesome-skills/fzf"
expect_absent "offline: ble.sh tree removed" "$H8/.local/share/awesome-skills/blesh"
expect_file "offline: binaries left installed" "$H8/.local/bin/starship"

# ---------------------------------------------------------------------------
# 12. CLI and wrapper dispatch
# ---------------------------------------------------------------------------
CLI_OUT=$(HOME=$H5 XDG_CONFIG_HOME=$H5/.config XDG_STATE_HOME=$H5/.local/state \
  sh "$CLI" bash --status 2>&1)
case $CLI_OUT in
  *"managed block"*) pass "cli: awesome-skills bash dispatches" ;;
  *) fail "cli: awesome-skills bash dispatches" ;;
esac

WRAPPER_OUT=$(sh "$WRAPPER" --bash-env --help 2>&1)
case $WRAPPER_OUT in
  *"--config-only"*) pass "wrapper: install.sh --bash-env dispatches" ;;
  *) fail "wrapper: install.sh --bash-env dispatches" ;;
esac

HELP_OUT=$(run_out "$H5" --help)
case $HELP_OUT in
  *"--with-ble"*)
    case $HELP_OUT in
      *"--config-only"*) pass "help: documents the main options" ;;
      *) fail "help: documents the main options" ;;
    esac
    ;;
  *) fail "help: documents the main options" ;;
esac

# ---------------------------------------------------------------------------
# 12. Fail closed
# ---------------------------------------------------------------------------
expect_fail "errors: unknown option" run_q "$H5" --nope
expect_fail "errors: status and uninstall conflict" run_q "$H5" --status --uninstall
expect_fail "errors: unexpected argument" run_q "$H5" extra

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]
