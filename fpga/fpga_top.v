`timescale 1ns/1ps

// =============================================================================
// Module      : fpga_top
// Standard    : IEEE 1364-2001 (Synthesizable Verilog-2001)
// Project     : Moving Average Filter — Individual Assignment (FPGA Wrapper)
// Student     : Ilma Maula (NIM 101032400169, Class TK-48-05)
// Target FPGA : Intel/Altera Cyclone V 5CGXFC7D6F27C6
// Description : Board-ready FPGA wrapper instantiating the unmodified portable
//               Verilog-2001 core maf_history (src/maf_history.v) with a 2-FF
//               asynchronous-assert, synchronous-release reset synchronizer
//               driven by CLOCK_25 (25.00 MHz / 40.000 ns).
// =============================================================================
module fpga_top (
    input  wire       CLOCK_25,
    input  wire       KEY0_RST_N,
    input  wire       do_add,
    input  wire [7:0] new_sample,
    output wire [7:0] oldest_sample
);
    reg  [1:0] rst_sync;
    wire       sys_rst_n;

    // Two-stage reset synchronizer: async assert on KEY0_RST_N, sync release on CLOCK_25
    always @(posedge CLOCK_25 or negedge KEY0_RST_N) begin
        if (!KEY0_RST_N) begin
            rst_sync <= 2'b00;
        end else begin
            rst_sync <= {rst_sync[0], 1'b1};
        end
    end

    assign sys_rst_n = rst_sync[1];

    // Unmodified portable Verilog-2001 RTL core
    maf_history u_core (
        .clk           (CLOCK_25),
        .rst_n         (sys_rst_n),
        .do_add        (do_add),
        .new_sample    (new_sample),
        .oldest_sample (oldest_sample)
    );
endmodule
