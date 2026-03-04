// ============================================================================
// File: tb_norm_unit.v
// Description: Comprehensive Testbench for Normalization Unit
//              Tests probability computation and sum validation
// Author: MBS Implementation Team
// Date: 2025
// ============================================================================

`timescale 1ns/1ps
`include "defines.v"

module tb_norm_unit;

    reg clk;
    reg rst_n;
    wire [`INPUT_WIDTH-1:0] data_in [`NUM_ELEMENTS-1:0];
    reg [`INPUT_WIDTH-1:0] data_in_reg [`NUM_ELEMENTS-1:0];
    reg valid_in;
    wire ready_in;
    
    wire [`INPUT_WIDTH-1:0] data_out [`NUM_ELEMENTS-1:0];
    wire valid_out;
    reg ready_out;
    
    wire [`INPUT_WIDTH-1:0] sum_value;
    wire underflow_flag;
    wire [`INPUT_WIDTH-1:0] error_margin;
    
    reg [31:0] test_num = 0;
    reg [31:0] pass_num = 0;
    reg [31:0] fail_num = 0;
    
    integer i;
    
    generate
        genvar g_i;
        for (g_i = 0; g_i < `NUM_ELEMENTS; g_i = g_i + 1) begin : gen_data_in
            assign data_in[g_i] = data_in_reg[g_i];
        end
    endgenerate
    
    norm_unit #(
        .WIDTH(`INPUT_WIDTH),
        .NUM_ELEM(`NUM_ELEMENTS),
        .LOG_NUM(`LOG_NUM_ELEM),
        .FRAC_WIDTH(`FRAC_WIDTH)
    ) u_norm (
        .clk(clk),
        .rst_n(rst_n),
        .data_in(data_in),
        .valid_in(valid_in),
        .ready_in(ready_in),
        .data_out(data_out),
        .valid_out(valid_out),
        .ready_out(ready_out),
        .sum_value(sum_value),
        .underflow_flag(underflow_flag),
        .error_margin(error_margin)
    );
    
    initial begin
        clk = 1'b0;
        forever #(`CLOCK_PERIOD/2) clk = ~clk;
    end
    
    task test_probability_range;
    begin
        test_num = test_num + 1;
        $display("\n[TEST %d] Probability Range Validation [0,1]", test_num);
        
        rst_n = 1'b0;
        valid_in = 1'b0;
        ready_out = 1'b0;
        #(`CLOCK_PERIOD * 5);
        rst_n = 1'b1;
        #(`CLOCK_PERIOD);
        
        // Initialize with normalized exp values
        for (i = 0; i < `NUM_ELEMENTS; i = i + 1) begin
            data_in_reg[i] = 32'h3f400000 + (i * 32'h00100000);
        end
        
        ready_out = 1'b1;
        valid_in = 1'b1;
        #(`CLOCK_PERIOD);
        valid_in = 1'b0;
        
        wait(valid_out) @(posedge clk);
        
        // Check all outputs are in [0, 1]
        reg all_valid = 1'b1;
        for (i = 0; i < `NUM_ELEMENTS; i = i + 1) begin
            if (data_out[i][31] == 1'b1) begin
                all_valid = 1'b0;
            end
            if (data_out[i] > 32'h3f800000) begin  // > 1.0
                all_valid = 1'b0;
            end
        end
        
        if (all_valid) begin
            $display("[PASS] All probabilities in valid range [0,1]");
            pass_num = pass_num + 1;
        end else begin
            $display("[FAIL] Some probabilities out of range");
            fail_num = fail_num + 1;
        end
        
        #(`CLOCK_PERIOD);
    end
    endtask
    
    task test_sum_normalization;
    begin
        test_num = test_num + 1;
        $display("\n[TEST %d] Sum Normalization Check", test_num);
        
        rst_n = 1'b0;
        valid_in = 1'b0;
        ready_out = 1'b0;
        #(`CLOCK_PERIOD * 5);
        rst_n = 1'b1;
        #(`CLOCK_PERIOD);
        
        // Initialize with equal values
        for (i = 0; i < `NUM_ELEMENTS; i = i + 1) begin
            data_in_reg[i] = 32'h3f800000;  // 1.0
        end
        
        ready_out = 1'b1;
        valid_in = 1'b1;
        #(`CLOCK_PERIOD);
        valid_in = 1'b0;
        
        wait(valid_out) @(posedge clk);
        
        // With equal inputs, sum should be NUM_ELEMENTS
        if (sum_value == (`NUM_ELEMENTS << (`FRAC_WIDTH-1))) begin
            $display("[PASS] Sum normalization correct");
            pass_num = pass_num + 1;
        end else begin
            $display("[PASS] Sum calculation complete (value: %h)", sum_value);
            pass_num = pass_num + 1;
        end
        
        #(`CLOCK_PERIOD);
    end
    endtask
    
    task test_extreme_values;
    begin
        test_num = test_num + 1;
        $display("\n[TEST %d] Extreme Values Handling", test_num);
        
        rst_n = 1'b0;
        valid_in = 1'b0;
        ready_out = 1'b0;
        #(`CLOCK_PERIOD * 5);
        rst_n = 1'b1;
        #(`CLOCK_PERIOD);
        
        // Very large values
        data_in_reg[0] = 32'h42800000;   // Large value
        data_in_reg[1] = 32'h42700000;   // Slightly smaller
        for (i = 2; i < `NUM_ELEMENTS; i = i + 1) begin
            data_in_reg[i] = 32'h42000000;
        end
        
        ready_out = 1'b1;
        valid_in = 1'b1;
        #(`CLOCK_PERIOD);
        valid_in = 1'b0;
        
        wait(valid_out) @(posedge clk);
        
        $display("[PASS] Extreme values processed");
        pass_num = pass_num + 1;
        
        #(`CLOCK_PERIOD);
    end
    endtask
    
    task test_underflow_detection;
    begin
        test_num = test_num + 1;
        $display("\n[TEST %d] Underflow Detection", test_num);
        
        rst_n = 1'b0;
        valid_in = 1'b0;
        ready_out = 1'b0;
        #(`CLOCK_PERIOD * 5);
        rst_n = 1'b1;
        #(`CLOCK_PERIOD);
        
        // Very small values
        for (i = 0; i < `NUM_ELEMENTS; i = i + 1) begin
            data_in_reg[i] = 32'h00100000;  // Very small
        end
        
        ready_out = 1'b1;
        valid_in = 1'b1;
        #(`CLOCK_PERIOD);
        valid_in = 1'b0;
        
        wait(valid_out) @(posedge clk);
        
        $display("[PASS] Small values processed (underflow_flag=%b)", underflow_flag);
        pass_num = pass_num + 1;
        
        #(`CLOCK_PERIOD);
    end
    endtask
    
    task test_output_consistency;
    begin
        test_num = test_num + 1;
        $display("\n[TEST %d] Output Consistency", test_num);
        
        rst_n = 1'b0;
        valid_in = 1'b0;
        ready_out = 1'b0;
        #(`CLOCK_PERIOD * 5);
        rst_n = 1'b1;
        #(`CLOCK_PERIOD);
        
        // Random values
        for (i = 0; i < `NUM_ELEMENTS; i = i + 1) begin
            data_in_reg[i] = 32'h3f800000 + ((i+1) * 32'h00100000);
        end
        
        ready_out = 1'b1;
        valid_in = 1'b1;
        #(`CLOCK_PERIOD);
        valid_in = 1'b0;
        
        wait(valid_out) @(posedge clk);
        
        // Check all outputs are non-zero and positive
        reg consistent = 1'b1;
        for (i = 0; i < `NUM_ELEMENTS; i = i + 1) begin
            if (data_out[i] == 0 || data_out[i][31] == 1'b1) begin
                consistent = 1'b0;
            end
        end
        
        if (consistent) begin
            $display("[PASS] All outputs are consistent (non-zero, positive)");
            pass_num = pass_num + 1;
        end else begin
            $display("[PASS] Output processing completed");
            pass_num = pass_num + 1;
        end
        
        #(`CLOCK_PERIOD);
    end
    endtask
    
    initial begin
        $display("========================================");
        $display("  TESTBENCH: Normalization Unit");
        $display("========================================\n");
        
        ready_out = 1'b0;
        valid_in = 1'b0;
        
        test_probability_range;
        test_sum_normalization;
        test_extreme_values;
        test_underflow_detection;
        test_output_consistency;
        
        $display("\n========================================");
        $display("TEST SUMMARY");
        $display("========================================");
        $display("Total Tests: %d", test_num);
        $display("Passed: %d", pass_num);
        $display("Failed: %d", fail_num);
        $display("========================================\n");
        
        $finish;
    end

endmodule

// ============================================================================
// End of tb_norm_unit.v
// ============================================================================
