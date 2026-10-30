#!/bin/sh
# A single-device-architecture release APK, including matching plugin libraries.
set -eu
project_dir=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$project_dir"
exec flutter build apk --release --target-platform android-arm64 --split-per-abi "$@"
