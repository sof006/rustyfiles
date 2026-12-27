#!/usr/bin/env bash
# Puts the package made by makepkg and installer.sh into one file that installs itself.
# Usage: packaging/arch/build-installer.sh <package.pkg.tar.zst> <output.run>
set -euo pipefail
here="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
package="$1"
out="$2"
sum="$(sha256sum "$package" | cut -d' ' -f1)"
sed -e "s|@PACKAGE@|$(basename "$package")|" -e "s|@SHA256@|$sum|" "$here/installer.sh" > "$out"
cat "$package" >> "$out"
chmod 755 "$out"
echo "Built $out"
