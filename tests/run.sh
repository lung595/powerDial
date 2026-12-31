#!/bin/sh
# The plugin's own tests: core/Dial.js under gjs. Run from anywhere: sh tests/run.sh
here="$(cd "$(dirname "$0")" && pwd)"
failed=0
for t in "$here"/*.test.js; do
    gjs "$t" || failed=1
done
exit "$failed"
