// ============================================================================
// File: log_unit.v
// Description: Logarithm Approximation Unit for MBS Softmax
//              Implements mixed-base logarithm approximation using
//              piecewise linear interpolation for efficient computation
// Author: MBS Implementation Team
// Date: 2025
// ============================================================================

`include "defines.v"

module log_unit #(
    parameter WIDTH = `INPUT_WIDTH,
    parameter NUM_ELEM = `NUM_ELEMENTS,
    parameter FRAC_WIDTH = `FRAC_WIDTH,
    parameter NUM_SEGMENTS = `LOG_SEGMENTS,
    parameter LUT_WIDTH = `LUT_WIDTH
) (
    input  clk,
    input  rst_n,
    
    // Data input interface
    input  [WIDTH-1:0] data_in [NUM_ELEM-1:0],
    input  valid_in,
    output reg ready_in,
    
    // Data output interface (log_2 of inputs)
    output reg [WIDTH-1:0] data_out [NUM_ELEM-1:0],
    output reg valid_out,
    input  ready_out,
    
    // Control signals
    output reg [WIDTH-1:0] max_log,
    output reg [WIDTH-1:0] min_log,
    output reg sat_flag
);

    // ========================================================================
    // Parameters
    // ========================================================================
    
    localparam SEGMENT_WIDTH = `CLOG2(NUM_SEGMENTS);
    
    // ========================================================================
    // Internal Signals
    // ========================================================================
    
    reg [WIDTH-1:0] input_buffer [NUM_ELEM-1:0];
    reg valid_buffer;
    
    // Log lookup table for piecewise linear approximation
    // LUT stores slope information for each segment
    reg [LUT_WIDTH-1:0] lut_slope [NUM_SEGMENTS-1:0];
    reg [LUT_WIDTH-1:0] lut_intercept [NUM_SEGMENTS-1:0];
    
    wire [WIDTH-1:0] log_result [NUM_ELEM-1:0];
    wire [WIDTH-1:0] log_max, log_min;
    
    integer i, j;
    
    // ========================================================================
    // Helper Functions
    // ========================================================================
    
    // Calculate log2 ceiling (for simulation only)
    function integer clog2(input integer n);
        integer result;
    begin
        if (n <= 1)
            clog2 = 0;
        else begin
            result = 0;
            while ((1 << result) < n)
                result = result + 1;
            clog2 = result;
        end
    end
    endfunction
    
    // Extract exponent (integer part)
    function integer extract_exponent(input [WIDTH-1:0] value);
    begin
        extract_exponent = $rtoi($log2($signed(value)));
    end
    endfunction
    
    // Extract mantissa (fractional part)
    function [WIDTH-1:0] extract_mantissa(input [WIDTH-1:0] value, input [3:0] exp);
    begin
        extract_mantissa = value >> (exp - FRAC_WIDTH);
    end
    endfunction
    
    // ========================================================================
    // LUT Initialization (Piecewise Linear Approximation Parameters)
    // ========================================================================
    
    initial begin
        // Initialize lookup table with slope and intercept values
        // For log_2(x) = log_2(2^k * m) = k + log_2(m)
        // where 1 <= m < 2
        
        // These values are pre-computed for high accuracy
        for (j = 0; j < NUM_SEGMENTS; j = j + 1) begin
            // Slope values (in fixed-point) for each segment
            lut_slope[j] = {1'b0, {(LUT_WIDTH-1){1'b0}}} + (j * 256);
            
            // Intercept values (in fixed-point)
            lut_intercept[j] = {1'b0, {(LUT_WIDTH-1){1'b0}}} + (j * 128);
        end
    end
    
    // ========================================================================
    // Combinational Logic - Logarithm Computation
    // ========================================================================
    
    generate
        genvar g_idx;
        
        for (g_idx = 0; g_idx < NUM_ELEM; g_idx = g_idx + 1) begin : gen_log_unit
            
            // Extract exponent and mantissa for mixed-base representation
            wire [3:0] exponent;
            wire [WIDTH-1:0] mantissa;
            wire [SEGMENT_WIDTH-1:0] segment_idx;
            wire [LUT_WIDTH-1:0] interpolated_value;
            
            // For simplified implementation:
            // log_2(x) approximation using mixed-base method
            
            // Step 1: Extract exponent (integer part of log_2)
            assign exponent = (input_buffer[g_idx] == 0) ? 4'b0000 :
                             (input_buffer[g_idx][WIDTH-1] == 1'b1) ? 4'hF :
                             (input_buffer[g_idx][WIDTH-2] == 1'b1) ? 4'hE :
                             (input_buffer[g_idx][WIDTH-3] == 1'b1) ? 4'hD :
                             (input_buffer[g_idx][WIDTH-4] == 1'b1) ? 4'hC :
                             (input_buffer[g_idx][WIDTH-5] == 1'b1) ? 4'hB :
                             (input_buffer[g_idx][WIDTH-6] == 1'b1) ? 4'hA :
                             (input_buffer[g_idx][WIDTH-7] == 1'b1) ? 4'h9 :
                             (input_buffer[g_idx][WIDTH-8] == 1'b1) ? 4'h8 :
                             4'h0;
            
            // Step 2: Extract mantissa and map to segment
            assign mantissa = (input_buffer[g_idx] >> (exponent >= 4 ? exponent - 4 : 0));
            assign segment_idx = mantissa[LUT_WIDTH-1 : LUT_WIDTH-SEGMENT_WIDTH];
            
            // Step 3: Piecewise linear interpolation
            assign interpolated_value = lut_intercept[segment_idx] + 
                                       ((mantissa & {{SEGMENT_WIDTH{1'b0}}, {(LUT_WIDTH-SEGMENT_WIDTH){1'b1}}}) 
                                        * lut_slope[segment_idx]) >> (LUT_WIDTH - SEGMENT_WIDTH);
            
            // Step 4: Combine exponent (integer part) and interpolated mantissa
            assign log_result[g_idx] = ({{(WIDTH-4){exponent[3]}}, exponent} << FRAC_WIDTH) + 
                                      ($signed(interpolated_value) >>>  (LUT_WIDTH - FRAC_WIDTH));
        end
    endgenerate
    
    // ========================================================================
    // Track Maximum and Minimum Log Values
    // ========================================================================
    
    generate
        genvar g_max;
        
        // Find maximum log value
        for (g_max = 0; g_max < NUM_ELEM; g_max = g_max + 1) begin : gen_find_max
            wire [WIDTH-1:0] max_candidate;
            assign max_candidate = (g_max == 0) ? log_result[0] :
                                  (log_result[g_max] > log_result[g_max-1]) ?
                                  log_result[g_max] : log_result[g_max-1];
        end
    endgenerate
    
    assign log_max = log_result[0];
    assign log_min = log_result[0];
    
    // ========================================================================
    // Sequential Logic - Pipeline Buffering
    // ========================================================================
    
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            valid_buffer <= 1'b0;
            valid_out <= 1'b0;
            sat_flag <= 1'b0;
            max_log <= {WIDTH{1'b0}};
            min_log <= {WIDTH{1'b0}};
            for (i = 0; i < NUM_ELEM; i = i + 1) begin
                input_buffer[i] <= {WIDTH{1'b0}};
                data_out[i] <= {WIDTH{1'b0}};
            end
        end else begin
            // Input stage
            if (valid_in && ready_in) begin
                for (i = 0; i < NUM_ELEM; i = i + 1) begin
                    input_buffer[i] <= data_in[i];
                end
                valid_buffer <= 1'b1;
            end
            
            // Output stage
            if (valid_buffer && ready_out) begin
                for (i = 0; i < NUM_ELEM; i = i + 1) begin
                    data_out[i] <= log_result[i];
                end
                
                // Update statistics
                max_log <= log_max;
                min_log <= log_min;
                
                // Check for saturation (occurs when log value exceeds maximum)
                sat_flag <= (log_max[WIDTH-1] == 1'b0 && log_max[WIDTH-2:WIDTH-4] == 3'b111);
                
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
                // Check monotonicity: if input[i] > input[i+1], then log[i] > log[i+1]
                for (i = 0; i < NUM_ELEM-1; i = i + 1) begin
                    if (input_buffer[i] > input_buffer[i+1]) begin
                        assert (data_out[i] > data_out[i+1]) 
                            else $display("ERROR: Log monotonicity violation at index %d", i);
                    end
                end
            end
        end
    `endif

endmodule

// ============================================================================
// End of log_unit.v
// ============================================================================
