#!/usr/bin/env bash
# Install the standalone Dart Sass release used by Hugo's toCSS.
# Hugo builds without LibSass need a `sass` binary on PATH.
set -euo pipefail

DART_SASS_VERSION="${DART_SASS_VERSION:-1.109.0}"

case "$(uname -m)" in
  x86_64) arch=x64 ;;
  aarch64 | arm64) arch=arm64 ;;
  *) echo "Unsupported architecture: $(uname -m)" >&2; exit 1 ;;
esac

url="https://github.com/sass/dart-sass/releases/download/${DART_SASS_VERSION}/dart-sass-${DART_SASS_VERSION}-linux-${arch}.tar.gz"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

curl -fsSL "$url" -o "$tmp/dart-sass.tar.gz"
tar -xzf "$tmp/dart-sass.tar.gz" -C "$tmp"

sudo rm -rf /usr/local/lib/dart-sass
sudo mv "$tmp/dart-sass" /usr/local/lib/dart-sass
sudo ln -sf /usr/local/lib/dart-sass/sass /usr/local/bin/sass

sass --version
