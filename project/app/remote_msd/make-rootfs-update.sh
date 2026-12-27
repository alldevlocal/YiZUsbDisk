#!/bin/bash
#
# Create a rootfs update tarball for update-msd-http.
# Usage: make-rootfs-update.sh [-o output.tar.gz] [rootfs-path ...]
# Rootfs paths are relative to the staged Buildroot rootfs.
# With no paths, the current custom files are packaged.

set -euo pipefail

TOP=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)
ROOTFS="$TOP/output/out/rootfs_uclibc_rv1106"
OVERLAY="$TOP/project/cfg/BoardConfig_IPC/overlay/overlay-luckfox-buildroot-msd"
OUTPUT="$TOP/output/rootfs-update.tar.gz"

usage() {
    echo "Usage: $0 [-o output.tar.gz] [rootfs-path ...]" >&2
    exit 2
}

while getopts ":o:h" opt; do
    case "$opt" in
        o) OUTPUT="$OPTARG" ;;
        h) usage ;;
        *) usage ;;
    esac
done
shift $((OPTIND - 1))

if [ "$#" -eq 0 ]; then
    set -- \
        usr/bin/msd_http \
        usr/sbin/update-msd-http \
        usr/libexec/dhcp-link \
        etc/init.d/S40network
fi

[ -d "$ROOTFS" ] || {
    echo "make-rootfs-update: rootfs not found: $ROOTFS" >&2
    echo "make-rootfs-update: run ./build.sh firmware first" >&2
    exit 1
}

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
FILES=()

for rel in "$@"; do
    rel=${rel#/}
    case "$rel" in
        ''|..|../*|*/..|*/../*)
            echo "make-rootfs-update: invalid path: $rel" >&2
            exit 1
            ;;
    esac

    src="$ROOTFS/$rel"
    if [ -L "$src" ] || [ ! -f "$src" ]; then
        echo "make-rootfs-update: file not found in rootfs: $rel" >&2
        exit 1
    fi

    if [ -f "$OVERLAY/$rel" ] && ! cmp -s "$OVERLAY/$rel" "$src"; then
        echo "make-rootfs-update: warning: rootfs $rel differs from overlay" >&2
        echo "make-rootfs-update: warning: run ./build.sh firmware for the latest version" >&2
    fi

    mkdir -p "$TMP/$(dirname "$rel")"
    cp -p "$src" "$TMP/$rel"
    FILES+=("$rel")
done

mkdir -p "$(dirname "$OUTPUT")"
tar --owner=0 --group=0 -C "$TMP" -czf "$OUTPUT" "${FILES[@]}"

echo "make-rootfs-update: created $OUTPUT"
tar -tzf "$OUTPUT"
