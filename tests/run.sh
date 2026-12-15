#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
/usr/bin/python3 -IB tests/test_install.py
clang -fobjc-arc -framework Carbon -framework Foundation src/InputSource.m -o "$tmp/tis"
"$tmp/tis" | grep -q '^\* '
clang -fobjc-arc -framework AppKit -framework QuartzCore tests/AdapterCheck.m -o "$tmp/check"
"$tmp/check"
