// ============================================================================
// File: tb_prenorm_unit.v
// Description: Comprehensive Testbench for Pre-Normalization Unit
//              Tests max value extraction and numerical stability
// Author: MBS Implementation Team
// Date: 2025
// ============================================================================

`timescale 1ns/1ps
`include "defines.v"

module tb_prenorm_unit;

    // ========================================================================
    // Testbench Signals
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
    
    wire [`INPUT_WIDTH-1:0] max_value;
    wire overflow_flag;
    wire underflow_flag;
    
    // Test counters
    reg [31:0] test_num = 0;
    reg [31:0] pass_num = 0;
    reg [31:0] fail_num = 0;
    
    integer i, j;
    
    // Connect registers to input vector
    generate
        genvar g_i;
        for (g_i = 0; g_i < `NUM_ELEMENTS; g_i = g_i + 1) begin : gen_data_in
            assign data_in[g_i] = data_in_reg[g_i];
        end
    endgenerate
    
    // ========================================================================
    // Unit Under Test Instantiation
    // ========================================================================
    
    prenorm_unit #(
        .WIDTH(`INPUT_WIDTH),
        .NUM_ELEM(`NUM_ELEMENTS),
        .LOG_NUM(`LOG_NUM_ELEM)
    ) u_prenorm (
        .clk(clk),
        .rst_n(rst_n),
        .data_in(data_in),
        .valid_in(valid_in),
        .ready_in(ready_in),
        .data_out(data_out),
        .valid_out(valid_out),
        .ready_out(ready_out),
        .max_value(max_value),
        .overflow_flag(overflow_flag),
        .underflow_flag(underflow_flag)
    );
    
    // ========================================================================
    // Clock Generation
    // ========================================================================
    
    initial begin
        clk = 1'b0;
        forever #(`CLOCK_PERIOD/2) clk = ~clk;
    end
    
    // ========================================================================
    // Test: Basic Functionality
    // ========================================================================
    
    task test_basic_functionality;
    begin
        test_num = test_num + 1;
        $display("\n[TEST %d] Basic Functionality - Max Value Detection", test_num);
        
        // Reset circuit
        rst_n = 1'b0;
        valid_in = 1'b0;
        ready_out = 1'b0;
        #(`CLOCK_PERIOD * 5);
        rst_n = 1'b1;
        #(`CLOCK_PERIOD);
        
        // Prepare test vectors
        data_in_reg[0] = 32'h3f000000;  // 0.5
        data_in_reg[1] = 32'h40000000;  // 2.0
        data_in_reg[2] = 32'h40400000;  // 3.0 (MAX)
        data_in_reg[3] = 32'h40000000;  // 2.0
        for (i = 4; i < `NUM_ELEMENTS; i = i + 1) begin
            data_in_reg[i] = 32'h00000000;  // 0
        end
        
        // Send input
        ready_out = 1'b1;
        valid_in = 1'b1;
        #(`CLOCK_PERIOD);
        valid_in = 1'b0;
        
        // Wait for output
        wait(valid_out) @(posedge clk);
        
        // Verify max value
        if (max_value == data_in_reg[2]) begin
            $display("[PASS] Correct maximum detected: %h", max_value);
            pass_num = pass_num + 1;
        end else begin
            $display("[FAIL] Wrong maximum: got %h, expected %h", max_value, data_in_reg[2]);
            fail_num = fail_num + 1;
        end
        
        #(`CLOCK_PERIOD);
    end
    endtask
    
    // ========================================================================
    // Test: Numerical Stability with Large Negative Values
    // ========================================================================
    
    task test_large_negative_values;
    begin
        test_num = test_num + 1;
        $display("\n[TEST %d] Numerical Stability - Large Negative Values", test_num);
        
        rst_n = 1'b0;
        valid_in = 1'b0;
        ready_out = 1'b0;
        #(`CLOCK_PERIOD * 5);
        rst_n = 1'b1;
        #(`CLOCK_PERIOD);
        
        // Prepare test vectors with large negative values
        for (i = 0; i < `NUM_ELEMENTS; i = i + 1) begin
            data_in_reg[i] = 32'hc0800000 - (i * 32'h00100000);  // -4.0, -4.0625, ...
        end
        
        ready_out = 1'b1;
        valid_in = 1'b1;
        #(`CLOCK_PERIOD);
        valid_in = 1'b0;
        
        wait(valid_out) @(posedge clk);
        
        // Check that max is found correctly
        if (max_value == data_in_reg[0]) begin
            $display("[PASS] Correct max with negative values: %h", max_value);
            pass_num = pass_num + 1;
        end else begin
            $display("[FAIL] Wrong max with negatives: got %h, expected %h", max_value, data_in_reg[0]);
            fail_num = fail_num + 1;
        end
        
        #(`CLOCK_PERIOD);
    end
    endtask
    
    // ========================================================================
    // Test: All Elements Equal
    // ========================================================================
    
    task test_all_equal;
    begin
        test_num = test_num + 1;
        $display("\n[TEST %d] All Elements Equal", test_num);
        
        rst_n = 1'b0;
        valid_in = 1'b0;
        ready_out = 1'b0;
        #(`CLOCK_PERIOD * 5);
        rst_n = 1'b1;
        #(`CLOCK_PERIOD);
        
        // All inputs the same
        for (i = 0; i < `NUM_ELEMENTS; i = i + 1) begin
            data_in_reg[i] = 32'h3f800000;  // 1.0
        end
        
        ready_out = 1'b1;
        valid_in = 1'b1;
        #(`CLOCK_PERIOD);
        valid_in = 1'b0;
        
        wait(valid_out) @(posedge clk);
        
        // All outputs should be zero (subtraction from max gives 0)
        reg all_zero = 1'b1;
        for (i = 0; i < `NUM_ELEMENTS; i = i + 1) begin
            if (data_out[i] != 32'h00000000) begin
                all_zero = 1'b0;
            end
        end
        
        if (all_zero && max_value == 32'h3f800000) begin
            $display("[PASS] All elements equal handled correctly");
            pass_num = pass_num + 1;
        end else begin
            $display("[FAIL] Incorrect handling of equal elements");
            fail_num = fail_num + 1;
        end
        
        #(`CLOCK_PERIOD);
    end
    endtask
    
    // ========================================================================
    // Test: Mixed Positive and Negative
    // ========================================================================
    
    task test_mixed_values;
    begin
        test_num = test_num + 1;
        $display("\n[TEST %d] Mixed Positive and Negative Values", test_num);
        
        rst_n = 1'b0;
        valid_in = 1'b0;
        ready_out = 1'b0;
        #(`CLOCK_PERIOD * 5);
        rst_n = 1'b1;
        #(`CLOCK_PERIOD);
        
        // Mixed values
        data_in_reg[0] = 32'hbf800000;   // -1.0
        data_in_reg[1] = 32'h3f800000;   // 1.0
        data_in_reg[2] = 32'hc0000000;   // -2.0
        data_in_reg[3] = 32'h40000000;   // 2.0 (MAX)
        for (i = 4; i < `NUM_ELEMENTS; i = i + 1) begin
            data_in_reg[i] = 32'h00000000;
        end
        
        ready_out = 1'b1;
        valid_in = 1'b1;
        #(`CLOCK_PERIOD);
        valid_in = 1'b0;
        
        wait(valid_out) @(posedge clk);
        
        if (max_value == data_in_reg[3]) begin
            $display("[PASS] Mixed values: correct maximum detected");
            pass_num = pass_num + 1;
        end else begin
            $display("[FAIL] Mixed values: wrong maximum");
            fail_num = fail_num + 1;
        end
        
        #(`CLOCK_PERIOD);
    end
    endtask
    
    // ========================================================================
    // Test: Flow Control (Back-Pressure)
    // ========================================================================
    
    task test_flow_control;
    begin
        test_num = test_num + 1;
        $display("\n[TEST %d] Flow Control with Back-Pressure", test_num);
        
        rst_n = 1'b0;
        valid_in = 1'b0;
        ready_out = 1'b0;
        #(`CLOCK_PERIOD * 5);
        rst_n = 1'b1;
        #(`CLOCK_PERIOD);
        
        // Initialize data
        for (i = 0; i < `NUM_ELEMENTS; i = i + 1) begin
            data_in_reg[i] = 32'h00000000 + (i * 32'h00100000);
        end
        
        // Send input without ready signal
        ready_out = 1'b0;
        valid_in = 1'b1;
        #(`CLOCK_PERIOD * 3);
        
        // Now assert ready
        ready_out = 1'b1;
        #(`CLOCK_PERIOD);
        valid_in = 1'b0;
        
        // Should eventually get output
        fork
            begin
                wait(valid_out) @(posedge clk);
                $display("[PASS] Output appeared after ready signal");
                pass_num = pass_num + 1;
            end
            begin
                #(`CLOCK_PERIOD * 20);
                $display("[FAIL] Timeout waiting for output");
                fail_num = fail_num + 1;
            end
        join_any
        
        #(`CLOCK_PERIOD);
    end
    endtask
    
    // ========================================================================
    // Test: Very Small Values
    // ========================================================================
    
    task test_small_values;
    begin
        test_num = test_num + 1;
        $display("\n[TEST %d] Very Small Values (Underflow Testing)", test_num);
        
        rst_n = 1'b0;
        valid_in = 1'b0;
        ready_out = 1'b0;
        #(`CLOCK_PERIOD * 5);
        rst_n = 1'b1;
        #(`CLOCK_PERIOD);
        
        // Very small values
        for (i = 0; i < `NUM_ELEMENTS; i = i + 1) begin
            data_in_reg[i] = 32'h00100000 + (i * 32'h00010000);
        end
        
        ready_out = 1'b1;
        valid_in = 1'b1;
        #(`CLOCK_PERIOD);
        valid_in = 1'b0;
        
        wait(valid_out) @(posedge clk);
        
        // Verify the operation completed
        if (max_value == data_in_reg[`NUM_ELEMENTS-1]) begin
            $display("[PASS] Small values handled correctly");
            pass_num = pass_num + 1;
        end else begin
            $display("[FAIL] Small values handling failed");
            fail_num = fail_num + 1;
        end
        
        #(`CLOCK_PERIOD);
    end
    endtask
    
    // ========================================================================
    // Main Test Execution
    // ========================================================================
    
    initial begin
        $display("========================================");
        $display("  TESTBENCH: Pre-Normalization Unit");
        $display("========================================\n");
        
        ready_out = 1'b0;
        valid_in = 1'b0;
        
        // Run all tests
        test_basic_functionality;
        test_large_negative_values;
        test_all_equal;
        test_mixed_values;
        test_flow_control;
        test_small_values;
        
        // Print summary
        $display("\n========================================");
        $display("TEST SUMMARY");
        $display("========================================");
        $display("Total Tests: %d", test_num);
        $display("Passed: %d", pass_num);
        $display("Failed: %d", fail_num);
        $display("Pass Rate: %.1f%%", (pass_num * 100.0) / test_num);
        $display("========================================\n");
        
        $finish;
    end

endmodule

// ============================================================================
// End of tb_prenorm_unit.v
// ============================================================================
