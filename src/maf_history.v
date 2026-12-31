`timescale 1ns/1ps

// =============================================================================
// Module      : maf_history
// Standard    : IEEE 1364-2001 (Synthesizable Verilog-2001)
// Project     : Moving Average Filter — Individual Assignment
// Student     : Ilma Maula (NIM 101032400169, Class TK-48-05)
// University  : Telkom University — Aplikasi Sistem Digital
// Focus       : Four-Stage 8-bit Sample History Shift Register
// Description : Standalone, vendor-free synthesizable Verilog-2001 extraction
//               of the 4-tap 8-bit sample history shift register from
//               moving_average_core.sv. Maintains the four most recent
//               unsigned 8-bit sensor samples in hist[0..3]:
//                 - hist[0] : Most recent sample      (group history[7:0])
//                 - hist[1] : Previous sample         (group history[15:8])
//                 - hist[2] : Second previous sample  (group history[23:16])
//                 - hist[3] : Oldest sample           (group history[31:24])
//
// Timing & Control Semantics:
//   - Synchronous active-low reset (rst_n == 1'b0) clears all four 8-bit
//     registers to 8'd0 on posedge clk with highest priority.
//   - During IDLE, SUB_OLD, and OUTPUT (do_add == 1'b0), all four registers
//     retain their contents so oldest_sample (= hist[3]) remains stable before
//     and during the SUB_OLD subtraction in maf_arithmetic.
//   - During ADD_NEW (do_add == 1'b1), on posedge clk the shift chain
//     advances: new_sample -> hist[0] -> hist[1] -> hist[2] -> hist[3].
//   - Contains no FSM, accumulator, or averaging logic.
// =============================================================================
module maf_history (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       do_add,
    input  wire [7:0] new_sample,
    output wire [7:0] oldest_sample
);
    reg [7:0] hist [0:3];

    // Continuously expose the oldest sample for subtraction prior to shifting.
    assign oldest_sample = hist[3];

    // Synchronous four-stage shift register with active-low synchronous reset.
    always @(posedge clk) begin
        if (!rst_n) begin
            hist[0] <= 8'd0;
            hist[1] <= 8'd0;
            hist[2] <= 8'd0;
            hist[3] <= 8'd0;
        end else if (do_add) begin
            hist[0] <= new_sample;
            hist[1] <= hist[0];
            hist[2] <= hist[1];
            hist[3] <= hist[2];
        end
    end
endmodule
