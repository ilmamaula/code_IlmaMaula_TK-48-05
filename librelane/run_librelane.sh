#!/usr/bin/env bash
set -euo pipefail

cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
mkdir -p librelane/gds results/asic

librelane_bin="$(pwd -P)/../.venv-librelane/bin/librelane"
if [[ ! -x "$librelane_bin" ]]; then
    echo "ERROR: LibreLane binary not found at $librelane_bin" >&2
    exit 1
fi

"$librelane_bin" --version
docker info >/dev/null
"$librelane_bin" \
    --docker-no-tty --dockerized \
    --pdk sky130A \
    --scl sky130_fd_sc_hd \
    librelane/config.json 2>&1 | tee librelane/librelane_run.log

latest_run="$(ls -1dt librelane/runs/RUN_* | head -n 1)"
echo "Latest LibreLane run: $latest_run"

cp -f "$latest_run/final/gds/maf_history.gds" librelane/gds/maf_history.gds
cp -f "$latest_run/final/gds/maf_history.gds" results/asic/maf_history.gds
if [[ -f "$latest_run/final/klayout_gds/maf_history.klayout.gds" ]]; then
    cp -f "$latest_run/final/klayout_gds/maf_history.klayout.gds" librelane/gds/maf_history.klayout.gds
fi
cp -f "$latest_run/final/metrics.json" librelane/metrics_summary.json
cp -f "$latest_run/final/metrics.json" results/asic/metrics_summary.json

# Collect Yosys synthesis stat & OpenSTA post-PNR reports
yosys_stat="$(find "$latest_run" -path '*-yosys-synthesis/reports/stat.rpt' | head -n 1 || true)"
[[ -n "$yosys_stat" ]] && cp -f "$yosys_stat" results/asic/yosys_stat.rpt

sta_dir="$(find "$latest_run" -maxdepth 1 -type d -name '*-openroad-stapostpnr' | head -n 1 || true)"
if [[ -n "$sta_dir" ]]; then
    [[ -f "$sta_dir/summary.rpt" ]] && cp -f "$sta_dir/summary.rpt" results/asic/sta_summary.rpt
    [[ -f "$sta_dir/frequencies.rpt" ]] && cp -f "$sta_dir/frequencies.rpt" results/asic/sta_frequencies.rpt
    [[ -f "$sta_dir/max_ss_100C_1v60/checks.rpt" ]] && cp -f "$sta_dir/max_ss_100C_1v60/checks.rpt" results/asic/sta_max_ss_critical_path.rpt
    [[ -f "$sta_dir/min_ff_n40C_1v95/checks.rpt" ]] && cp -f "$sta_dir/min_ff_n40C_1v95/checks.rpt" results/asic/sta_min_ff_hold_path.rpt
    [[ -f "$sta_dir/nom_tt_025C_1v80/power.rpt" ]] && cp -f "$sta_dir/nom_tt_025C_1v80/power.rpt" results/asic/sta_nom_tt_power.rpt
fi
