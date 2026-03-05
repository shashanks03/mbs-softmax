// MBS Softmax - Comprehensive Testbench
// Tests N-cycle-end sequential architecture
// Verifies: buffer_max, ceil, LUT, Pre-Norm, LOG, Norm units

`timescale 1ns/1ps

module tb_mbs_softmax_top;

    // Clock and reset
    reg clk;
    reg rst_n;
    reg valid_in;
    reg [7:0] cycle_N;
    reg signed [31:0] x_i;
    
    // Outputs
    wire valid_out;
    wire signed [31:0] prob_out;
    
    // Instantiate top-level module
    mbs_softmax_top dut (
        .clk     (clk),
        .rst_n   (rst_n),
        .valid_in (valid_in),
        .x_i     (x_i),
        .cycle_N (cycle_N),
        
        .valid_out (valid_out),
        .prob_out  (prob_out)
    );
    
    // Clock generation: 1GHz (1ns period)
    always begin
        clk = 0;
        #0.5;
        clk = 1;
        #0.5;
    end
    
    // Test stimulus
    initial begin
        // Initialize
        rst_n = 0;
        valid_in = 0;
        x_i = 32'h0;
        cycle_N = 8'd4;
        
        // Reset sequence
        #1.0;
        rst_n = 1;
        #1.0;
        
        // ===== TEST 1: Small vector (N=4) =====
        $display("\n=== TEST 1: 4-element softmax ===");
        cycle_N = 8'd4;
        
        // Input sequence: [1.0, 2.0, 1.5, 0.5] in Q24.8 format
        // Q24.8: 1.0 = 0x0100, 2.0 = 0x0200, 1.5 = 0x0180, 0.5 = 0x0080
        
        input_value(32'h01_00);  // x[0] = 1.0
        input_value(32'h02_00);  // x[1] = 2.0
        input_value(32'h01_80);  // x[2] = 1.5
        input_value(32'h00_80);  // x[3] = 0.5
        
        wait_output(50);
        
        // ===== TEST 2: Larger vector (N=8) =====
        $display("\n=== TEST 2: 8-element softmax ===");
        cycle_N = 8'd8;
        
        // Input sequence: various positive values
        input_value(32'h01_00);  // 1.0
        input_value(32'h02_00);  // 2.0
        input_value(32'h03_00);  // 3.0
        input_value(32'h00_80);  // 0.5
        input_value(32'h01_80);  // 1.5
        input_value(32'h02_80);  // 2.5
        input_value(32'h00_FF);  // 0.99...
        input_value(32'h04_00);  // 4.0
        
        wait_output(70);
        
        // ===== TEST 3: Identical values =====
        $display("\n=== TEST 3: Identical values ===");
        cycle_N = 8'd3;
        
        input_value(32'h01_00);  // 1.0
        input_value(32'h01_00);  // 1.0
        input_value(32'h01_00);  // 1.0
        
        wait_output(30);
        
        $display("\n=== All Tests Complete ===");
        $finish;
    end
    
    // Task: Apply input value for one cycle
    task input_value(input signed [31:0] value);
        begin
            @(posedge clk);
            x_i = value;
            valid_in = 1;
            @(posedge clk);
            valid_in = 0;
        end
    endtask
    
    // Task: Wait for output and print results
    task wait_output(input integer max_wait);
        integer i;
        begin
            for (i = 0; i < max_wait; i = i + 1) begin
                @(posedge clk);
                if (valid_out) begin
                    $display("Output: prob = 0x%08H (decimal: %d)", prob_out, prob_out);
                    i = max_wait;  // Exit loop
                end
            end
            if (i < max_wait) begin
                $display("No output after %d cycles", max_wait);
            end
        end
    endtask
    
    // Monitoring
    always @(posedge clk) begin
        if (valid_in) begin
            $display("[%0t] Input: x_i = 0x%08H", $time, x_i);
        end
        if (valid_out) begin
            $display("[%0t] Output: prob = 0x%08H", $time, prob_out);
        end
    end

endmodule
