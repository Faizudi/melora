#!/usr/bin/env bash
set -e
for f in tests/*_test.luau; do
  echo "== $f"
  luau "$f"
done
echo "all test files passed"
