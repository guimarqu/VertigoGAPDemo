#!/usr/bin/env bash
# Add the instances of GAPLIB to benchmark/instances/. They state no licence, so
# they are downloaded (frozen URL, sha256 checked), never committed. The 23
# instances of OR-Library are already there.
#
# usage: benchmark/fetch_instances.sh [PATTERN]     e.g. 'gapd_*', default: all
set -euo pipefail
cd "$(dirname "$0")"

if [ ! -d ../instances/gaplib ]; then
    ../tools/fetch_instances.sh
fi
for path in ../instances/gaplib/${1:-*}.json; do
    name=$(basename "$path")
    if [ ! -e "instances/$name" ]; then
        ln -s "../../instances/gaplib/$name" "instances/$name"
    fi
done
echo "$(ls instances | wc -l) instances in benchmark/instances"
