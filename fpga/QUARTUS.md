# Quartus Prime 24.1std Compilation Guide — `maf_history_fpga`

**Student:** Ilma Maula (NIM `101032400169`, Class `TK-48-05`)  
**Standard:** IEEE 1364-2001 (Synthesizable Verilog-2001)  
**Target Device:** Intel/Altera Cyclone V `5CGXFC7D6F27C6`  
**Clock Constraint:** `CLOCK_25 = 25.00 MHz` (`40.000 ns` period, verified against group project)

## Included Files
- `../src/maf_history.v` — Unmodified portable Verilog-2001 4-stage 8-bit shift register core
- `fpga_top.v` — Verilog-2001 Cyclone V wrapper with 2-FF reset synchronizer (`rst_sync[1:0]`)
- `maf_history_fpga.qpf` / `maf_history_fpga.qsf` — Quartus Prime 24.1std project & settings (no fabricated pin locations)
- `maf_history.sdc` — Synopsys Design Constraints (`CLOCK_25 = 40.000 ns`, `KEY0_RST_N` false path, I/O delays)
- `compile_quartus.tcl` — Full CLI compilation (`execute_flow -compile` + `execute_module -tool pow`)

## Reproducible Compilation Command
```bash
cd fpga
bash run_quartus.sh
```
Compiled reports (`maf_history_fpga.flow.rpt`, `.map.summary`, `.fit.summary`, `.fit.rpt`, `.sta.summary`, `.sta.rpt`, `.pow.summary`, `.pow.rpt`, `.sof`) are saved in `fpga/reports/` and `results/fpga/`.
