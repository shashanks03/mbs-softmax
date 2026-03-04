// ============================================================================
// File: test_utilities.v
// Description: Common test utilities and tasks for all testbenches
// Author: MBS Implementation Team
// Date: 2025
// ============================================================================

`include "defines.v"

module test_utilities;

    // ========================================================================
    // Test Counter and Reporting
    // ========================================================================
    
    reg [31:0] test_count;
    reg [31:0] pass_count;
    reg [31:0] fail_count;
    
    // Initialize test counters
    initial begin
        test_count = 0;
        pass_count = 0;
        fail_count = 0;
    end
    
    // ========================================================================
    // Task: Report Test Start
    // ========================================================================
    
    task report_test_start(input string test_name);
    begin
        test_count = test_count + 1;
        $display("\n========================================");
        $display("Test #%d: %s", test_count, test_name);
        $display("========================================");
    end
    endtask
    
    // ========================================================================
    // Task: Report Test Pass
    // ========================================================================
    
    task report_pass(input string message);
    begin
        pass_count = pass_count + 1;
        $display("[PASS] %s", message);
    end
    endtask
    
    // ========================================================================
    // Task: Report Test Fail
    // ========================================================================
    
    task report_fail(input string message);
    begin
        fail_count = fail_count + 1;
        $display("[FAIL] %s", message);
    end
    endtask
    
    // ========================================================================
    // Task: Report Test Summary
    // ========================================================================
    
    task report_summary;
    begin
        $display("\n========================================");
        $display("TEST SUMMARY");
        $display("========================================");
        $display("Total Tests: %d", test_count);
        $display("Passed: %d", pass_count);
        $display("Failed: %d", fail_count);
        $display("Pass Rate: %.2f%%", (pass_count * 100.0) / test_count);
        if (fail_count == 0) begin
            $display("Result: ALL TESTS PASSED!");
        end else begin
            $display("Result: SOME TESTS FAILED!");
        end
        $display("========================================\n");
    end
    endtask
    
    // ========================================================================
    // Task: Assert Equal
    // ========================================================================
    
    task assert_equal(
        input [31:0] actual,
        input [31:0] expected,
        input string test_name
    );
    begin
        if (actual == expected) begin
            report_pass($sformatf("%s: %h == %h", test_name, actual, expected));
        end else begin
            report_fail($sformatf("%s: %h != %h", test_name, actual, expected));
        end
    end
    endtask
    
    // ========================================================================
    // Task: Assert Range
    // ========================================================================
    
    task assert_range(
        input signed [31:0] actual,
        input signed [31:0] min_val,
        input signed [31:0] max_val,
        input string test_name
    );
    begin
        if (actual >= min_val && actual <= max_val) begin
            report_pass($sformatf("%s: %h in range [%h, %h]", 
                        test_name, actual, min_val, max_val));
        end else begin
            report_fail($sformatf("%s: %h out of range [%h, %h]", 
                        test_name, actual, min_val, max_val));
        end
    end
    endtask
    
    // ========================================================================
    // Task: Assert Approximation
    // ========================================================================
    
    task assert_approx(
        input real actual,
        input real expected,
        input real tolerance,
        input string test_name
    );
    begin
        real error;
        error = (actual > expected) ? (actual - expected) : (expected - actual);
        
        if (error <= tolerance) begin
            report_pass($sformatf("%s: %f ≈ %f (error=%f)", 
                        test_name, actual, expected, error));
        end else begin
            report_fail($sformatf("%s: %f NOT ≈ %f (error=%f > tolerance=%f)", 
                        test_name, actual, expected, error, tolerance));
        end
    end
    endtask
    
    // ========================================================================
    // Function: Compare Fixed-Point Values
    // ========================================================================
    
    function real fxp_to_real(input [31:0] fxp_value);
    begin
        fxp_to_real = $itor(fxp_value) / (2.0 ** `FRAC_WIDTH);
    end
    endfunction
    
    // ========================================================================
    // Function: Convert Real to Fixed-Point
    // ========================================================================
    
    function [31:0] real_to_fxp(input real value);
    begin
        real_to_fxp = $rtoi(value * (2.0 ** `FRAC_WIDTH));
    end
    endfunction
    
    // ========================================================================
    // Function: Generate Random Value
    // ========================================================================
    
    function [31:0] random_value();
    begin
        random_value = $random();
    end
    endfunction
    
    // ========================================================================
    // Function: Max of Two Values
    // ========================================================================
    
    function [31:0] max_value(input [31:0] a, input [31:0] b);
    begin
        max_value = (a > b) ? a : b;
    end
    endfunction
    
    // ========================================================================
    // Function: Min of Two Values
    // ========================================================================
    
    function [31:0] min_value(input [31:0] a, input [31:0] b);
    begin
        min_value = (a < b) ? a : b;
    end
    endfunction
    
    // ========================================================================
    // Task: Print Vector
    // ========================================================================
    
    task print_vector(
        input [31:0] vector [15:0],
        input integer num_elements,
        input string label
    );
    begin
        integer i;
        $display("%s:", label);
        for (i = 0; i < num_elements; i = i + 1) begin
            $display("  [%d] = %h (%f)", i, vector[i], fxp_to_real(vector[i]));
        end
    end
    endtask
    
    // ========================================================================
    // Task: Wait for Condition with Timeout
    // ========================================================================
    
    task wait_for_condition(
        input wire condition,
        input integer timeout_cycles,
        input string message
    );
    begin
        integer cycle_count;
        cycle_count = 0;
        
        while (!condition && cycle_count < timeout_cycles) begin
            #(`CLOCK_PERIOD);
            cycle_count = cycle_count + 1;
        end
        
        if (condition) begin
            report_pass($sformatf("%s (after %d cycles)", message, cycle_count));
        end else begin
            report_fail($sformatf("%s TIMEOUT after %d cycles", message, timeout_cycles));
        end
    end
    endtask
    
    // ========================================================================
    // Task: Drive Clock
    // ========================================================================
    
    task drive_clock(
        output wire clk,
        input wire stop_flag
    );
    begin
        while (!stop_flag) begin
            #(`CLOCK_PERIOD/2) clk = 1'b1;
            #(`CLOCK_PERIOD/2) clk = 1'b0;
        end
    end
    endtask
    
    // ========================================================================
    // Task: Reset Circuit
    // ========================================================================
    
    task reset_circuit(output wire rst_n);
    begin
        $display("[SETUP] Asserting reset");
        rst_n = 1'b0;
        #(`CLOCK_PERIOD * 5);
        $display("[SETUP] Releasing reset");
        rst_n = 1'b1;
        #(`CLOCK_PERIOD * 2);
    end
    endtask

endmodule

// ============================================================================
// End of test_utilities.v
// ============================================================================
