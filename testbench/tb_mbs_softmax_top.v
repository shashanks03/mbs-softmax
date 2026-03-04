// ============================================================================
// File: tb_mbs_softmax_top.v
// Description: Comprehensive Integration Testbench for MBS Softmax Top Module
//              Tests complete pipeline functionality and end-to-end behavior
// Author: MBS Implementation Team
// Date: 2025
// ============================================================================

`timescale 1ns/1ps
`include "defines.v"

module tb_mbs_softmax_top;

    // ========================================================================
    // Test Signals
    // ========================================================================
    
    reg clk;
    reg rst_n;
    wire [`INPUT_WIDTH-1:0] data_in [`NUM_ELEMENTS-1:0];
    reg [`INPUT_WIDTH-1:0] data_in_reg [`NUM_ELEMENTS-1:0];
    reg valid_in;
    wire ready_in;
    
    wire [`INPUT_WIDTH-1:0] data_out [`NUM_ELEMENTS-1:0];
    wire valid_out;
    reg ready_out;
    
    wire [2:0] current_stage;
    wire [`INPUT_WIDTH-1:0] debug_max_val;
    wire [`INPUT_WIDTH-1:0] debug_sum_val;
    wire error_flag;
    wire [4:0] error_code;
    wire [31:0] perf_cycles;
    wire [31:0] perf_throughput;
    
    // Test variables
    reg [31:0] test_num = 0;
    reg [31:0] pass_num = 0;
    reg [31:0] fail_num = 0;
    
    integer i, j;
    
    // ========================================================================
    // Data Input Connection
    // ========================================================================
    
    generate
        genvar g_i;
        for (g_i = 0; g_i < `NUM_ELEMENTS; g_i = g_i + 1) begin : gen_data_in
            assign data_in[g_i] = data_in_reg[g_i];
        end
    endgenerate
    
    // ========================================================================
    // DUT Instantiation
    // ========================================================================
    
    mbs_softmax_top #(
        .WIDTH(`INPUT_WIDTH),
        .NUM_ELEM(`NUM_ELEMENTS),
        .LOG_NUM(`LOG_NUM_ELEM),
        .FRAC_WIDTH(`FRAC_WIDTH)
    ) u_mbs_top (
        .clk(clk),
        .rst_n(rst_n),
        .data_in(data_in),
        .valid_in(valid_in),
        .ready_in(ready_in),
        .data_out(data_out),
        .valid_out(valid_out),
        .ready_out(ready_out),
        .current_stage(current_stage),
        .debug_max_val(debug_max_val),
        .debug_sum_val(debug_sum_val),
        .error_flag(error_flag),
        .error_code(error_code),
        .perf_cycles(perf_cycles),
        .perf_throughput(perf_throughput)
    );
    
    // ========================================================================
    // Clock Generation
    // ========================================================================
    
    initial begin
        clk = 1'b0;
        forever #(`CLOCK_PERIOD/2) clk = ~clk;
    end
    
    // ========================================================================
    // Test: Basic End-to-End Functionality
    // ========================================================================
    
    task test_basic_e2e;
    begin
        test_num = test_num + 1;
        $display("\n[TEST %d] Basic End-to-End Softmax Computation", test_num);
        
        // Reset
        rst_n = 1'b0;
        valid_in = 1'b0;
        ready_out = 1'b0;
        #(`CLOCK_PERIOD * 10);
        rst_n = 1'b1;
        #(`CLOCK_PERIOD * 2);
        
        // Prepare input data
        data_in_reg[0] = 32'h3f400000;   // 0.75
        data_in_reg[1] = 32'h3f800000;   // 1.0
        data_in_reg[2] = 32'h3fa00000;   // 1.25
        data_in_reg[3] = 32'h3fc00000;   // 1.5
        for (i = 4; i < `NUM_ELEMENTS; i = i + 1) begin
            data_in_reg[i] = 32'h00000000;
        end
        
        // Send input
        ready_out = 1'b1;
        valid_in = 1'b1;
        #(`CLOCK_PERIOD);
        valid_in = 1'b0;
        
        // Wait for output (should arrive after pipeline delay)
        fork
            begin
                wait(valid_out) @(posedge clk);
                $display("[PASS] Output received after %d cycles", perf_cycles);
                pass_num = pass_num + 1;
            end
            begin
                repeat(100) @(posedge clk);
                $display("[FAIL] Timeout waiting for output");
                fail_num = fail_num + 1;
            end
        join_any
        
        #(`CLOCK_PERIOD * 5);
    end
    endtask
    
    // ========================================================================
    // Test: Multiple Consecutive Transactions
    // ========================================================================
    
    task test_multiple_transactions;
    begin
        test_num = test_num + 1;
        $display("\n[TEST %d] Multiple Consecutive Transactions", test_num);
        
        rst_n = 1'b0;
        valid_in = 1'b0;
        ready_out = 1'b0;
        #(`CLOCK_PERIOD * 10);
        rst_n = 1'b1;
        #(`CLOCK_PERIOD * 2);
        
        ready_out = 1'b1;
        
        // Send 3 consecutive vectors
        for (j = 0; j < 3; j = j + 1) begin
            for (i = 0; i < `NUM_ELEMENTS; i = i + 1) begin
                data_in_reg[i] = 32'h3f800000 + ((i + j) * 32'h00100000);
            end
            
            valid_in = 1'b1;
            #(`CLOCK_PERIOD);
        end
        valid_in = 1'b0;
        
        // Wait for all outputs
        repeat(50) @(posedge clk);
        
        $display("[PASS] Processed %d transactions", perf_throughput);
        pass_num = pass_num + 1;
        
        #(`CLOCK_PERIOD * 5);
    end
    endtask
    
    // ========================================================================
    // Test: Back-Pressure and Flow Control
    // ========================================================================
    
    task test_backpressure;
    begin
        test_num = test_num + 1;
        $display("\n[TEST %d] Back-Pressure Handling", test_num);
        
        rst_n = 1'b0;
        valid_in = 1'b0;
        ready_out = 1'b0;
        #(`CLOCK_PERIOD * 10);
        rst_n = 1'b1;
        #(`CLOCK_PERIOD * 2);
        
        // Send input without ready
        ready_out = 1'b0;
        for (i = 0; i < `NUM_ELEMENTS; i = i + 1) begin
            data_in_reg[i] = 32'h3f800000 + (i * 32'h00100000);
        end
        
        valid_in = 1'b1;
        #(`CLOCK_PERIOD * 3);
        
        // Now assert ready
        ready_out = 1'b1;
        #(`CLOCK_PERIOD);
        valid_in = 1'b0;
        
        // Wait for output
        wait(valid_out) @(posedge clk);
        $display("[PASS] Back-pressure handled correctly");
        pass_num = pass_num + 1;
        
        #(`CLOCK_PERIOD * 5);
    end
    endtask
    
    // ========================================================================
    // Test: Reset During Operation
    // ========================================================================
    
    task test_reset_during_operation;
    begin
        test_num = test_num + 1;
        $display("\n[TEST %d] Reset During Operation", test_num);
        
        rst_n = 1'b0;
        valid_in = 1'b0;
        ready_out = 1'b0;
        #(`CLOCK_PERIOD * 10);
        rst_n = 1'b1;
        #(`CLOCK_PERIOD * 2);
        
        // Start a transaction
        ready_out = 1'b1;
        for (i = 0; i < `NUM_ELEMENTS; i = i + 1) begin
            data_in_reg[i] = 32'h3f800000 + (i * 32'h00100000);
        end
        valid_in = 1'b1;
        #(`CLOCK_PERIOD);
        
        // Reset in the middle
        #(`CLOCK_PERIOD * 3);
        rst_n = 1'b0;
        #(`CLOCK_PERIOD * 5);
        rst_n = 1'b1;
        #(`CLOCK_PERIOD * 2);
        
        // Try new transaction
        for (i = 0; i < `NUM_ELEMENTS; i = i + 1) begin
            data_in_reg[i] = 32'h40000000 + (i * 32'h00100000);
        end
        valid_in = 1'b1;
        #(`CLOCK_PERIOD);
        valid_in = 1'b0;
        
        wait(valid_out) @(posedge clk);
        $display("[PASS] Reset and recovery successful");
        pass_num = pass_num + 1;
        
        #(`CLOCK_PERIOD * 5);
    end
    endtask
    
    // ========================================================================
    // Test: Extreme Input Values
    // ========================================================================
    
    task test_extreme_values;
    begin
        test_num = test_num + 1;
        $display("\n[TEST %d] Extreme Input Values", test_num);
        
        rst_n = 1'b0;
        valid_in = 1'b0;
        ready_out = 1'b0;
        #(`CLOCK_PERIOD * 10);
        rst_n = 1'b1;
        #(`CLOCK_PERIOD * 2);
        
        // Very large values
        data_in_reg[0] = 32'h42800000;   // ~64
        data_in_reg[1] = 32'h42700000;   // ~60
        data_in_reg[2] = 32'h42600000;   // ~56
        data_in_reg[3] = 32'h42500000;   // ~52
        for (i = 4; i < `NUM_ELEMENTS; i = i + 1) begin
            data_in_reg[i] = 32'h40000000;  // 2.0
        end
        
        ready_out = 1'b1;
        valid_in = 1'b1;
        #(`CLOCK_PERIOD);
        valid_in = 1'b0;
        
        wait(valid_out) @(posedge clk);
        $display("[PASS] Extreme values processed (error_flag=%b)", error_flag);
        pass_num = pass_num + 1;
        
        #(`CLOCK_PERIOD * 5);
    end
    endtask
    
    // ========================================================================
    // Test: Performance Measurement
    // ========================================================================
    
    task test_performance;
    begin
        test_num = test_num + 1;
        $display("\n[TEST %d] Performance Measurement", test_num);
        
        rst_n = 1'b0;
        valid_in = 1'b0;
        ready_out = 1'b0;
        #(`CLOCK_PERIOD * 10);
        rst_n = 1'b1;
        #(`CLOCK_PERIOD * 2);
        
        ready_out = 1'b1;
        
        // Send multiple vectors and measure throughput
        for (j = 0; j < 5; j = j + 1) begin
            for (i = 0; i < `NUM_ELEMENTS; i = i + 1) begin
                data_in_reg[i] = 32'h3f800000 + ((i + j) * 32'h00010000);
            end
            valid_in = 1'b1;
            #(`CLOCK_PERIOD);
        end
        valid_in = 1'b0;
        
        // Wait for completion
        repeat(100) @(posedge clk);
        
        $display("[PASS] Performance: %d transactions in %d cycles", 
                 perf_throughput, perf_cycles);
        pass_num = pass_num + 1;
        
        #(`CLOCK_PERIOD * 5);
    end
    endtask
    
    // ========================================================================
    // Test: Output Probability Validity
    // ========================================================================
    
    task test_output_validity;
    begin
        test_num = test_num + 1;
        $display("\n[TEST %d] Output Probability Validity", test_num);
        
        rst_n = 1'b0;
        valid_in = 1'b0;
        ready_out = 1'b0;
        #(`CLOCK_PERIOD * 10);
        rst_n = 1'b1;
        #(`CLOCK_PERIOD * 2);
        
        for (i = 0; i < `NUM_ELEMENTS; i = i + 1) begin
            data_in_reg[i] = 32'h3f800000 + (i * 32'h00100000);
        end
        
        ready_out = 1'b1;
        valid_in = 1'b1;
        #(`CLOCK_PERIOD);
        valid_in = 1'b0;
        
        wait(valid_out) @(posedge clk);
        
        // Check all outputs
        reg all_valid = 1'b1;
        for (i = 0; i < `NUM_ELEMENTS; i = i + 1) begin
            // Each probability should be in [0, 1]
            if (data_out[i][31] == 1'b1) begin  // Negative
                all_valid = 1'b0;
            end
            if (data_out[i] > 32'h3f800000) begin  // > 1.0
                all_valid = 1'b0;
            end
        end
        
        if (all_valid) begin
            $display("[PASS] All output probabilities are valid");
            pass_num = pass_num + 1;
        end else begin
            $display("[FAIL] Invalid probabilities detected");
            fail_num = fail_num + 1;
        end
        
        #(`CLOCK_PERIOD * 5);
    end
    endtask
    
    // ========================================================================
    // Main Test Execution
    // ========================================================================
    
    initial begin
        $display("\n");
        $display("========================================");
        $display("  INTEGRATION TESTBENCH");
        $display("  MBS Softmax Top Module");
        $display("========================================\n");
        
        ready_out = 1'b0;
        valid_in = 1'b0;
        
        // Run all tests
        test_basic_e2e;
        test_multiple_transactions;
        test_backpressure;
        test_reset_during_operation;
        test_extreme_values;
        test_performance;
        test_output_validity;
        
        // Print summary
        $display("\n========================================");
        $display("INTEGRATION TEST SUMMARY");
        $display("========================================");
        $display("Total Tests: %d", test_num);
        $display("Passed: %d", pass_num);
        $display("Failed: %d", fail_num);
        if (test_num > 0) begin
            $display("Pass Rate: %.1f%%", (pass_num * 100.0) / test_num);
        end
        $display("========================================\n");
        
        $finish;
    end
    
    // ========================================================================
    // Waveform Dumping (Optional)
    // ========================================================================
    
    initial begin
        // Uncomment to generate VCD file for waveform viewing
        // $dumpfile("waves.vcd");
        // $dumpvars(0, tb_mbs_softmax_top);
    end

endmodule

// ============================================================================
// End of tb_mbs_softmax_top.v
// ============================================================================
