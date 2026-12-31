# Makefile — maf_history (Ilma Maula — 101032400169, TK-48-05)
# Synthesizable Verilog-2001 (IEEE 1364-2001) RTL-to-GDSII, Quartus FPGA,
# post-route simulation, and evidence targets.

SHELL := /usr/bin/env bash
LOCAL_TOOLS := $(abspath ../.tools/ubuntu-noble-amd64/usr)
IVL_SUPPORT := $(LOCAL_TOOLS)/lib/x86_64-linux-gnu/ivl
LIBRELANE   := $(abspath ../.venv-librelane/bin/librelane)

ifeq ($(wildcard $(LOCAL_TOOLS)/bin/verilator_bin),)
  VERILATOR := verilator
  IVERILOG  := iverilog
  VVP       := vvp
  YOSYS     := yosys
  GTKWAVE   := gtkwave
else
  VERILATOR := VERILATOR_ROOT=$(LOCAL_TOOLS)/share/verilator $(LOCAL_TOOLS)/bin/verilator_bin
  IVERILOG  := $(LOCAL_TOOLS)/bin/iverilog -B $(IVL_SUPPORT)
  VVP       := $(LOCAL_TOOLS)/bin/vvp -M $(IVL_SUPPORT)
  YOSYS     := $(LOCAL_TOOLS)/bin/yosys
  GTKWAVE   := GDK_BACKEND=x11 GSETTINGS_SCHEMA_DIR=$(abspath tb/.gschemas) LD_LIBRARY_PATH=$(LOCAL_TOOLS)/lib/x86_64-linux-gnu$${LD_LIBRARY_PATH:+:$$LD_LIBRARY_PATH} $(LOCAL_TOOLS)/bin/gtkwave
endif

.PHONY: all lint sim synth wave fpga fpga-sim fpga-yosys asic postroute bukti-sim bukti-fpga bukti-asic

all: lint sim synth fpga

lint:
	@mkdir -p results/simulation
	@set -eo pipefail; { \
		$(VERILATOR) --version; \
		$(VERILATOR) --lint-only -Wall --language 1364-2001 src/maf_history.v; \
		printf 'PASS: Verilator Verilog-2001 lint (src/maf_history.v) — Ilma Maula (101032400169, TK-48-05)\n'; \
	} 2>&1 | tee tb/lint.log
	@cp -f tb/lint.log results/simulation/lint.log

sim:
	@mkdir -p results/simulation
	@python3 tb/golden_model_history.py
	@set -eo pipefail; work=$$(mktemp -d); trap 'rm -rf "$$work"' EXIT; { \
		$(IVERILOG) -g2001 -Wall -s tb_maf_history -o "$$work/tb_maf_history.out" src/maf_history.v tb/tb_maf_history.v; \
		$(VVP) "$$work/tb_maf_history.out"; \
	} 2>&1 | tee tb/simulation.log
	@cp -f tb/simulation.log results/simulation/simulation.log
	@cp -f tb/waveform_maf_history.vcd results/simulation/waveform_maf_history.vcd

synth:
	@mkdir -p results/simulation
	@set -eo pipefail; { \
		$(YOSYS) -V; \
		$(YOSYS) -Q -T -p "read_verilog src/maf_history.v; synth -top maf_history -noabc; check -assert; stat"; \
	} 2>&1 | tee tb/synthesis.log
	@cp -f tb/synthesis.log results/simulation/synthesis.log

wave:
	cp -f tb/waveform_maf_history.vcd tb/waveform_maf_history_Ilma_Maula_101032400169.vcd
	$(GTKWAVE) -S tb/capture_zoom.tcl tb/waveform_maf_history_Ilma_Maula_101032400169.vcd tb/maf_history_view.gtkw &

fpga-sim:
	@mkdir -p results/fpga
	@set -eo pipefail; work=$$(mktemp -d); trap 'rm -rf "$$work"' EXIT; \
	$(IVERILOG) -g2001 -Wall -s tb_fpga_top -o "$$work/wrapper" \
	    src/maf_history.v fpga/fpga_top.v tb/tb_fpga_top.v; \
	$(VVP) "$$work/wrapper" 2>&1 | tee results/fpga/wrapper_simulation.log

fpga: fpga-sim
	bash fpga/run_quartus.sh

fpga-yosys:
	bash scripts/run_docker_fpga_synth.sh

asic:
	bash librelane/run_librelane.sh

postroute:
	@set -eo pipefail; \
	latest_run=$$(ls -1dt librelane/runs/RUN_* | head -n 1); \
	work=$$(mktemp -d); trap 'rm -rf "$$work"' EXIT; \
	pdk=$$(python3 -c "import json; print(json.load(open('$$latest_run/resolved.json'))['PDK_ROOT'])"); \
	models="$${PDK_ROOT:-$$pdk}/sky130A/libs.ref/sky130_fd_sc_hd/verilog"; \
	mkdir -p "$$work/tb" "$$work/results/simulation"; \
	cp tb/test_vectors_history.txt "$$work/tb/"; \
	$(IVERILOG) -g2005 -DFUNCTIONAL -DUNIT_DELAY= -DPOSTROUTE_NETLIST -s tb_maf_history -o "$$work/postroute.out" \
	  "$$models/primitives.v" "$$models/sky130_fd_sc_hd.v" \
	  "$$latest_run/final/nl/maf_history.nl.v" tb/tb_maf_history.v; \
	{ echo "Functional simulation: $$latest_run/final/nl/maf_history.nl.v"; \
	  echo "SKY130 cell models: $$models (no SDF)"; \
	  (cd "$$work" && $(VVP) postroute.out); \
	} 2>&1 | tee results/asic/postroute_simulation.log; \
	cmp "$$work/results/simulation/testbench_results_table.csv" results/simulation/testbench_results_table.csv

# Tampilkan bukti di terminal (untuk screenshot)
bukti-sim:
	@bash scripts/tampilkan_bukti.sh sim

bukti-fpga:
	@bash scripts/tampilkan_bukti.sh fpga

bukti-asic:
	@bash scripts/tampilkan_bukti.sh asic
