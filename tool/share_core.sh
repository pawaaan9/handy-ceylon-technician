#!/bin/sh
# The customer and technician apps each carry their own copy of packages/handy_core, and the two must stay the same.
# After changing it here, run this to copy it to the other app (both folders side by side):
#   sh tool/share_core.sh ../handy-ceylon-customer
set -eu
here=$(cd "$(dirname "$0")/.." && pwd)
there=${1:?Give the other app\'s folder}
[ -d "$there/packages/handy_core" ] || { echo "No packages/handy_core in $there" >&2; exit 1; }
rsync -a --delete --exclude .dart_tool --exclude build --exclude pubspec.lock "$here/packages/handy_core/" "$there/packages/handy_core/"
echo "Copied packages/handy_core to $there"
