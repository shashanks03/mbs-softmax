// ============================================================================
// File: mbs_softmax_top.v
// Description: Top-Level Module for MBS Softmax Accelerator
//              Integrates pre-norm, log, and normalization stages into
//              a complete softmax computation pipeline
// Author: MBS Implementation Team
// Date: 2025
// ============================================================================

`include "defines.v"

module mbs_softmax_top #(
    parameter WIDTH = `INPUT_WIDTH,
    parameter NUM_ELEM = `NUM_ELEMENTS,
    parameter LOG_NUM = `LOG_NUM_ELEM,
    parameter FRAC_WIDTH = `FRAC_WIDTH
) (
    input  clk,
    input  rst_n,
    
    // ========================================================================
    // Data Input Interface
    // ========================================================================
    input  [WIDTH-1:0] data_in [NUM_ELEM-1:0],
    input  valid_in,
    output ready_in,
    
    // ========================================================================
    // Data Output Interface
    // ========================================================================
    output [WIDTH-1:0] data_out [NUM_ELEM-1:0],
    output valid_out,
    input  ready_out,
    
    // ========================================================================
    // Debug and Control Signals
    // ========================================================================
    output [2:0] current_stage,
    output [WIDTH-1:0] debug_max_val,
    output [WIDTH-1:0] debug_sum_val,
    output error_flag,
    output [4:0] error_code,
    output [31:0] perf_cycles,
    output [31:0] perf_throughput
);

    // ========================================================================
    // Internal Pipeline Signals
    // ========================================================================
    
    // Stage 1: Pre-normalization outputs
    wire [WIDTH-1:0] prenorm_data [NUM_ELEM-1:0];
    wire prenorm_valid;
    wire prenorm_ready;
    wire [WIDTH-1:0] prenorm_max;
    wire prenorm_overflow;
    wire prenorm_underflow;
    
    // Stage 2: Log approximation outputs
    wire [WIDTH-1:0] log_data [NUM_ELEM-1:0];
    wire log_valid;
    wire log_ready;
    wire [WIDTH-1:0] log_max;
    wire [WIDTH-1:0] log_min;
    wire log_sat;
    
    // Stage 3: Normalization outputs
    wire [WIDTH-1:0] norm_data [NUM_ELEM-1:0];
    wire norm_valid;
    wire norm_ready;
    wire [WIDTH-1:0] norm_sum;
    wire norm_underflow;
    wire [WIDTH-1:0] norm_error;
    
    // Control signals for each stage
    wire stage1_busy, stage2_busy, stage3_busy;
    
    // Error tracking
    reg [4:0] error_code_reg;
    reg error_flag_reg;
    
    // Performance counters
    reg [31:0] cycle_counter;
    reg [31:0] transaction_counter;
    reg [2:0] stage_encoding;
    
    integer i;
    
    // ========================================================================
    // Stage 1: Pre-Normalization Unit
    // ========================================================================
    
    prenorm_unit #(
        .WIDTH(WIDTH),
        .NUM_ELEM(NUM_ELEM),
        .LOG_NUM(LOG_NUM)
    ) u_prenorm (
        .clk(clk),
        .rst_n(rst_n),
        .data_in(data_in),
        .valid_in(valid_in),
        .ready_in(ready_in),
        .data_out(prenorm_data),
        .valid_out(prenorm_valid),
        .ready_out(prenorm_ready),
        .max_value(prenorm_max),
        .overflow_flag(prenorm_overflow),
        .underflow_flag(prenorm_underflow)
    );
    
    // ========================================================================
    // Stage 2: Log Approximation Unit
    // ========================================================================
    
    log_unit #(
        .WIDTH(WIDTH),
        .NUM_ELEM(NUM_ELEM),
        .FRAC_WIDTH(FRAC_WIDTH),
        .NUM_SEGMENTS(`LOG_SEGMENTS),
        .LUT_WIDTH(`LUT_WIDTH)
    ) u_log (
        .clk(clk),
        .rst_n(rst_n),
        .data_in(prenorm_data),
        .valid_in(prenorm_valid),
        .ready_in(prenorm_ready),
        .data_out(log_data),
        .valid_out(log_valid),
        .ready_out(log_ready),
        .max_log(log_max),
        .min_log(log_min),
        .sat_flag(log_sat)
    );
    
    // ========================================================================
    // Stage 3: Normalization Unit
    // ========================================================================
    
    norm_unit #(
        .WIDTH(WIDTH),
        .NUM_ELEM(NUM_ELEM),
        .LOG_NUM(LOG_NUM),
        .FRAC_WIDTH(FRAC_WIDTH)
    ) u_norm (
        .clk(clk),
        .rst_n(rst_n),
        .data_in(log_data),
        .valid_in(log_valid),
        .ready_in(log_ready),
        .data_out(norm_data),
        .valid_out(norm_valid),
        .ready_out(ready_out),
        .sum_value(norm_sum),
        .underflow_flag(norm_underflow),
        .error_margin(norm_error)
    );
    
    // ========================================================================
    // Connect Final Output
    // ========================================================================
    
    assign data_out = norm_data;
    assign valid_out = norm_valid;
    
    // ========================================================================
    // Debug Output: Current Stage Identification
    // ========================================================================
    
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            stage_encoding <= `STAGE_IDLE;
        end else begin
            if (valid_in && ready_in) begin
                stage_encoding <= `STAGE_PRENORM;
            end else if (prenorm_valid && prenorm_ready) begin
                stage_encoding <= `STAGE_LOG;
            end else if (log_valid && log_ready) begin
                stage_encoding <= `STAGE_NORM;
            end else begin
                stage_encoding <= `STAGE_IDLE;
            end
        end
    end
    
    assign current_stage = stage_encoding;
    
    // ========================================================================
    // Debug Outputs: Maximum and Sum Values
    // ========================================================================
    
    assign debug_max_val = prenorm_max;
    assign debug_sum_val = norm_sum;
    
    // ========================================================================
    // Error Detection and Reporting
    // ========================================================================
    
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            error_flag_reg <= 1'b0;
            error_code_reg <= `ERR_NONE;
        end else begin
            // Detect various error conditions
            error_code_reg <= `ERR_NONE;
            error_flag_reg <= 1'b0;
            
            // Check for overflow in pre-norm stage
            if (prenorm_overflow) begin
                error_code_reg <= `ERR_OVERFLOW;
                error_flag_reg <= 1'b1;
            end
            
            // Check for underflow in normalization stage
            if (norm_underflow) begin
                error_code_reg <= `ERR_UNDERFLOW;
                error_flag_reg <= 1'b1;
            end
            
            // Check for saturation in log stage
            if (log_sat && log_valid) begin
                error_code_reg <= `ERR_OVERFLOW;
                error_flag_reg <= 1'b1;
            end
            
            // Check for significant probability sum error
            if (norm_error > {{(FRAC_WIDTH-3){1'b1}}, {3{1'b0}}}) begin
                error_code_reg <= `ERR_UNDERFLOW;
                error_flag_reg <= 1'b1;
            end
        end
    end
    
    assign error_flag = error_flag_reg;
    assign error_code = error_code_reg;
    
    // ========================================================================
    // Performance Counters
    // ========================================================================
    
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cycle_counter <= 32'b0;
            transaction_counter <= 32'b0;
        end else begin
            // Increment cycle counter
            cycle_counter <= cycle_counter + 1;
            
            // Count completed transactions
            if (valid_out && ready_out) begin
                transaction_counter <= transaction_counter + 1;
            end
        end
    end
    
    assign perf_cycles = cycle_counter;
    assign perf_throughput = transaction_counter;
    
    // ========================================================================
    // Assertions (Simulation Only)
    // ========================================================================
    
    `ifdef ENABLE_ASSERTIONS
        
        // Verify valid/ready handshaking
        wire valid_ready_check = !(valid_in && !ready_in && !prenorm_valid);
        
        always @(posedge clk) begin
            // Check that pipeline doesn't deadlock
            assert (valid_ready_check || !valid_in)
                else $display("WARNING: Pipeline flow control violation at cycle %d", cycle_counter);
        end
        
        // Verify that output probabilities are valid
        always @(posedge clk) begin
            if (valid_out && ready_out) begin
                for (int i = 0; i < NUM_ELEM; i = i + 1) begin
                    // Each probability should be in [0, 1]
                    assert (~data_out[i][WIDTH-1])
                        else $display("ERROR: Invalid probability sign at index %d, value=%h", 
                                    i, data_out[i]);
                end
            end
        end
    `endif
    
    // ========================================================================
    // Simulation Debug Information
    // ========================================================================
    
    `ifdef DEBUG_LOG
        always @(posedge clk) begin
            if (valid_in && ready_in) begin
                $display("[%t] MBS Softmax: Input accepted at cycle %d", 
                         $time, cycle_counter);
                for (i = 0; i < NUM_ELEM; i = i + 1) begin
                    $display("  input[%d] = %h", i, data_in[i]);
                end
            end
            
            if (prenorm_valid && prenorm_ready) begin
                $display("[%t] Pre-norm complete: max=%h", $time, prenorm_max);
            end
            
            if (valid_out && ready_out) begin
                $display("[%t] Output ready at cycle %d", $time, cycle_counter);
                for (i = 0; i < NUM_ELEM; i = i + 1) begin
                    $display("  output[%d] = %h", i, data_out[i]);
                end
            end
            
            if (error_flag_reg) begin
                $display("[ERROR] MBS Error at cycle %d: error_code = %h", 
                         cycle_counter, error_code_reg);
            end
        end
    `endif

endmodule

// ============================================================================
// End of mbs_softmax_top.v
// ============================================================================
