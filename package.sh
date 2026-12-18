#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
bash build.sh --universal
stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT
mkdir "$stage/image"
ditto --norsrc Island.app "$stage/image/Island.app"
xattr -cr "$stage/image/Island.app"
codesign --verify --strict --all-architectures "$stage/image/Island.app"
ln -s /Applications "$stage/image/Applications"
hdiutil create -quiet -volname Island -srcfolder "$stage/image" -format UDZO "$stage/Island.dmg"
hdiutil verify "$stage/Island.dmg"
mv "$stage/Island.dmg" Island.dmg
