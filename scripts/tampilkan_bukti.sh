#!/usr/bin/env bash
# Menampilkan bukti hasil langsung di terminal, untuk di-screenshot.
# Pemakaian: bash scripts/tampilkan_bukti.sh sim|fpga|asic
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."

echo "Ilma Maula | NIM 101032400169 | TK-48-05"
echo "Dijalankan oleh: $(whoami)@$(uname -n) | $(date '+%Y-%m-%d %H:%M:%S %Z')"
echo

case "${1:-}" in
sim)
    make --no-print-directory lint
    make --no-print-directory sim
    ;;
fpga)
    r=fpga/reports/maf_history_fpga
    echo "== $r.fit.summary"; head -n 14 "$r.fit.summary"
    echo "== $r.sta.rpt (Fmax)"; grep -E '^; [0-9.]+ MHz' "$r.sta.rpt"
    echo "== $r.sta.summary"; grep -A1 -E '(Setup|Hold) ' "$r.sta.summary" | grep -E 'Type|Slack'
    echo "== $r.pow.summary"; tail -n 5 "$r.pow.summary"
    ;;
asic)
    run=$(ls -1dt librelane/runs/RUN_* | head -n 1)
    echo "== $run/flow.log"
    grep -aE 'errors clear|violations found|Flow complete' "$run/flow.log" | tail -n 16
    echo "== $run/final/metrics.json"
    python3 - "$run/final/metrics.json" <<'PY'
import json, sys
m = json.load(open(sys.argv[1]))
for k in ("timing__setup__ws", "timing__hold__ws", "timing__clock__fmax", "magic__drc_error__count",
          "klayout__drc_error__count", "route__drc_errors", "design__lvs_error__count",
          "design__xor_difference__count", "antenna__violating__nets", "design__die__area",
          "design__instance__count__stdcell", "design__instance__area__stdcell"):
    print(f"{k:36s} {m[k]}")
PY
    ls -l librelane/gds/maf_history.gds
    ;;
*)
    echo "Pemakaian: $0 sim|fpga|asic" >&2; exit 2 ;;
esac
