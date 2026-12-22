#!/bin/bash
set -e
cd "$(dirname "$0")"
./build.sh
rm -rf dmg-staging ChikuToolbox.dmg
mkdir dmg-staging
cp -R "Chiku Toolbox.app" dmg-staging/
ln -s /Applications dmg-staging/Applications
hdiutil create -volname "Chiku Toolbox" -srcfolder dmg-staging -ov -format UDZO ChikuToolbox.dmg
rm -rf dmg-staging
echo "Done: ChikuToolbox.dmg"
