#!/usr/bin/env sh
# Read the entire function before running a piped installation.
install_moi() (
    set -eu
    case "$(uname -s)-$(uname -m)" in
        Linux-x86_64|Darwin-arm64|Darwin-x86_64) ;;
        *) echo "Use Linux x64, macOS x64 or macOS arm64." >&2; exit 1 ;;
    esac
    for tool in curl tar unzip make; do
        command -v "$tool" >/dev/null || { echo "Install $tool first." >&2; exit 1; }
    done
    version=${MOI_VERSION:-}
    if [ -z "$version" ]; then
        url=$(curl -fsSL --retry 3 -o /dev/null -w '%{url_effective}' https://github.com/moi-meta/moi/releases/latest)
        version=${url##*/v}
        case ${version%%+*} in *-*) echo 'Expected a stable moi release.' >&2; exit 1 ;; esac
    fi
    case $version in *[!0-9A-Za-z.+-]*|'') echo 'Invalid MOI_VERSION.' >&2; exit 1 ;; esac
    number='(0|[1-9][0-9]*)'
    id="($number|[0-9]*[A-Za-z-][0-9A-Za-z-]*)"
    printf '%s\n' "$version" | LC_ALL=C grep -Eq "^$number\.$number\.$number(-$id(\.$id)*)?(\+[0-9A-Za-z-]+(\.[0-9A-Za-z-]+)*)?$" ||
        { echo 'Set MOI_VERSION to one exact SemVer release.' >&2; exit 1; }
    export MOI_SDK="${MOI_SDK:-$HOME/.moi/sdk}"
    mkdir -p "$MOI_SDK/moi"
    MOI_SDK=$(cd "$MOI_SDK" && pwd -P)
    dest="$MOI_SDK/moi/$version"
    bin="$HOME/.moi/bin"
    if [ -L "$bin/moi" ] || { [ -e "$bin/moi" ] && ! grep -q '^# moi SDK launcher$' "$bin/moi"; }; then
        echo "Unrelated launcher at $bin/moi" >&2; exit 1
    fi
    tmp=$(mktemp -d "$MOI_SDK/moi/.install.XXXXXXXX")
    trap 'rm -rf -- "$tmp"' EXIT
    release="https://github.com/moi-meta/moi/releases/download/v$version"
    curl -fsSL --retry 3 "$release/SHA256SUMS.txt" -o "$tmp/sums"
    sha=$(awk '$2 == "moi-source.zip" {print $1}' "$tmp/sums")
    [ "${#sha}" -eq 64 ] && echo "$sha" | grep -Eq '^[0-9a-fA-F]+$' || { echo 'Missing SDK checksum.' >&2; exit 1; }
    check_identity() {
        if [ -f "$1/VERSION" ] || [ -f "$1/tools/cli/versions.ss" ]; then
            [ "$(tr -d '\r' < "$1/VERSION")" = "$version" ] || { echo 'SDK version mismatch.' >&2; exit 1; }
        fi
    }
    if [ -e "$dest" ]; then
        [ ! -L "$dest" ] && [ -f "$dest/tools/moi.ss" ] && [ "$(cat "$dest/.source-sha256")" = "$sha" ] || {
            echo "Unrecognized installation at $dest" >&2; exit 1;
        }
        check_identity "$dest"
    else
        curl -fsSL --retry 3 "$release/moi-source.zip" -o "$tmp/moi-source.zip"
        (
            cd "$tmp"
            if command -v sha256sum >/dev/null; then
                echo "$sha  moi-source.zip" | sha256sum -c -
            else
                echo "$sha  moi-source.zip" | shasum -a 256 -c -
            fi
            unzip -q moi-source.zip
        )
        src="$tmp/moi-$version"
        check_identity "$src"
        [ -f "$src/tools/moi.ss" ] || { echo 'This installer requires moi 0.43.0 or later.' >&2; exit 1; }
        chmod +x "$src/moi"
        printf '%s' "$sha" > "$src/.source-sha256"
        mv "$src" "$dest"
    fi
    "$dest/moi" prepare --host-only </dev/null
    "$dest/moi" doctor --host-only </dev/null
    # A project pin can select an installed candidate through the current
    # launcher. Leave the default and shell startup files alone on upgrades.
    case ${version%%+*} in
        *-*) if [ -f "$bin/moi" ]; then
            echo "Installed moi $version at $dest. Kept the existing launcher."
            echo "Set .moi-version to $version or run $dest/moi directly."
            exit 0
        fi ;;
    esac
    mkdir -p "$bin"
    {
        echo '#!/usr/bin/env sh'
        echo '# moi SDK launcher'
        printf "export MOI_SDK='%s'\n" "$(printf '%s' "$MOI_SDK" | sed "s/'/'\\\\''/g")"
        printf 'exec "$MOI_SDK/moi/%s/moi" "$@"\n' "$version"
    } > "$tmp/moi"
    chmod +x "$tmp/moi"
    mv "$tmp/moi" "$bin/moi"
    echo "Installed moi $version at $dest"
    [ -z "${MOI_NO_PATH:-}" ] || exit 0

    # These two helpers belong to moi. The one-liner sources one of them
    # in the current shell whether or not a startup file is updated.
    helper() {
        if [ ! -e "$1" ] && [ ! -L "$1" ]; then
            printf '# moi SDK launcher\n%s\n' "$2" > "$1"
        fi
    }
    helper "$HOME/.moi/env" 'case ":$PATH:" in *":$HOME/.moi/bin:"*) ;; *) export PATH="$HOME/.moi/bin:$PATH" ;; esac'
    helper "$HOME/.moi/env.fish" 'contains -- "$HOME/.moi/bin" $PATH; or set -gx PATH "$HOME/.moi/bin" $PATH'

    shell=${SHELL:-}
    shell=${shell##*/}
    hook='[ ! -r "$HOME/.moi/env" ] || . "$HOME/.moi/env"'
    case $shell in
        bash)
            file="$HOME/.bashrc"
            if [ "$(uname -s)" = Darwin ]; then
                file="$HOME/.bash_profile"
                for login in .bash_profile .bash_login .profile; do
                    if [ -f "$HOME/$login" ]; then file="$HOME/$login"; break; fi
                done
            fi ;;
        zsh) file="${ZDOTDIR:-$HOME}/.zshrc" ;;
        fish)
            file="${XDG_CONFIG_HOME:-$HOME/.config}/fish/conf.d/moi.fish"
            hook='test -r "$HOME/.moi/env.fish"; and source "$HOME/.moi/env.fish"' ;;
        sh|dash) file="$HOME/.profile" ;;
        *) file= ;;
    esac
    if [ "$shell" = fish ]; then
        echo 'Activate in Fish with: source "$HOME/.moi/env.fish"'
    else
        echo 'Activate in a POSIX shell with: . "$HOME/.moi/env"'
    fi
    # A store-backed development shell is temporary. Do not persist a
    # launcher in the host's profiles, even on a foreign distribution.
    managed=${IN_NIX_SHELL:-}${GUIX_ENVIRONMENT:-}
    case "${NIX_CC:-}:$(command -v sh)" in
        /nix/store/*|*:/nix/store/*|*:/gnu/store/*) managed=yes ;;
    esac
    if [ -n "$managed" ] || [ -f /etc/NIXOS ] ||
       grep -Eq '^ID="?(nixos|guix)"?$' /etc/os-release 2>/dev/null; then
        echo 'Nix or Guix environment detected. Leaving shell profiles unchanged.'
        exit 0
    fi
    [ -n "$file" ] && [ -z "${CI:-}" ] && [ -t 1 ] && [ -t 2 ] || exit 0
    # Avoid links into managed dotfiles, including linked configuration directories.
    editable() {
        case $file in /*) ;; *) return 1 ;; esac
        parent=${file%/*}
        while [ -n "$parent" ]; do
            [ ! -L "$parent" ] || return 1
            parent=${parent%/*}
        done
        [ ! -L "$file" ] && { [ ! -e "$file" ] || { [ -f "$file" ] && [ -r "$file" ] && [ -w "$file" ]; }; }
    }
    editable || exit 0
    if [ -f "$file" ] && { [ "$shell" = fish ] || grep -Fq -e '# moi SDK launcher' -e '.moi/env' -e '.moi/bin' "$file"; }; then
        exit 0
    fi
    # stdin contains this script when invoked via curl | sh. Read the
    # controlling terminal separately and treat EOF or no terminal as No.
    if {
        printf 'Add moi to PATH for future %s sessions by updating %s? [y/N] ' "$shell" "$file"
        IFS= read -r answer
    } 2>/dev/null </dev/tty >/dev/tty; then
        case $answer in
            [yY]|[yY][eE][sS])
                if editable && mkdir -p "${file%/*}" &&
                   printf '\n# moi SDK launcher\n%s\n' "$hook" >> "$file"; then
                    echo "Updated $file"
                else
                    echo "Could not update $file. Use the activation command above." >&2
                fi ;;
        esac
    fi
)
install_moi
