#!/usr/bin/env bash
# Compile and run every sim/**/tb_*.v or tb_*.sv with Icarus Verilog.
set -uo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
status=0
count=0

while IFS= read -r tb; do
    name="$(basename "${tb%.*}")"
    count=$((count + 1))
    echo "=== $name ==="
    # run from the testbench folder so relative .hex paths work
    if ! out="$(cd "$(dirname "$tb")" &&
        iverilog -g2012 -s "$name" -o "/tmp/$name.vvp" \
            -y "$root/src/memory" -y "$root/src/memory/optimized" -y "$root/src/comms" \
            -Y .v -Y .sv "$tb" 2>&1 &&
        vvp -N "/tmp/$name.vvp" 2>&1)"; then
        status=1
    fi
    echo "$out"
    # some testbenches exit 0 on failure, so require an explicit pass line
    if ! grep -q "TEST PASSED" <<<"$out" || grep -qE "^ERROR|Test failed" <<<"$out"; then
        echo "FAILED: $name"
        status=1
    fi
done < <(find "$root/sim" -name 'tb_*.v' -o -name 'tb_*.sv' | sort)

[ "$count" -gt 0 ] || { echo "No testbenches found"; exit 1; }
exit $status
