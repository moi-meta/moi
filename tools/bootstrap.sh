#!/usr/bin/env sh
# Install the pinned Chez compiler before the Scheme CLI can run.
set -eu
tools=$(cd "$(dirname "$0")" && pwd)
chez="$MOI_SDK/csv10.4.1"
machine=$1
compiler=${CC:-cc}
if [ -z "${CC:-}" ] && ! command -v cc >/dev/null; then compiler=gcc; fi
command -v "$compiler" >/dev/null || { echo "Install a C compiler or set CC." >&2; exit 1; }
if [ ! -d "$chez" ]; then
    cache="$MOI_SDK/moi-cache"
    mkdir -p "$cache"
    cd "$cache"
    archive=csv10.4.1.tar.gz
    sha=2e74952db7bc177f0c3602e2217a341ba677d733eec4cd7726418c3a4e1ef308
    [ -f "$archive" ] || curl -fsSL --retry 3 "https://github.com/cisco/ChezScheme/releases/download/v10.4.1/$archive" -o "$archive"
    if command -v sha256sum >/dev/null; then
        echo "$sha  $archive" | sha256sum -c -
    else
        echo "$sha  $archive" | shasum -a 256 -c -
    fi
    tar -xf "$archive" -C "$MOI_SDK"
fi
cd "$chez"
bin="$chez/$machine/bin/$machine"
if [ ! -x "$bin/scheme" ]; then
    sh ./configure "-m=$machine" --disable-x11 --disable-curses
    make
fi
case $machine in
    ta6le)
        # Respect the toolchain's library search path, including split dev
        # outputs. Plain compiler defaults also work for host-only installs.
        if command -v pkg-config >/dev/null && pkg-config --exists libcrypto zlib; then
            flags=$(pkg-config --cflags --libs libcrypto zlib)
            set -f
            # pkg-config emits a list of compiler arguments.
            set -- -shared -fPIC $flags
        elif [ "$("$compiler" -print-file-name=libcrypto.so)" = libcrypto.so ] &&
             crypto=$("$compiler" -print-file-name=libcrypto.so.3) && [ -f "$crypto" ]; then
            # Ubuntu hosts with just the OpenSSL 3 runtime lack the linker alias.
            set -- -shared -fPIC "$crypto" -lz
        else
            set -- -shared -fPIC -lcrypto -lz
        fi ;;
    *) set -- -dynamiclib -lz ;;
esac
"$compiler" -O2 "$tools/cli/host.c" -o "$bin/moi-host-3.so" "$@"
