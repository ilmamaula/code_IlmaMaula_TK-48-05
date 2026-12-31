#!/usr/bin/env bash
set -euo pipefail

cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
mkdir -p fpga/reports results/fpga

WORKDIR="$(pwd -P)"
docker info >/dev/null
log=$(mktemp)
trap 'rm -f "$log"' EXIT

docker run --rm -u "$(id -u):$(id -g)" \
    -v "$WORKDIR:$WORKDIR" \
    -w "$WORKDIR/fpga" \
    ghcr.io/librelane/librelane:3.1.1 \
    bash -c '
        set -euo pipefail
        echo "=== 1. Yosys 0.72 + ABC9 Cyclone V ALM Synthesis: fpga_top.v + maf_history.v (Verilog-2001) ==="
        yosys -V
        yosys -Q -T -p "read_verilog ../src/maf_history.v fpga_top.v; synth_intel_alm -family cyclonev -top fpga_top; check; stat"
        echo ""
        echo "=== 2. Yosys 0.72 + ABC9 Cyclone V ALM Synthesis: maf_history.v (standalone core) ==="
        yosys -Q -T -p "read_verilog ../src/maf_history.v; synth_intel_alm -family cyclonev -top maf_history; check; stat"
    ' 2>&1 | tee "$log"
cp -f "$log" fpga/reports/yosys072_cyclonev_alm_synth.log

docker run --rm -u "$(id -u):$(id -g)" \
    -v "$WORKDIR:$WORKDIR" \
    -w "$WORKDIR/fpga" \
    ghcr.io/librelane/librelane:3.1.1 \
    bash -c '
        set -euo pipefail
        yosys -Q -T -p "read_verilog ../src/maf_history.v fpga_top.v; prep -top fpga_top; opt_clean; show -format dot -prefix reports/fpga_top_rtl fpga_top"
        yosys -Q -T -p "read_verilog ../src/maf_history.v; prep -top maf_history; opt_clean; show -format dot -prefix reports/maf_history_rtl maf_history"
        yosys -Q -T -p "read_verilog ../src/maf_history.v; synth_intel_alm -family cyclonev -top maf_history; opt_clean; show -format dot -prefix reports/maf_history_techmap maf_history"
    '

cp -f fpga/reports/yosys072_cyclonev_alm_synth.log results/fpga/
for schematic in fpga_top_rtl maf_history_rtl maf_history_techmap; do
    if [[ -f "fpga/reports/$schematic.dot" ]]; then
        cp -f "fpga/reports/$schematic.dot" results/fpga/
    fi
done
