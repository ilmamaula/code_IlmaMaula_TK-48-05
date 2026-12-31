`timescale 1ns/1ps

// Pure Verilog-2001 port-level verification of fpga_top + unmodified maf_history.v
module tb_fpga_top;
    reg        CLOCK_25;
    reg        KEY0_RST_N;
    reg        do_add;
    reg  [7:0] new_sample;
    wire [7:0] oldest_sample;
    integer    checks;

    fpga_top dut (
        .CLOCK_25      (CLOCK_25),
        .KEY0_RST_N    (KEY0_RST_N),
        .do_add        (do_add),
        .new_sample    (new_sample),
        .oldest_sample (oldest_sample)
    );

    initial CLOCK_25 = 1'b0;
    always #20 CLOCK_25 = ~CLOCK_25;

    task check_oldest;
        input integer expected;
        begin
            if (oldest_sample !== expected[7:0]) begin
                $display("FAIL at %0d: expected oldest_sample=%0d, got %0d", $time, expected, oldest_sample);
                $finish;
            end
            checks = checks + 1;
        end
    endtask

    task tick;
        input integer expected;
        begin
            @(posedge CLOCK_25);
            #1;
            check_oldest(expected);
        end
    endtask

    initial begin
        KEY0_RST_N = 1'b1;
        do_add     = 1'b0;
        new_sample = 8'd0;
        checks     = 0;

        #5 KEY0_RST_N = 1'b0;
        tick(0);
        @(negedge CLOCK_25);
        KEY0_RST_N = 1'b1;
        do_add     = 1'b1;
        new_sample = 8'd4;
        // Two synchronizer edges before sys_rst_n releases to 1
        tick(0);
        tick(0);

        // Shift in [4, 8, 12, 16, 20]
        tick(0);
        @(negedge CLOCK_25); new_sample = 8'd8;
        tick(0);
        @(negedge CLOCK_25); new_sample = 8'd12;
        tick(0);
        @(negedge CLOCK_25); new_sample = 8'd16;
        tick(4);
        @(negedge CLOCK_25); new_sample = 8'd20;
        tick(8);

        // Hold check (do_add = 0)
        @(negedge CLOCK_25); do_add = 1'b0; new_sample = 8'd255;
        tick(8);
        tick(8);
        $display("PASS: reset release, walkthrough [4,8,12,16,20], and hold verified");

        // Sub-cycle asynchronous reset pulse between two rising clock edges
        #4 KEY0_RST_N = 1'b0;
        #5 check_oldest(8);
        KEY0_RST_N = 1'b1;
        do_add     = 1'b1;
        new_sample = 8'd99;
        tick(0);
        tick(0);
        tick(0);
        @(negedge CLOCK_25); new_sample = 8'd1;
        tick(0);
        tick(0);
        tick(99);
        $display("PASS: short asynchronous reset captured, core clears synchronously");
        $display("PASS: fpga_top (Ilma Maula 101032400169), %0d checks at 25 MHz (Verilog-2001)", checks);
        $finish;
    end
endmodule
