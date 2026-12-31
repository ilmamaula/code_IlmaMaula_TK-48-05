#!/usr/bin/env bash
set -euo pipefail

cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
mkdir -p results/simulation results/figures docs/figures

local_tools="$(pwd -P)/../.tools/ubuntu-noble-amd64/usr"
ivl_support="$local_tools/lib/x86_64-linux-gnu/ivl"

if [[ -x "$local_tools/bin/verilator_bin" ]]; then
    verilator_cmd=(env "VERILATOR_ROOT=$local_tools/share/verilator" "$local_tools/bin/verilator_bin")
    iverilog_cmd=("$local_tools/bin/iverilog" -B "$ivl_support")
    vvp_cmd=("$local_tools/bin/vvp" -M "$ivl_support")
    yosys_cmd=("$local_tools/bin/yosys")
else
    verilator_cmd=(verilator)
    iverilog_cmd=(iverilog)
    vvp_cmd=(vvp)
    yosys_cmd=(yosys)
fi

core="src/maf_history.v"
build_dir="$(mktemp -d)"
trap 'rm -rf "$build_dir"' EXIT

{
    "${verilator_cmd[@]}" --version
    "${verilator_cmd[@]}" --lint-only -Wall --language 1364-2001 "$core"
    printf 'PASS: Verilator Verilog-2001 lint (%s) — Ilma Maula (101032400169, TK-48-05)\n' "$core"
} 2>&1 | tee tb/lint.log
cp -f tb/lint.log results/simulation/lint.log

python3 tb/golden_model_history.py
{
    "${iverilog_cmd[@]}" -g2001 -Wall -s tb_maf_history -o "$build_dir/sim.out" \
        "$core" tb/tb_maf_history.v
    "${vvp_cmd[@]}" "$build_dir/sim.out"
} 2>&1 | tee tb/simulation.log
cp -f tb/simulation.log results/simulation/simulation.log
cp -f tb/waveform_maf_history.vcd results/simulation/waveform_maf_history.vcd

{
    "${yosys_cmd[@]}" -V
    "${yosys_cmd[@]}" -Q -T -p "read_verilog $core; synth -top maf_history -noabc; check -assert; stat"
} 2>&1 | tee tb/synthesis.log
cp -f tb/synthesis.log results/simulation/synthesis.log
