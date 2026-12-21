#!/bin/sh
#
# build.sh — one entry point for building, testing and releasing.
#
# Usage:
#   ./build.sh            test build: loader + chain + SD tree + persist set
#   ./build.sh release    test build + the release artifact (folder + zip)
#   ./build.sh check      lint, style and tests
#   ./build.sh fetch      fetch + verify the pinned kaiHEN release
#   ./build.sh clean      remove dist/, .build/ and bedrop/
#
set -eu

cd "$(dirname "$0")"

mode="${1:-test}"

step() {
    printf '\n=== %s ===\n' "$1"
}

ensure_deps() {
    if [ ! -d node_modules ]; then
        echo "node_modules missing - running npm install"
        npm install
    fi
}

ensure_bedrop() {
    bedrop_dir="./bedrop"
    bedrop_repo="https://github.com/falsidge/bedROP.git"

    if [ -f "$bedrop_dir/bedROP/payload/hbui/main.js" ] || \
       [ -f "$bedrop_dir/payload/hbui/main.js" ] || \
       [ -f "$bedrop_dir/hbui/main.js" ]; then
        return 0
    fi

    echo "bedROP not found - cloning $bedrop_repo to $bedrop_dir"

    if [ -d "$bedrop_dir/.git" ]; then
        git -C "$bedrop_dir" pull --ff-only
    else
        rm -rf "$bedrop_dir"
        git clone --depth 1 "$bedrop_repo" "$bedrop_dir"
    fi
}

test_build() {
    ensure_deps

    step "build loader (dist/core.js)"
    npm run build

    step "build chain part 1 (dist/core-chain.js)"
    node tools/overlay.mjs

    step "stage the SD tree (.build/sd-root/)"
    node tools/stage-sd.mjs

    step "build the persist set (dist/persist/)"
    ensure_bedrop
    if [ -f "./bedrop/bedROP/payload/hbui/main.js" ]; then
        node tools/persist-build.mjs --bedrop ./bedrop/bedROP/payload
    elif [ -f "./bedrop/payload/hbui/main.js" ]; then
        node tools/persist-build.mjs --bedrop ./bedrop/payload
    else
        node tools/persist-build.mjs --bedrop ./bedrop
    fi

    step "test build complete"
    echo "  dist/core-chain.js  - chain part 1 (network send / save-first gate)"
    echo "  .build/sd-root/     - SD card tree (copy its contents to the card)"
    echo "  dist/persist/       - persist set (node persist-send.mjs <console-ip>)"
}

release_build() {
    test_build

    step "package the release artifact"
    node tools/package-release.mjs --version 0.1.0-20261201.1

    step "release ready"
    echo "  upload dist/release/MCSwitchFS-kaiHEN-v*.zip as the release asset"
}

case "$mode" in
    test)
        test_build
        ;;
    release)
        release_build
        ;;
    check)
        ensure_deps
        npm run check
        ;;
    fetch)
        node tools/fetch-release.mjs "${@:2}"
        ;;
    clean)
        rm -rf dist .build bedrop
        echo "removed dist/, .build/ and bedrop/"
        ;;
    *)
        echo "usage: ./build.sh [test|release|check|fetch|clean] [fetch args]" >&2
        exit 1
        ;;
esac
