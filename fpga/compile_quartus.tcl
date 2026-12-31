# Quartus Prime full compilation, TimeQuest STA, and Power Analyzer flow script
# Run with: quartus_sh -t compile_quartus.tcl
package require ::quartus::flow

project_open maf_history_fpga
execute_flow -compile
execute_module -tool pow
project_close
