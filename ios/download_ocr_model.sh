#!/bin/bash
# Downloads the text recognition model that the iOS app needs for scanning.
# Swift Package Manager can't bundle it, and it isn't committed. Run once after
# cloning. Keep VERSION in step with google-mlkit-swiftpm in Package.resolved.
set -euo pipefail

VERSION=9.0.3
SHA256=c790283599f67708c06fd93de61d96823ce2ad984ad00bfda5922afda0861758
NAME=LatinOCRResources.bundle

ios_dir="$(cd "$(dirname "$0")" && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

curl -fsSL -o "$tmp/model.zip" \
  "https://github.com/d-date/google-mlkit-swiftpm/releases/download/$VERSION/$NAME.zip"
echo "$SHA256  $tmp/model.zip" | shasum -a 256 -c -
unzip -q "$tmp/model.zip" -d "$tmp"
rm -rf "${ios_dir:?}/$NAME"
mv "$tmp/$NAME" "$ios_dir/$NAME"
echo "Installed ios/$NAME"
