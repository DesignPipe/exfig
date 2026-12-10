#!/bin/bash
# Build the Linux release binary of ExFig.
#
# Usage (inside the swift:<version>-jammy container):
#   ./Scripts/build-linux-release.sh
#
# The binary links libxml2 statically, together with the static libraries
# that libxml2 needs (ICU, lzma). Ubuntu 26.04 has libxml2.so.16 only, so a
# binary that needs libxml2.so.2 does not start there.
#
# Foundation adds `-lxml2` itself. To make that flag find the static archives,
# the script writes a linker script named libxml2.so into its own directory
# and puts that directory first in the library search path.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
LINK_DIR="$PROJECT_ROOT/.build/static-libxml2"
LIB_DIR="/usr/lib/$(uname -m)-linux-gnu"

# Static libraries that libxml2 needs, from its pkg-config file.
# Libraries that every distribution has with the same soname stay dynamic.
static_libs=()
dynamic_libs=()
for flag in $(pkg-config --static --libs-only-l libxml-2.0); do
    name="${flag#-l}"
    case "$name" in
        m | dl | pthread | z | c) dynamic_libs+=("-l$name") ;;
        *)
            archive="$LIB_DIR/lib$name.a"
            if [[ ! -f "$archive" ]]; then
                echo "error: $archive does not exist. Install the -dev package of $name." >&2
                exit 1
            fi
            static_libs+=("$archive")
            ;;
    esac
done

# ICU is C++: it needs the C++ runtime.
dynamic_libs+=("-lstdc++")

mkdir -p "$LINK_DIR"
echo "GROUP ( ${static_libs[*]} ${dynamic_libs[*]} )" > "$LINK_DIR/libxml2.so"
echo "Linker script $LINK_DIR/libxml2.so:"
cat "$LINK_DIR/libxml2.so"

cd "$PROJECT_ROOT"
swift build -c release --build-system native \
    --static-swift-stdlib \
    -Xlinker "-L$LINK_DIR" \
    -Xlinker -lcurl \
    -Xlinker -lxml2 \
    -Xlinker -lssl \
    -Xlinker -lcrypto \
    -Xlinker -lz

BINARY="$PROJECT_ROOT/.build/x86_64-unknown-linux-gnu/release/exfig"
echo "Shared libraries of $BINARY:"
ldd "$BINARY"

if ldd "$BINARY" | grep -qE 'libxml2|libicu|liblzma'; then
    echo "error: the binary links libxml2, ICU or lzma dynamically." >&2
    exit 1
fi
