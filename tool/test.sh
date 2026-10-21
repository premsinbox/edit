#!/bin/sh
# Work around Flutter's generated-listener quoting bug for apostrophe paths.
set -eu
project_dir=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
runner_dir=$(mktemp -d "${TMPDIR:-/tmp}/bulk-image-tests.XXXXXX")
trap 'rm -rf "$runner_dir"' EXIT HUP INT TERM
for directory in lib test assets; do
  ln -s "$project_dir/$directory" "$runner_dir/$directory"
done
for source in pubspec.yaml pubspec.lock analysis_options.yaml; do
  cp "$project_dir/$source" "$runner_dir/$source"
done
cd "$runner_dir"
flutter pub get > /dev/null
flutter test "$@"
