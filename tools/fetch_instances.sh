#!/usr/bin/env bash
# Download the instances that are not committed, from frozen URLs, and check
# their sha256. GAPLIB and Yagiura state no licence.
#
#   instances/gaplib/    all of GAPLIB, from the archive of Vertigo.jl at a fixed commit
#   instances/yagiura/   types C and D with 400 to 1600 tasks, from the Web Archive
#
# usage: tools/fetch_instances.sh      needs curl, unzip and sha256sum
set -euo pipefail
cd "$(dirname "$0")/../instances"

vertigo=https://raw.githubusercontent.com/guimarqu/Vertigo.jl/bf376be2fbd6082173410ec4659eb65d0bf196ff
yagiura=https://web.archive.org/web/20240703211309id_/http://www.al.cm.is.nagoya-u.ac.jp/~yagiura/gap

download=$(mktemp -d)
trap 'rm -rf "$download"' EXIT

fetch() { # url sha256 file
    curl --fail --silent --show-error --location --retry 3 -o "$download/$3" "$1"
    echo "$2  $download/$3" | sha256sum --check --quiet
}

fetch "$vertigo/examples/gap/instances.zip" \
    a4e093863ec0063ef6116087ec717c17a538edaf8abc4e2ea5db9d80c43346b5 gaplib.zip
mkdir -p gaplib
unzip -qo "$download/gaplib.zip" -d gaplib
# The archive has a copy of beas_50_10_0 under the name beas_15_5_0. The right
# beas_15_5_0 is in gaplib_small/.
mv gaplib/beas_15_5_0.json gaplib/beas_50_10_0.json

fetch "$yagiura/gap_c.zip" \
    6924863b0ad4d4e58aa933bce69d1db21097541632d4d7eeae4c54fb89724d2e gap_c.zip
fetch "$yagiura/gap_d.zip" \
    188f4146ded9958ae7af0820788b486287ebe742ee2800623e5f003965e9930a gap_d.zip
mkdir -p yagiura
# The smaller ones are in GAPLIB, as gapc_* and gapd_*.
for type in c d; do
    unzip -qo "$download/gap_$type.zip" "$type*400" "$type*900" "$type*1600" -d yagiura
done

echo "$(ls gaplib | wc -l) GAPLIB and $(ls yagiura | wc -l) Yagiura instances"
