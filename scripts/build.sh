#!/usr/bin/env bash
set -euo pipefail

# Cloudflare Workers Builds settings (configure in the Worker dashboard):
#   Build command: bash scripts/build.sh
#   Deploy command: npx --yes wrangler@4 deploy --config wrangler.toml
#   Build variables: HUGO_VERSION=0.170.1, GO_VERSION=1.27.4

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$repo_root"

work_dir="$(mktemp -d)"
trap 'rm -rf "$work_dir"' EXIT

expected_hugo_version="${HUGO_VERSION:-0.170.1}"
actual_hugo_version=""
if command -v hugo >/dev/null 2>&1; then
    actual_hugo_version="$(hugo version | awk '{print $2}' | sed -E 's/^v//; s/[-+].*$//' || true)"
fi
if [ "$actual_hugo_version" != "$expected_hugo_version" ]; then
    case "$expected_hugo_version" in
        0.170.1)
            hugo_archive="$work_dir/hugo_0.170.1_linux-amd64.tar.gz"
            hugo_sha256="841a5462853aefc9942e4de1e8a5d75584b6a5181941e6ad3f1d745190e03cd8"
            ;;
        *)
            printf 'Unsupported Hugo version pin: %s. Update scripts/build.sh with the release checksum before changing HUGO_VERSION.\n' \
                "$expected_hugo_version" >&2
            exit 1
            ;;
    esac

    if [ "$(uname -s)/$(uname -m)" != "Linux/x86_64" ]; then
        printf 'Cannot install pinned Hugo %s on %s/%s.\n' \
            "$expected_hugo_version" "$(uname -s)" "$(uname -m)" >&2
        exit 1
    fi

    echo "Installing Hugo $expected_hugo_version"
    curl --fail --silent --show-error --location \
        "https://github.com/gohugoio/hugo/releases/download/v${expected_hugo_version}/hugo_${expected_hugo_version}_linux-amd64.tar.gz" \
        --output "$hugo_archive"
    actual_hugo_sha256="$(node -e 'const crypto = require("node:crypto"); const fs = require("node:fs"); process.stdout.write(crypto.createHash("sha256").update(fs.readFileSync(process.argv[1])).digest("hex"));' "$hugo_archive")"
    if [ "$actual_hugo_sha256" != "$hugo_sha256" ]; then
        printf 'Hugo checksum mismatch: expected %s, found %s.\n' \
            "$hugo_sha256" "$actual_hugo_sha256" >&2
        exit 1
    fi

    tar -xzf "$hugo_archive" -C "$work_dir" hugo
    export PATH="$work_dir:$PATH"
    actual_hugo_version="$(hugo version | awk '{print $2}' | sed -E 's/^v//; s/[-+].*$//' || true)"
fi

if [ "$actual_hugo_version" != "$expected_hugo_version" ]; then
    printf 'Hugo version mismatch: expected %s; found %s.\n' \
        "$expected_hugo_version" "${actual_hugo_version:-unknown}" >&2
    exit 1
fi
echo "Using Hugo $actual_hugo_version"

expected_go_version="${GO_VERSION:-1.27.4}"
actual_go_version="$(go version | awk '{print $3}' | sed 's/^go//')"
if [ "$actual_go_version" != "$expected_go_version" ]; then
    printf 'Go version mismatch: expected %s; Cloudflare Workers Builds must set GO_VERSION=%s (found %s).\n' \
        "$expected_go_version" "$expected_go_version" "${actual_go_version:-unknown}" >&2
    exit 1
fi
echo "Using Go $actual_go_version"

echo "Downloading Go module dependencies"
go mod download

dart_sass_version="1.108.0"
dart_sass_sha256="e608a6a633af36ab518919b502581d891d50a05e3adf5bd541e977ab6a4a92a1"
dart_sass_archive="$work_dir/dart-sass.tar.gz"
curl --fail --silent --show-error --location \
    "https://github.com/sass/dart-sass/releases/download/${dart_sass_version}/dart-sass-${dart_sass_version}-linux-x64.tar.gz" \
    --output "$dart_sass_archive"
actual_dart_sass_sha256="$(node -e 'const crypto = require("node:crypto"); const fs = require("node:fs"); process.stdout.write(crypto.createHash("sha256").update(fs.readFileSync(process.argv[1])).digest("hex"));' "$dart_sass_archive")"
if [ "$actual_dart_sass_sha256" != "$dart_sass_sha256" ]; then
    printf 'Dart Sass checksum mismatch: expected %s, found %s.\n' \
        "$dart_sass_sha256" "$actual_dart_sass_sha256" >&2
    exit 1
fi
tar -xzf "$dart_sass_archive" -C "$work_dir"
export PATH="$work_dir/dart-sass:$PATH"
sass --version

echo "Building Hugo site"
hugo --minify --environment production --cleanDestinationDir \
    --config hugo.toml --logLevel info

echo "Obfuscating generated site assets"
go tool github.com/wigglep1ne/theme/cmd/obfuscate -verbose ./public

echo "Refreshing generated asset fingerprints"
bash scripts/refresh-asset-fingerprints.sh ./public

echo "Cloudflare build complete: $(find public -type f | wc -l | tr -d ' ') files"
