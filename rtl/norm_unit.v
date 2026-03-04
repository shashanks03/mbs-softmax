// ============================================================================
// File: norm_unit.v
// Description: Normalization Unit for MBS Softmax
//              Performs final normalization: computes sum of exponentials and
//              divides each exponential by sum to produce probability distribution
// Author: MBS Implementation Team
// Date: 2025
// ============================================================================

`include "defines.v"

module norm_unit #(
    parameter WIDTH = `INPUT_WIDTH,
    parameter NUM_ELEM = `NUM_ELEMENTS,
    parameter LOG_NUM = `LOG_NUM_ELEM,
    parameter FRAC_WIDTH = `FRAC_WIDTH
) (
    input  clk,
    input  rst_n,
    
    // Data input interface (exponential values)
    input  [WIDTH-1:0] data_in [NUM_ELEM-1:0],
    input  valid_in,
    output reg ready_in,
    
    // Data output interface (probabilities)
    output reg [WIDTH-1:0] data_out [NUM_ELEM-1:0],
    output reg valid_out,
    input  ready_out,
    
    // Control and status signals
    output reg [WIDTH-1:0] sum_value,
    output reg underflow_flag,
    output reg[WIDTH-1:0] error_margin
);

    // ========================================================================
    // Internal Signals
    // ========================================================================
    
    reg [WIDTH-1:0] input_buffer [NUM_ELEM-1:0];
    reg valid_buffer;
    
    // Tree-based summation signals
    wire [WIDTH+LOG_NUM:0] sum_extended;
    wire [WIDTH-1:0] sum_normalized;
    
    // Division result signals
    wire [WIDTH:0] div_result_extended [NUM_ELEM-1:0];
    wire [WIDTH-1:0] normalized_prob [NUM_ELEM-1:0];
    
    integer i, j;
    
    // ========================================================================
    // Tree-based Summation
    // ========================================================================
    
    // Stage 0: Add pairs
    wire [WIDTH:0] sum_stage0 [NUM_ELEM/2-1:0];
    
    genvar g_idx;
    
    generate
        for (g_idx = 0; g_idx < NUM_ELEM/2; g_idx = g_idx + 1) begin : gen_sum_stage0
            assign sum_stage0[g_idx] = {1'b0, data_in[2*g_idx]} + 
                                       {1'b0, data_in[2*g_idx+1]};
        end
    endgenerate
    
    // Stage 1: Add pairs of sums
    wire [WIDTH+1:0] sum_stage1 [NUM_ELEM/4-1:0];
    
    generate
        for (g_idx = 0; g_idx < NUM_ELEM/4; g_idx = g_idx + 1) begin : gen_sum_stage1
            assign sum_stage1[g_idx] = {1'b0, sum_stage0[2*g_idx][WIDTH-1:0]} + 
                                       {1'b0, sum_stage0[2*g_idx+1][WIDTH-1:0]};
        end
    endgenerate
    
    // Stage 2: Add pairs of sums
    wire [WIDTH+2:0] sum_stage2 [NUM_ELEM/8-1:0];
    
    generate
        for (g_idx = 0; g_idx < NUM_ELEM/8; g_idx = g_idx + 1) begin : gen_sum_stage2
            assign sum_stage2[g_idx] = {1'b0, sum_stage1[2*g_idx][WIDTH:0]} + 
                                       {1'b0, sum_stage1[2*g_idx+1][WIDTH:0]};
        end
    endgenerate
    
    // Stage 3: Add pairs of sums
    wire [WIDTH+3:0] sum_stage3 [NUM_ELEM/16-1:0];
    
    generate
        for (g_idx = 0; g_idx < NUM_ELEM/16; g_idx = g_idx + 1) begin : gen_sum_stage3
            assign sum_stage3[g_idx] = {1'b0, sum_stage2[2*g_idx][WIDTH+1:0]} + 
                                       {1'b0, sum_stage2[2*g_idx+1][WIDTH+1:0]};
        end
    endgenerate
    
    // Final sum assignment based on NUM_ELEM
    generate
        if (NUM_ELEM == 16) begin
            assign sum_extended = sum_stage3[0];
        end else if (NUM_ELEM == 8) begin
            assign sum_extended = {{(LOG_NUM-2){1'b0}}, sum_stage2[0]};
        end else if (NUM_ELEM == 4) begin
            assign sum_extended = {{(LOG_NUM-1){1'b0}}, sum_stage1[0]};
        end else begin  // NUM_ELEM == 2
            assign sum_extended = {{(LOG_NUM){1'b0}}, sum_stage0[0]};
        end
    endgenerate
    
    // Normalize sum to original width (handle potential overflow)
    assign sum_normalized = (sum_extended[WIDTH+LOG_NUM:WIDTH] == 0) ?
                           sum_extended[WIDTH-1:0] :
                           {(WIDTH-1){1'b1}};  // Saturation value
    
    // ========================================================================
    // Division Pipeline (Probability Computation)
    // ========================================================================
    
    generate
        for (g_idx = 0; g_idx < NUM_ELEM; g_idx = g_idx + 1) begin : gen_divide
            
            // Perform fixed-point division: exp[i] / sum
            // result = (exp[i] << FRAC_WIDTH) / sum
            
            wire [WIDTH+FRAC_WIDTH-1:0] dividend;
            wire [WIDTH-1:0] quotient;
            wire [WIDTH-1:0] remainder;
            
            assign dividend = {input_buffer[g_idx], {FRAC_WIDTH{1'b0}}};
            
            // Simple restoring division for precision
            // This is a simplified version; can be replaced with optimized divider
            assign quotient = sum_normalized == 0 ? {WIDTH{1'b1}} :
                            dividend / {{(FRAC_WIDTH){1'b0}}, sum_normalized};
            
            // Check for overflow during division
            assign div_result_extended[g_idx] = (quotient > {WIDTH{1'b1}}) ? 
                                               {WIDTH{1'b1}} : quotient;
            
            // Normalize to [0, 1] range if necessary
            assign normalized_prob[g_idx] = (div_result_extended[g_idx][WIDTH]) ?
                                           {WIDTH{1'b1}} :  // Clamp to max value
                                           div_result_extended[g_idx][WIDTH-1:0];
        end
    endgenerate
    
    // ========================================================================
    // Compute Error Margin (for diagnostics)
    // ========================================================================
    
    wire [WIDTH:0] error_accum;
    wire [FRAC_WIDTH-1:0] fractional_error;
    
    // The sum of all normalized probabilities should equal 1.0
    // error_margin indicates deviation from perfect sum of 1.0
    
    wire [WIDTH:0] prob_sum;
    
    genvar g_sum;
    generate
        wire [WIDTH:0] partial_sum [NUM_ELEM:0];
        assign partial_sum[0] = 0;
        
        for (g_sum = 0; g_sum < NUM_ELEM; g_sum = g_sum + 1) begin : gen_prob_sum
            assign partial_sum[g_sum + 1] = partial_sum[g_sum] + 
                                            {1'b0, normalized_prob[g_sum]};
        end
        
        assign prob_sum = partial_sum[NUM_ELEM];
    endgenerate
    
    // Expected perfect sum is {1'b1, {(WIDTH-1){1'b0}}} (1.0 in fixed-point)
    assign error_accum = $signed({1'b1, {(WIDTH-1){1'b0}}}) - $signed(prob_sum);
    assign error_margin = error_accum[WIDTH-1:0];
    
    // ========================================================================
    // Sequential Logic - Pipeline Control
    // ========================================================================
    
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            valid_buffer <= 1'b0;
            valid_out <= 1'b0;
            sum_value <= {WIDTH{1'b0}};
            underflow_flag <= 1'b0;
            for (i = 0; i < NUM_ELEM; i = i + 1) begin
                input_buffer[i] <= {WIDTH{1'b0}};
                data_out[i] <= {WIDTH{1'b0}};
            end
        end else begin
            // Input buffering stage
            if (valid_in && ready_in) begin
                for (i = 0; i < NUM_ELEM; i = i + 1) begin
                    input_buffer[i] <= data_in[i];
                end
                valid_buffer <= 1'b1;
            end
            
            // Output computation stage
            if (valid_buffer && ready_out) begin
                for (i = 0; i < NUM_ELEM; i = i + 1) begin
                    data_out[i] <= normalized_prob[i];
                end
                
                // Update sum value and flags
                sum_value <= sum_normalized;
                
                // Underflow detection: if all inputs are very small
                underflow_flag <= (sum_extended == 0);
                
                valid_out <= 1'b1;
                valid_buffer <= 1'b0;
            end else if (!ready_out) begin
                valid_out <= 1'b0;
            end
        end
    end
    
    // ========================================================================
    // Ready Signal Generation
    // ========================================================================
    
    always @(*) begin
        ready_in = !valid_buffer || (valid_buffer && ready_out);
    end
    
    // ========================================================================
    // Assertions (Simulation)
    // ========================================================================
    
    `ifdef ENABLE_ASSERTIONS
        always @(posedge clk) begin
            if (valid_out && ready_out) begin
                // Check that all outputs are in valid probability range [0, 1]
                for (i = 0; i < NUM_ELEM; i = i + 1) begin
                    assert (data_out[i][WIDTH-1] == 1'b0 || data_out[i] == {WIDTH{1'b1}})
                        else $display("ERROR: Output probability out of range at index %d", i);
                end
                
                // Check that probabilities sum to approximately 1.0
                // (Allow small tolerance for rounding errors)
                if (error_margin > {(FRAC_WIDTH-2){1'b1}}) begin
                    $display("WARNING: Probability sum error at cycle %d, error=%h", 
                             $time, error_margin);
                end
            end
        end
    `endif

endmodule

// ============================================================================
// End of norm_unit.v
// ============================================================================
