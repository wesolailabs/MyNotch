#!/bin/zsh
# Compiles the real app sources with each requested test entry point, then runs it.
# Usage: scripts/test.sh [ActivitiesTests ...]
set -eu
cd "$(dirname "$0")/.."
TEST_DIR=$(mktemp -d /tmp/mynotch-tests.XXXXXX)
trap 'rm -rf "$TEST_DIR"' EXIT
DEFAULT_TESTS=(ActivitiesTests DropTests LightTests RecentTests NotesTests QuickShareTests SpacesTests ShelfTests SecondPlayerTests GlassTests UpdaterTests IslandTests)
TESTS=("$@")
if (( ${#TESTS[@]} == 0 )); then TESTS=("${DEFAULT_TESTS[@]}"); fi
SOURCES=(src/*.swift)
SOURCES=(${SOURCES:#src/main.swift})
for t in "${TESTS[@]}"; do
  mkdir -p "$TEST_DIR/$t"
  cp "tests/$t.swift" "$TEST_DIR/$t/main.swift"
  echo "==> $t"
  if ! swiftc -j 6 -O -swift-version 5 -module-name MyNotchTests -target "$(uname -m)-apple-macosx14.0" \
    "${SOURCES[@]}" "$TEST_DIR/$t/main.swift" -o "$TEST_DIR/$t/run" >"$TEST_DIR/$t/build.log" 2>&1; then
      cat "$TEST_DIR/$t/build.log"
      exit 1
  fi
  "$TEST_DIR/$t/run"
done
