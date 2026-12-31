#!/usr/bin/env bash
set -euo pipefail

cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
mkdir -p reports ../results/fpga

local_tools="$(pwd -P)/../../.tools/ubuntu-noble-amd64/usr"
verilator_cmd=(verilator)
yosys_cmd=(yosys)
if [[ -x "$local_tools/bin/verilator_bin" && -x "$local_tools/bin/yosys" ]]; then
    verilator_cmd=(env "VERILATOR_ROOT=$local_tools/share/verilator" "$local_tools/bin/verilator_bin")
    yosys_cmd=("$local_tools/bin/yosys")
fi

# 1. Verilog-2001 FPGA wrapper lint & local Yosys pre-synthesis check
{
    echo "=== Verilator Verilog-2001 Lint: fpga_top.v + src/maf_history.v ==="
    "${verilator_cmd[@]}" --version
    "${verilator_cmd[@]}" --lint-only -Wall --language 1364-2001 --top-module fpga_top ../src/maf_history.v fpga_top.v
    echo "PASS: Verilator Verilog-2001 lint (fpga_top)"
    echo ""
    echo "=== Yosys 0.33 Cyclone V Pre-Synthesis Check (begin:map_ffs) ==="
    "${yosys_cmd[@]}" -V
    "${yosys_cmd[@]}" -Q -T -p "read_verilog ../src/maf_history.v fpga_top.v; synth_intel_alm -family cyclonev -top fpga_top -run begin:map_ffs; check; stat"
    echo ""
    echo "=== Yosys 0.33 Generic Synthesis Check (fpga_top, -noabc) ==="
    "${yosys_cmd[@]}" -Q -T -p "read_verilog ../src/maf_history.v fpga_top.v; synth -top fpga_top -noabc; check -assert; stat"
} 2>&1 | tee reports/yosys_cyclonev_precheck.log
cp -f reports/yosys_cyclonev_precheck.log ../results/fpga/

# 2. Locate and run Intel/Altera Quartus Prime compilation, TimeQuest STA, and Power Analyzer
quartus_bin=""
if command -v quartus_sh >/dev/null 2>&1; then
    quartus_bin="$(command -v quartus_sh)"
else
    for candidate in \
        "$(pwd -P)/../../Ghibran_Assignment/.tools/quartus-lite/24.1std/quartus/bin/quartus_sh" \
        "$(pwd -P)/../../.tools/quartus-lite/24.1std/quartus/bin/quartus_sh" \
        /opt/intelFPGA*/*/quartus/bin/quartus_sh \
        /opt/altera*/*/quartus/bin/quartus_sh \
        "$HOME"/intelFPGA*/*/quartus/bin/quartus_sh \
        "$HOME"/altera*/*/quartus/bin/quartus_sh \
        /mnt/c/intelFPGA*/*/quartus/bin64/quartus_sh.exe \
        /mnt/c/altera*/*/quartus/bin64/quartus_sh.exe; do
        if [[ -x "$candidate" ]]; then
            quartus_bin="$candidate"
            break
        fi
    done
fi

if [[ -n "$quartus_bin" ]]; then
    echo "Found Quartus Prime: $quartus_bin"
    "$quartus_bin" -t compile_quartus.tcl 2>&1 | tee reports/quartus_compile.log
    cp -f reports/quartus_compile.log ../results/fpga/
    for ext in flow.rpt map.rpt map.summary fit.rpt fit.summary sta.rpt sta.summary pow.rpt pow.summary sof; do
        if [[ -f "output_files/maf_history_fpga.$ext" ]]; then
            cp -f "output_files/maf_history_fpga.$ext" reports/
            cp -f "output_files/maf_history_fpga.$ext" ../results/fpga/
        fi
    done
else
    bash ../scripts/check_host_quartus.sh 2>&1 | tee reports/quartus_compile.log
    cp -f reports/quartus_compile.log ../results/fpga/
fi
