#!/usr/bin/env bash
# Use only the temporary home prepared by tests/install.sh.
set -euo pipefail
test "$HOME" = "${FIXTURE:?Run tests/install.sh --shells}/installer home"
test -x "$HOME/.moi/bin/moi"
unset CI
export SHELL=/bin/sh
export ZDOTDIR="$HOME/zsh config" XDG_CONFIG_HOME="$HOME/xdg config"
mkdir -p "$ZDOTDIR"
printf 'export KEEP=1\n' > "$HOME/.bashrc"
cp "$HOME/.bashrc" "$FIXTURE/original"

# Give the installer a controlling terminal while stdin still carries the script.
answer() {
    # A candidate deliberately skips setup if a default launcher exists.
    if [[ ${MOI_TEST_RELEASE%%+*} == *-* && -f "$HOME/.moi/bin/moi" ]]; then
        mv "$HOME/.moi/bin/moi" "$FIXTURE/previous-launcher"
    fi
    printf '%s\n' "$2" | script -qec "cat install.sh | env SHELL=/bin/$1 sh" /dev/null > "$FIXTURE/tty"
}
printf 'yes\n' | SHELL=/bin/bash sh install.sh > "$FIXTURE/unattended"
cmp "$FIXTURE/original" "$HOME/.bashrc"
for reply in '' n nope; do
    answer bash "$reply"
    grep -Fq "$HOME/.bashrc? [y/N]" "$FIXTURE/tty"
    cmp "$FIXTURE/original" "$HOME/.bashrc"
done
for mode in IN_NIX_SHELL=pure GUIX_ENVIRONMENT=/gnu/store/example MOI_NO_PATH=1 CI=true; do
    (export "$mode"; answer bash yes)
    if grep -Fq '[y/N]' "$FIXTURE/tty"; then exit 1; fi
    cmp "$FIXTURE/original" "$HOME/.bashrc"
done
ln -s "$FIXTURE/original" "$ZDOTDIR/.zshrc"
answer zsh yes
cmp "$FIXTURE/original" "$HOME/.bashrc"
unlink "$ZDOTDIR/.zshrc"
answer bash yes
test "$(head -n 1 "$HOME/.bashrc")" = 'export KEEP=1'
test ! -e "$HOME/.profile"
test ! -e "$ZDOTDIR/.zshrc"
test ! -e "$XDG_CONFIG_HOME"
answer bash y
if grep -Fq '[y/N]' "$FIXTURE/tty"; then exit 1; fi
test "$(grep -c '^# moi SDK launcher$' "$HOME/.bashrc")" = 1
answer zsh Y
answer fish YES
test -f "$ZDOTDIR/.zshrc"
test -f "$XDG_CONFIG_HOME/fish/conf.d/moi.fish"
test ! -e "$HOME/.zshrc"
test ! -e "$HOME/.config/fish/conf.d/moi.fish"
for shell in bash zsh; do
    "$shell" -c '. "$HOME/.moi/env"; . "$HOME/.moi/env"; test "$(command -v moi)" = "$HOME/.moi/bin/moi"'
    "$shell" -ic 'test "$(command -v moi)" = "$HOME/.moi/bin/moi" && moi help' </dev/null
done
fish --no-config -c 'source "$HOME/.moi/env.fish"; source "$HOME/.moi/env.fish"; test (command -s moi) = "$HOME/.moi/bin/moi"'
fish -c 'test (command -s moi) = "$HOME/.moi/bin/moi"; and moi help'
echo 'PASS terminal consent, skipped profiles and Bash, Zsh and Fish startup'
