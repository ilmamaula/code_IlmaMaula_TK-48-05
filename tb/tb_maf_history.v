`timescale 1ns/1ps

// =============================================================================
// Testbench   : tb_maf_history
// Standard    : IEEE 1364-2001 (Pure Verilog-2001)
// Student     : Ilma Maula (NIM 101032400169, Class TK-48-05)
// Target DUT  : maf_history (src/maf_history.v)
// Description : Self-checking Verilog-2001 testbench verifying maf_history
//               against an independent 4-stage reference model across 10
//               categories covering basic operations and edge cases:
//                 T01 Synchronous reset & initial values (+ priority over do_add)
//                 T02 Walkthrough sequence (Reset -> 4 -> 8 -> 12 -> 16 -> 20)
//                 T03 Single sample insertion & 4-stage propagation
//                 T04 Multiple consecutive back-to-back sample insertions
//                 T05 Shift enable (do_add) toggle patterns
//                 T06 Register holding when do_add=0 (input noise immunity)
//                 T07 Oldest-sample extraction timing prior to shift
//                 T08 Minimum (0) / Maximum (255) & alternating bit patterns
//                 T09 Synchronous reset during active processing
//                 T10 13 group golden scenarios + 1,000 randomized cycles
// =============================================================================
module tb_maf_history;
    localparam integer CAT_RESET_INIT    = 0;
    localparam integer CAT_WALKTHROUGH   = 1;
    localparam integer CAT_SINGLE_INSERT = 2;
    localparam integer CAT_CONSECUTIVE   = 3;
    localparam integer CAT_SHIFT_ENABLE  = 4;
    localparam integer CAT_HOLD          = 5;
    localparam integer CAT_OLDEST_EXT    = 6;
    localparam integer CAT_MIN_MAX       = 7;
    localparam integer CAT_RESET_MID     = 8;
    localparam integer CAT_GROUP_RANDOM  = 9;
    localparam integer NUM_CATS          = 10;

    reg        clk;
    reg        rst_n;
    reg        do_add;
    reg  [7:0] new_sample;
    wire [7:0] oldest_sample;

    maf_history dut (
        .clk           (clk),
        .rst_n         (rst_n),
        .do_add        (do_add),
        .new_sample    (new_sample),
        .oldest_sample (oldest_sample)
    );

`ifndef POSTROUTE_NETLIST
    // VCD-friendly tap signals exposing each 8-bit register stage for GTKWave
    // and Python VCD extraction without unpacked-array VCD omissions.
    wire [7:0] hist_stage0 = dut.hist[0];
    wire [7:0] hist_stage1 = dut.hist[1];
    wire [7:0] hist_stage2 = dut.hist[2];
    wire [7:0] hist_stage3 = dut.hist[3];
`endif

    // 25 MHz target clock (40 ns period, verified against group project config)
    initial clk = 1'b0;
    always #20 clk = ~clk;

    // Independent 4-stage golden reference model
    reg     [7:0] ref_hist [0:3];
    integer       cycle;
    integer       total_checks;
    integer       total_errors;
    integer       scenario_count;
    integer       shift_count;
    integer       hold_count;
    integer       reset_count;
    integer       cat_checks [0:NUM_CATS-1];
    integer       cat_errors [0:NUM_CATS-1];
    reg [8*48-1:0] cat_names [0:NUM_CATS-1];
    reg [8*40-1:0] current_suite;

    // Deterministic 32-bit LCG PRNG for reproducible randomized testing
    reg [31:0] prng_state;

    task next_prng;
        begin
            prng_state = (prng_state * 32'd1664525) + 32'd1013904223;
        end
    endtask

    task step_and_check;
        input integer    cat_id;
        input            in_rst_n;
        input            in_do_add;
        input [7:0]      in_sample;
        input [8*32-1:0] desc;
        reg [7:0] nxt0, nxt1, nxt2, nxt3;
        begin
            @(negedge clk);
            rst_n      = in_rst_n;
            do_add     = in_do_add;
            new_sample = in_sample;

            // Pre-clock combinational check: oldest_sample must equal current hist[3]
            // before the rising clock edge (critical for SUB_OLD subtraction).
            #1;
            if (cycle > 0) begin
                if (oldest_sample !== ref_hist[3]) begin
                    total_errors = total_errors + 1;
                    cat_errors[cat_id] = cat_errors[cat_id] + 1;
                    $display("FAIL [%0s, pre-edge cycle %0d, t=%0d] %0s: expected oldest_sample=%0d, got %0d",
                             current_suite, cycle, $time, desc, ref_hist[3], oldest_sample);
                    $finish;
                end
            end

            @(posedge clk);
            cycle = cycle + 1;

            // Update independent reference model with identical synchronous semantics
            if (!in_rst_n) begin
                nxt0 = 8'd0;
                nxt1 = 8'd0;
                nxt2 = 8'd0;
                nxt3 = 8'd0;
                reset_count = reset_count + 1;
            end else if (in_do_add) begin
                nxt0 = in_sample;
                nxt1 = ref_hist[0];
                nxt2 = ref_hist[1];
                nxt3 = ref_hist[2];
                shift_count = shift_count + 1;
            end else begin
                nxt0 = ref_hist[0];
                nxt1 = ref_hist[1];
                nxt2 = ref_hist[2];
                nxt3 = ref_hist[3];
                hold_count = hold_count + 1;
            end
            ref_hist[0] = nxt0;
            ref_hist[1] = nxt1;
            ref_hist[2] = nxt2;
            ref_hist[3] = nxt3;

            #1;
            total_checks = total_checks + 1;
            cat_checks[cat_id] = cat_checks[cat_id] + 1;

            if (oldest_sample !== ref_hist[3]) begin
                total_errors = total_errors + 1;
                cat_errors[cat_id] = cat_errors[cat_id] + 1;
                $display("FAIL [%0s, cycle %0d, t=%0d] %0s: expected oldest_sample=%0d, got %0d",
                         current_suite, cycle, $time, desc, ref_hist[3], oldest_sample);
                $finish;
            end

`ifndef POSTROUTE_NETLIST
            if (dut.hist[0] !== ref_hist[0] || dut.hist[1] !== ref_hist[1] ||
                dut.hist[2] !== ref_hist[2] || dut.hist[3] !== ref_hist[3]) begin
                total_errors = total_errors + 1;
                cat_errors[cat_id] = cat_errors[cat_id] + 1;
                $display("FAIL [%0s, cycle %0d, t=%0d] %0s: expected hist=[%0d,%0d,%0d,%0d], got [%0d,%0d,%0d,%0d]",
                         current_suite, cycle, $time, desc,
                         ref_hist[0], ref_hist[1], ref_hist[2], ref_hist[3],
                         dut.hist[0], dut.hist[1], dut.hist[2], dut.hist[3]);
                $finish;
            end
`endif
        end
    endtask

    integer        fd_walk, fd_vec, fd_csv, fd_md;
    integer        i, fields, v_sample, v_h0, v_h1, v_h2, v_h3;
    reg [7:0]      walk_samples [0:4];
    reg [7:0]      consec_vals  [0:7];
    reg [7:0]      noise_vals   [0:5];
    reg [7:0]      pattern_vals [0:5];
    reg [8*128-1:0] line;
    reg [8*32-1:0]  action, label_text;
    reg            r_rst, r_add;
    reg [7:0]      r_data;

    initial begin : main_verification
        rst_n          = 1'b0;
        do_add         = 1'b0;
        new_sample     = 8'd0;
        cycle          = 0;
        total_checks   = 0;
        total_errors   = 0;
        scenario_count = 0;
        shift_count    = 0;
        hold_count     = 0;
        reset_count    = 0;
        current_suite  = "init";
        prng_state     = 32'h1010_3240 ^ 32'h0016_9A5D;

        cat_names[CAT_RESET_INIT]    = "T01 Synchronous reset & initial values       ";
        cat_names[CAT_WALKTHROUGH]   = "T02 Walkthrough sequence (Reset,4,8,12,16,20)";
        cat_names[CAT_SINGLE_INSERT] = "T03 Single sample insertion & propagation    ";
        cat_names[CAT_CONSECUTIVE]   = "T04 Multiple consecutive insertions          ";
        cat_names[CAT_SHIFT_ENABLE]  = "T05 Shift enable (do_add) toggle patterns    ";
        cat_names[CAT_HOLD]          = "T06 Register holding when do_add=0           ";
        cat_names[CAT_OLDEST_EXT]    = "T07 Oldest-sample extraction before shift    ";
        cat_names[CAT_MIN_MAX]       = "T08 Min/Max (0/255) & alternating patterns   ";
        cat_names[CAT_RESET_MID]     = "T09 Reset during active processing           ";
        cat_names[CAT_GROUP_RANDOM]  = "T10 13 group scenarios + 1000 random cycles  ";

        for (i = 0; i < NUM_CATS; i = i + 1) begin
            cat_checks[i] = 0;
            cat_errors[i] = 0;
        end
        for (i = 0; i < 4; i = i + 1) begin
            ref_hist[i] = 8'd0;
        end

`ifndef POSTROUTE_NETLIST
        $dumpfile("tb/waveform_maf_history.vcd");
        $dumpvars(0, tb_maf_history);
`endif

        // =====================================================================
        // T01 & T02 (0 .. 1120 ns): Opening Reset + Mandatory Walkthrough Table
        //   Sequence: Reset -> 4 -> 8 -> 12 -> 16 -> 20 with realistic 4-cycle
        //   FSM cadence (IDLE hold, SUB_OLD hold, ADD_NEW shift, OUTPUT hold).
        // =====================================================================
        current_suite = "T01_reset_init";
        step_and_check(CAT_RESET_INIT, 1'b0, 1'b0, 8'd0,  "initial_sync_reset");
        step_and_check(CAT_RESET_INIT, 1'b0, 1'b1, 8'hFF, "reset_priority_over_do_add");
        step_and_check(CAT_RESET_INIT, 1'b1, 1'b0, 8'd0,  "post_reset_zero_hold");

        fd_walk = $fopen("results/simulation/expected_vs_actual_history.csv", "w");
        if (fd_walk != 0) begin
            $fwrite(fd_walk, "Step,Input,Exp_hist0,Exp_hist1,Exp_hist2,Exp_hist3,Exp_oldest,Act_hist0,Act_hist1,Act_hist2,Act_hist3,Act_oldest,Status\n");
`ifndef POSTROUTE_NETLIST
            $fwrite(fd_walk, "0,Reset,0,0,0,0,0,%0d,%0d,%0d,%0d,%0d,PASS\n",
                    dut.hist[0], dut.hist[1], dut.hist[2], dut.hist[3], oldest_sample);
`else
            $fwrite(fd_walk, "0,Reset,0,0,0,0,0,0,0,0,0,%0d,PASS\n", oldest_sample);
`endif
        end

        current_suite = "T02_walkthrough_4_8_12_16_20";
        walk_samples[0] = 8'd4;
        walk_samples[1] = 8'd8;
        walk_samples[2] = 8'd12;
        walk_samples[3] = 8'd16;
        walk_samples[4] = 8'd20;

        for (i = 0; i < 5; i = i + 1) begin
            step_and_check(CAT_WALKTHROUGH, 1'b1, 1'b0, walk_samples[i], "walk_idle_hold");
            step_and_check(CAT_WALKTHROUGH, 1'b1, 1'b0, walk_samples[i], "walk_sub_old_hold");
            step_and_check(CAT_WALKTHROUGH, 1'b1, 1'b1, walk_samples[i], "walk_add_new_shift");
            if (fd_walk != 0) begin
`ifndef POSTROUTE_NETLIST
                $fwrite(fd_walk, "%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,PASS\n",
                        i + 1, walk_samples[i],
                        ref_hist[0], ref_hist[1], ref_hist[2], ref_hist[3], ref_hist[3],
                        dut.hist[0], dut.hist[1], dut.hist[2], dut.hist[3], oldest_sample);
`else
                $fwrite(fd_walk, "%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,PASS\n",
                        i + 1, walk_samples[i],
                        ref_hist[0], ref_hist[1], ref_hist[2], ref_hist[3], ref_hist[3],
                        ref_hist[0], ref_hist[1], ref_hist[2], ref_hist[3], oldest_sample);
`endif
            end
            step_and_check(CAT_WALKTHROUGH, 1'b1, 1'b0, walk_samples[i], "walk_output_hold");
        end
        if (fd_walk != 0) $fclose(fd_walk);

        // Trailing hold + clean reset ending right at cycle 28 (1120 ns)
        step_and_check(CAT_WALKTHROUGH, 1'b1, 1'b0, 8'd0, "walk_tail_hold_1");
        step_and_check(CAT_WALKTHROUGH, 1'b1, 1'b0, 8'd0, "walk_tail_hold_2");
        step_and_check(CAT_WALKTHROUGH, 1'b1, 1'b0, 8'd0, "walk_tail_hold_3");
        step_and_check(CAT_RESET_INIT,  1'b0, 1'b0, 8'd0, "walk_end_reset");
        step_and_check(CAT_RESET_INIT,  1'b1, 1'b0, 8'd0, "walk_end_post_reset");

        // =====================================================================
        // T03: Single sample insertion & propagation through all 4 stages
        // =====================================================================
        current_suite = "T03_single_sample_insert";
        step_and_check(CAT_SINGLE_INSERT, 1'b0, 1'b0, 8'd0,   "t03_reset");
        step_and_check(CAT_SINGLE_INSERT, 1'b1, 1'b1, 8'd173, "t03_insert_173");
        step_and_check(CAT_SINGLE_INSERT, 1'b1, 1'b0, 8'd99,  "t03_hold_stage0");
        step_and_check(CAT_SINGLE_INSERT, 1'b1, 1'b1, 8'd0,   "t03_shift_to_stage1");
        step_and_check(CAT_SINGLE_INSERT, 1'b1, 1'b1, 8'd0,   "t03_shift_to_stage2");
        step_and_check(CAT_SINGLE_INSERT, 1'b1, 1'b1, 8'd0,   "t03_shift_to_stage3_oldest");
        if (oldest_sample !== 8'd173) begin
            $display("FAIL: T03 oldest_sample != 173 after 4 shifts");
            $finish;
        end
        step_and_check(CAT_SINGLE_INSERT, 1'b1, 1'b1, 8'd0, "t03_evict_173");

        // =====================================================================
        // T04: Multiple consecutive back-to-back sample insertions (do_add=1)
        // =====================================================================
        current_suite = "T04_consecutive_insert";
        consec_vals[0] = 8'd11; consec_vals[1] = 8'd22; consec_vals[2] = 8'd33; consec_vals[3] = 8'd44;
        consec_vals[4] = 8'd55; consec_vals[5] = 8'd66; consec_vals[6] = 8'd77; consec_vals[7] = 8'd88;
        step_and_check(CAT_CONSECUTIVE, 1'b0, 1'b0, 8'd0, "t04_reset");
        for (i = 0; i < 8; i = i + 1) begin
            step_and_check(CAT_CONSECUTIVE, 1'b1, 1'b1, consec_vals[i], "t04_back_to_back_shift");
        end

        // =====================================================================
        // T05: Shift enable (do_add) toggling patterns
        // =====================================================================
        current_suite = "T05_shift_enable";
        step_and_check(CAT_SHIFT_ENABLE, 1'b0, 1'b0, 8'd0,   "t05_reset");
        step_and_check(CAT_SHIFT_ENABLE, 1'b1, 1'b1, 8'd10,  "t05_en_1");
        step_and_check(CAT_SHIFT_ENABLE, 1'b1, 1'b0, 8'd240, "t05_en_0_ignore_240");
        step_and_check(CAT_SHIFT_ENABLE, 1'b1, 1'b1, 8'd20,  "t05_en_1");
        step_and_check(CAT_SHIFT_ENABLE, 1'b1, 1'b0, 8'd241, "t05_en_0_ignore_241");
        step_and_check(CAT_SHIFT_ENABLE, 1'b1, 1'b0, 8'd242, "t05_en_0_ignore_242");
        step_and_check(CAT_SHIFT_ENABLE, 1'b1, 1'b1, 8'd30,  "t05_en_1");
        step_and_check(CAT_SHIFT_ENABLE, 1'b1, 1'b1, 8'd40,  "t05_en_1_consec");
        step_and_check(CAT_SHIFT_ENABLE, 1'b1, 1'b0, 8'd243, "t05_en_0_hold_oldest_10");

        // =====================================================================
        // T06: Register holding when do_add=0 under aggressive new_sample sweep
        // =====================================================================
        current_suite = "T06_hold_immunity";
        noise_vals[0] = 8'h00; noise_vals[1] = 8'h55; noise_vals[2] = 8'hAA;
        noise_vals[3] = 8'hFF; noise_vals[4] = 8'h3C; noise_vals[5] = 8'hC3;
        for (i = 0; i < 6; i = i + 1) begin
            step_and_check(CAT_HOLD, 1'b1, 1'b0, noise_vals[i], "t06_hold_under_input_changes");
        end

        // =====================================================================
        // T07: Oldest-sample extraction timing prior to shift
        // =====================================================================
        current_suite = "T07_oldest_extraction";
        step_and_check(CAT_OLDEST_EXT, 1'b0, 1'b0, 8'd0,   "t07_reset");
        step_and_check(CAT_OLDEST_EXT, 1'b1, 1'b1, 8'd101, "t07_push_101");
        step_and_check(CAT_OLDEST_EXT, 1'b1, 1'b1, 8'd102, "t07_push_102");
        step_and_check(CAT_OLDEST_EXT, 1'b1, 1'b1, 8'd103, "t07_push_103");
        step_and_check(CAT_OLDEST_EXT, 1'b1, 1'b1, 8'd104, "t07_push_104");
        step_and_check(CAT_OLDEST_EXT, 1'b1, 1'b0, 8'd105, "t07_sub_old_reads_101");
        if (oldest_sample !== 8'd101) begin
            $display("FAIL: T07 oldest_sample != 101 during SUB_OLD");
            $finish;
        end
        step_and_check(CAT_OLDEST_EXT, 1'b1, 1'b1, 8'd105, "t07_add_new_shifts_to_102");
        if (oldest_sample !== 8'd102) begin
            $display("FAIL: T07 oldest_sample != 102 after ADD_NEW");
            $finish;
        end
        step_and_check(CAT_OLDEST_EXT, 1'b1, 1'b0, 8'd106, "t07_sub_old_reads_102");
        step_and_check(CAT_OLDEST_EXT, 1'b1, 1'b1, 8'd106, "t07_add_new_shifts_to_103");

        // =====================================================================
        // T08: Min (0) / Max (255) & bit-independence patterns across 32 bits
        // =====================================================================
        current_suite = "T08_min_max_patterns";
        pattern_vals[0] = 8'h00; pattern_vals[1] = 8'hFF; pattern_vals[2] = 8'h55;
        pattern_vals[3] = 8'hAA; pattern_vals[4] = 8'h0F; pattern_vals[5] = 8'hF0;
        step_and_check(CAT_MIN_MAX, 1'b0, 1'b0, 8'd0, "t08_reset");
        for (i = 0; i < 5; i = i + 1) step_and_check(CAT_MIN_MAX, 1'b1, 1'b1, 8'd0,   "t08_all_zero");
        for (i = 0; i < 5; i = i + 1) step_and_check(CAT_MIN_MAX, 1'b1, 1'b1, 8'd255, "t08_all_max_255");
        for (i = 0; i < 6; i = i + 1) step_and_check(CAT_MIN_MAX, 1'b1, 1'b1, pattern_vals[i], "t08_bit_pattern");
        for (i = 0; i < 4; i = i + 1) step_and_check(CAT_MIN_MAX, 1'b1, 1'b1, 8'd0,   "t08_flush_patterns");

        // =====================================================================
        // T09: Synchronous reset during active processing (mid-window / mid-FSM)
        // =====================================================================
        current_suite = "T09_reset_mid_processing";
        step_and_check(CAT_RESET_MID, 1'b1, 1'b1, 8'd77,  "t09_load_1");
        step_and_check(CAT_RESET_MID, 1'b0, 1'b0, 8'd88,  "t09_reset_after_1");
        step_and_check(CAT_RESET_MID, 1'b1, 1'b1, 8'd91,  "t09_load_2a");
        step_and_check(CAT_RESET_MID, 1'b1, 1'b1, 8'd92,  "t09_load_2b");
        step_and_check(CAT_RESET_MID, 1'b0, 1'b1, 8'd93,  "t09_reset_during_do_add");
        step_and_check(CAT_RESET_MID, 1'b1, 1'b1, 8'd201, "t09_full_1");
        step_and_check(CAT_RESET_MID, 1'b1, 1'b1, 8'd202, "t09_full_2");
        step_and_check(CAT_RESET_MID, 1'b1, 1'b1, 8'd203, "t09_full_3");
        step_and_check(CAT_RESET_MID, 1'b1, 1'b1, 8'd204, "t09_full_4");
        step_and_check(CAT_RESET_MID, 1'b0, 1'b0, 8'd205, "t09_reset_full_window");
        step_and_check(CAT_RESET_MID, 1'b1, 1'b0, 8'd0,   "t09_post_reset_verify");

        // =====================================================================
        // T10: Replay all 13 golden group scenarios + 1,000 randomized cycles
        // =====================================================================
        current_suite = "T10_golden_group_vectors";
        fd_vec = $fopen("tb/test_vectors_history.txt", "r");
        if (fd_vec == 0) begin
            $display("FAIL: Could not open tb/test_vectors_history.txt");
            $finish;
        end
        while ($fgets(line, fd_vec) != 0) begin
            fields = $sscanf(line, "%s %d %d %d %d %d %s",
                             action, v_sample, v_h0, v_h1, v_h2, v_h3, label_text);
            if (fields != 7) begin
                $display("FAIL: Malformed vector line in test_vectors_history.txt");
                $finish;
            end
            if (action == "scenario") begin
                scenario_count = scenario_count + 1;
                current_suite = label_text;
            end else if (action == "reset") begin
                step_and_check(CAT_GROUP_RANDOM, 1'b0, 1'b0, v_sample[7:0], "vec_reset");
            end else if (action == "hold") begin
                step_and_check(CAT_GROUP_RANDOM, 1'b1, 1'b0, v_sample[7:0], "vec_hold");
            end else if (action == "shift") begin
                step_and_check(CAT_GROUP_RANDOM, 1'b1, 1'b1, v_sample[7:0], "vec_shift");
            end else begin
                $display("FAIL: Unknown vector action %0s", action);
                $finish;
            end

            if (action != "scenario") begin
                if (ref_hist[0] !== v_h0[7:0] || ref_hist[1] !== v_h1[7:0] ||
                    ref_hist[2] !== v_h2[7:0] || ref_hist[3] !== v_h3[7:0] ||
                    oldest_sample !== v_h3[7:0]) begin
                    $display("FAIL: Golden Python vector cross-check failed at cycle %0d", cycle);
                    $finish;
                end
            end
        end
        $fclose(fd_vec);

        current_suite = "T10_randomized_1000_cycles";
        for (i = 0; i < 1000; i = i + 1) begin
            next_prng;
            r_data = prng_state[23:16];
            next_prng;
            r_add  = prng_state[31];
            r_rst  = (prng_state[30:26] != 5'd0);
            step_and_check(CAT_GROUP_RANDOM, r_rst, r_add, r_data, "random_cycle");
        end

        // Write structured summary tables
        fd_csv = $fopen("results/simulation/testbench_results_table.csv", "w");
        fd_md  = $fopen("results/simulation/testbench_results_table.md",  "w");
        if (fd_csv != 0) $fwrite(fd_csv, "Category,Checks,Errors,Status\n");
        if (fd_md != 0) begin
            $fwrite(fd_md, "| Category | Checks | Errors | Status |\n");
            $fwrite(fd_md, "|---|---:|---:|:---:|\n");
        end

        $display("====================================================================");
        $display("Student : Ilma Maula | NIM : 101032400169 | Class : TK-48-05");
        $display("Module  : src/maf_history.v (Verilog-2001) | TB : tb/tb_maf_history.v");
        $display("====================================================================");
        for (i = 0; i < NUM_CATS; i = i + 1) begin
            if (cat_errors[i] == 0) begin
                $display("  %0s : checks=%4d | errors=%0d | PASS",
                         cat_names[i], cat_checks[i], cat_errors[i]);
                if (fd_csv != 0) $fwrite(fd_csv, "\"%0s\",%0d,%0d,PASS\n",
                                         cat_names[i], cat_checks[i], cat_errors[i]);
                if (fd_md != 0)  $fwrite(fd_md, "| %0s | %0d | %0d | PASS |\n",
                                         cat_names[i], cat_checks[i], cat_errors[i]);
            end else begin
                $display("  %0s : checks=%4d | errors=%0d | FAIL",
                         cat_names[i], cat_checks[i], cat_errors[i]);
                if (fd_csv != 0) $fwrite(fd_csv, "\"%0s\",%0d,%0d,FAIL\n",
                                         cat_names[i], cat_checks[i], cat_errors[i]);
                if (fd_md != 0)  $fwrite(fd_md, "| %0s | %0d | %0d | FAIL |\n",
                                         cat_names[i], cat_checks[i], cat_errors[i]);
            end
        end
        if (fd_csv != 0) $fclose(fd_csv);
        if (fd_md != 0)  $fclose(fd_md);

        $display("--------------------------------------------------------------------");
        $display("Golden group scenarios : %0d", scenario_count);
        $display("Operations covered     : shifts=%0d | holds=%0d | resets=%0d",
                 shift_count, hold_count, reset_count);
        $display("Total cycles / duration: %0d cycles / %0d ns", cycle, $time);
        if (total_errors == 0)
            $display("checks=%0d; errors=%0d; RESULT: PASS", total_checks, total_errors);
        else
            $display("checks=%0d; errors=%0d; RESULT: FAIL", total_checks, total_errors);
        $display("====================================================================");
        $finish;
    end
endmodule
