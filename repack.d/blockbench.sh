#!/bin/sh

# The upstream DEB lowercases the name. Keep the existing RPM identity
# so upgrades from the vendor RPM do not install a second package.
sed -i 's/^Name: *blockbench$/Name: Blockbench/' "$2" || exit 1

# Keep the generic Electron dependency and launcher handling.
exec /bin/sh "$(dirname "$0")/generic-default.sh" "$@"
