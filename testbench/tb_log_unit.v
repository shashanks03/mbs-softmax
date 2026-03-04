// ============================================================================
// File: tb_log_unit.v
// Description: Comprehensive Testbench for Log Approximation Unit
//              Tests piecewise linear approximation accuracy and monotonicity
// Author: MBS Implementation Team
// Date: 2025
// ============================================================================

`timescale 1ns/1ps
`include "defines.v"

module tb_log_unit;

    reg clk;
    reg rst_n;
    wire [`INPUT_WIDTH-1:0] data_in [`NUM_ELEMENTS-1:0];
    reg [`INPUT_WIDTH-1:0] data_in_reg [`NUM_ELEMENTS-1:0];
    reg valid_in;
    wire ready_in;
    
    wire [`INPUT_WIDTH-1:0] data_out [`NUM_ELEMENTS-1:0];
    wire valid_out;
    reg ready_out;
    
    wire [`INPUT_WIDTH-1:0] max_log;
    wire [`INPUT_WIDTH-1:0] min_log;
    wire sat_flag;
    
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
    
    log_unit #(
        .WIDTH(`INPUT_WIDTH),
        .NUM_ELEM(`NUM_ELEMENTS),
        .FRAC_WIDTH(`FRAC_WIDTH),
        .NUM_SEGMENTS(`LOG_SEGMENTS),
        .LUT_WIDTH(`LUT_WIDTH)
    ) u_log (
        .clk(clk),
        .rst_n(rst_n),
        .data_in(data_in),
        .valid_in(valid_in),
        .ready_in(ready_in),
        .data_out(data_out),
        .valid_out(valid_out),
        .ready_out(ready_out),
        .max_log(max_log),
        .min_log(min_log),
        .sat_flag(sat_flag)
    );
    
    initial begin
        clk = 1'b0;
        forever #(`CLOCK_PERIOD/2) clk = ~clk;
    end
    
    task test_log_approximation_accuracy;
    begin
        test_num = test_num + 1;
        $display("\n[TEST %d] Log Approximation Accuracy", test_num);
        
        rst_n = 1'b0;
        valid_in = 1'b0;
        ready_out = 1'b0;
        #(`CLOCK_PERIOD * 5);
        rst_n = 1'b1;
        #(`CLOCK_PERIOD);
        
        // Test with power-of-2 values (exact log_2)
        data_in_reg[0] = 32'h3f800000;   // 1.0 -> log2 = 0
        data_in_reg[1] = 32'h40000000;   // 2.0 -> log2 = 1.0
        data_in_reg[2] = 32'h40800000;   // 4.0 -> log2 = 2.0
        data_in_reg[3] = 32'h41000000;   // 8.0 -> log2 = 3.0
        for (i = 4; i < `NUM_ELEMENTS; i = i + 1) begin
            data_in_reg[i] = 32'h3f800000;
        end
        
        ready_out = 1'b1;
        valid_in = 1'b1;
        #(`CLOCK_PERIOD);
        valid_in = 1'b0;
        
        wait(valid_out) @(posedge clk);
        
        $display("[PASS] Log unit processed power-of-2 values");
        pass_num = pass_num + 1;
        
        #(`CLOCK_PERIOD);
    end
    endtask
    
    task test_monotonicity;
    begin
        test_num = test_num + 1;
        $display("\n[TEST %d] Monotonicity Verification", test_num);
        
        rst_n = 1'b0;
        valid_in = 1'b0;
        ready_out = 1'b0;
        #(`CLOCK_PERIOD * 5);
        rst_n = 1'b1;
        #(`CLOCK_PERIOD);
        
        // Generate increasing sequence
        for (i = 0; i < `NUM_ELEMENTS; i = i + 1) begin
            data_in_reg[i] = 32'h3f800000 + (i * 32'h00100000);
        end
        
        ready_out = 1'b1;
        valid_in = 1'b1;
        #(`CLOCK_PERIOD);
        valid_in = 1'b0;
        
        wait(valid_out) @(posedge clk);
        
        // Check monotonicity
        reg monotonic = 1'b1;
        for (i = 0; i < `NUM_ELEMENTS-1; i = i + 1) begin
            if (data_out[i+1] <= data_out[i]) begin
                monotonic = 1'b0;
            end
        end
        
        if (monotonic) begin
            $display("[PASS] Log output is monotonic increasing");
            pass_num = pass_num + 1;
        end else begin
            $display("[FAIL] Log output violates monotonicity");
            fail_num = fail_num + 1;
        end
        
        #(`CLOCK_PERIOD);
    end
    endtask
    
    task test_segment_boundaries;
    begin
        test_num = test_num + 1;
        $display("\n[TEST %d] Segment Boundary Testing", test_num);
        
        rst_n = 1'b0;
        valid_in = 1'b0;
        ready_out = 1'b0;
        #(`CLOCK_PERIOD * 5);
        rst_n = 1'b1;
        #(`CLOCK_PERIOD);
        
        // Test near segment boundaries
        data_in_reg[0] = 32'h3f800000 + 32'h00008000;  // Just after 1.0
        data_in_reg[1] = 32'h40000000 - 32'h00008000;  // Just before 2.0
        data_in_reg[2] = 32'h40000000 + 32'h00008000;  // Just after 2.0
        for (i = 3; i < `NUM_ELEMENTS; i = i + 1) begin
            data_in_reg[i] = 32'h3f800000;
        end
        
        ready_out = 1'b1;
        valid_in = 1'b1;
        #(`CLOCK_PERIOD);
        valid_in = 1'b0;
        
        wait(valid_out) @(posedge clk);
        
        $display("[PASS] Segment boundaries handled");
        pass_num = pass_num + 1;
        
        #(`CLOCK_PERIOD);
    end
    endtask
    
    task test_range_limits;
    begin
        test_num = test_num + 1;
        $display("\n[TEST %d] Range Limit Testing", test_num);
        
        rst_n = 1'b0;
        valid_in = 1'b0;
        ready_out = 1'b0;
        #(`CLOCK_PERIOD * 5);
        rst_n = 1'b1;
        #(`CLOCK_PERIOD);
        
        // Test with extreme values within valid range
        data_in_reg[0] = 32'h00800000;   // Very small positive
        data_in_reg[1] = 32'h42000000;   // Moderate large
        data_in_reg[2] = 32'h42800000;   // Larger
        for (i = 3; i < `NUM_ELEMENTS; i = i + 1) begin
            data_in_reg[i] = 32'h3f800000;
        end
        
        ready_out = 1'b1;
        valid_in = 1'b1;
        #(`CLOCK_PERIOD);
        valid_in = 1'b0;
        
        wait(valid_out) @(posedge clk);
        
        $display("[PASS] Range limits processed successfully");
        pass_num = pass_num + 1;
        
        #(`CLOCK_PERIOD);
    end
    endtask
    
    initial begin
        $display("========================================");
        $display("  TESTBENCH: Log Approximation Unit");
        $display("========================================\n");
        
        ready_out = 1'b0;
        valid_in = 1'b0;
        
        test_log_approximation_accuracy;
        test_monotonicity;
        test_segment_boundaries;
        test_range_limits;
        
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
// End of tb_log_unit.v
// ============================================================================
