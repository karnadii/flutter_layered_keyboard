#!/usr/bin/env bash
# Analyzes and tests a companion package against the oldest core its pubspec
# allows, taken from pub.dev. The workspace always resolves its own core, so a
# companion that needs something newer than it says is not noticed there.
#
#   tool/check_lowest_core.sh flutter_layered_keyboard_panels
#
# The core has to be on pub.dev already, which is why this runs when a
# companion is released and not on every pull request.
set -euo pipefail

package="$1"
root="$(cd "$(dirname "$0")/.." && pwd)"
source_dir="${root}/packages/${package}"
if [ ! -f "${source_dir}/pubspec.yaml" ] || [ "${package}" = flutter_layered_keyboard ]; then
  echo "Not a companion package: ${package}" >&2
  exit 2
fi

target="$(mktemp -d)"
trap 'rm -rf "${target:?}"' EXIT
(cd "${source_dir}" && tar --exclude=.dart_tool --exclude=build \
  --exclude=example --exclude=pubspec.lock -cf - .) | tar -xf - -C "${target}"
cd "${target}"
sed -i.bak '/^resolution: workspace$/d' pubspec.yaml && rm pubspec.yaml.bak

flutter pub get
flutter pub downgrade flutter_layered_keyboard
flutter pub deps --style=compact | grep -E '^- flutter_layered_keyboard '
flutter analyze --fatal-infos lib
flutter test
