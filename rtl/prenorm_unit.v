// ============================================================================
// File: prenorm_unit.v
// Description: Pre-Normalization Unit for MBS Softmax
//              Implements maximum value extraction and subtraction for
//              numerical stability in softmax computation
// Author: MBS Implementation Team
// Date: 2025
// ============================================================================

`include "defines.v"

module prenorm_unit #(
    parameter WIDTH = `INPUT_WIDTH,
    parameter NUM_ELEM = `NUM_ELEMENTS,
    parameter LOG_NUM = `LOG_NUM_ELEM
) (
    input  clk,
    input  rst_n,
    
    // Data input interface
    input  [WIDTH-1:0] data_in [NUM_ELEM-1:0],
    input  valid_in,
    output reg ready_in,
    
    // Data output interface
    output reg [WIDTH-1:0] data_out [NUM_ELEM-1:0],
    output reg valid_out,
    input  ready_out,
    
    // Control signals
    output reg [WIDTH-1:0] max_value,
    output reg overflow_flag,
    output reg underflow_flag
);

    // ========================================================================
    // Internal Signals
    // ========================================================================
    
    reg [WIDTH-1:0] input_buffer [NUM_ELEM-1:0];
    reg [WIDTH-1:0] max_buffer;
    reg valid_buffer;
    reg [NUM_ELEM-1:0] bypass_flags;
    
    integer i;
    
    // ========================================================================
    // Combinational Logic - Maximum Value Finding
    // ========================================================================
    
    wire [WIDTH-1:0] max_stage0 [NUM_ELEM/2-1:0];
    wire [WIDTH-1:0] max_stage1 [NUM_ELEM/4-1:0];
    wire [WIDTH-1:0] max_stage2 [NUM_ELEM/8-1:0];
    wire [WIDTH-1:0] max_stage3 [NUM_ELEM/16-1:0];
    wire [WIDTH-1:0] final_max;
    
    // Tree-based maximum finding - Stage 0
    genvar g_idx;
    generate
        for (g_idx = 0; g_idx < NUM_ELEM/2; g_idx = g_idx + 1) begin : gen_max_stage0
            assign max_stage0[g_idx] = (data_in[2*g_idx] >= data_in[2*g_idx+1]) 
                                      ? data_in[2*g_idx] 
                                      : data_in[2*g_idx+1];
        end
    endgenerate
    
    // Tree-based maximum finding - Stage 1
    generate
        for (g_idx = 0; g_idx < NUM_ELEM/4; g_idx = g_idx + 1) begin : gen_max_stage1
            assign max_stage1[g_idx] = (max_stage0[2*g_idx] >= max_stage0[2*g_idx+1]) 
                                       ? max_stage0[2*g_idx] 
                                       : max_stage0[2*g_idx+1];
        end
    endgenerate
    
    // Tree-based maximum finding - Stage 2
    generate
        for (g_idx = 0; g_idx < NUM_ELEM/8; g_idx = g_idx + 1) begin : gen_max_stage2
            assign max_stage2[g_idx] = (max_stage1[2*g_idx] >= max_stage1[2*g_idx+1]) 
                                       ? max_stage1[2*g_idx] 
                                       : max_stage1[2*g_idx+1];
        end
    endgenerate
    
    // Tree-based maximum finding - Stage 3
    generate
        if (NUM_ELEM > 16) begin
            for (g_idx = 0; g_idx < NUM_ELEM/16; g_idx = g_idx + 1) begin : gen_max_stage3
                assign max_stage3[g_idx] = (max_stage2[2*g_idx] >= max_stage2[2*g_idx+1]) 
                                           ? max_stage2[2*g_idx] 
                                           : max_stage2[2*g_idx+1];
            end
            assign final_max = max_stage3[0];
        end else begin
            assign final_max = max_stage2[0];
        end
    endgenerate
    
    // ========================================================================
    // Combinational Logic - Subtraction Pipeline
    // ========================================================================
    
    wire signed [WIDTH:0] sub_result [NUM_ELEM-1:0];
    wire [WIDTH-1:0] normalized_value [NUM_ELEM-1:0];
    
    generate
        for (g_idx = 0; g_idx < NUM_ELEM; g_idx = g_idx + 1) begin : gen_subtract
            // Perform subtraction with overflow detection
            assign sub_result[g_idx] = $signed({{1'b0}, input_buffer[g_idx]}) - 
                                       $signed({{1'b0}, max_buffer});
            
            // Check for saturation and apply clipping
            assign normalized_value[g_idx] = (sub_result[g_idx][WIDTH] == 1'b1) 
                                            ? {{(WIDTH-1){1'b1}}, 1'b0}  // Most negative value
                                            : sub_result[g_idx][WIDTH-1:0];
        end
    endgenerate
    
    // ========================================================================
    // Sequential Logic - Input Buffering
    // ========================================================================
    
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            valid_buffer <= 1'b0;
            max_buffer <= {WIDTH{1'b0}};
            overflow_flag <= 1'b0;
            underflow_flag <= 1'b0;
            for (i = 0; i < NUM_ELEM; i = i + 1) begin
                input_buffer[i] <= {WIDTH{1'b0}};
                data_out[i] <= {WIDTH{1'b0}};
            end
            max_value <= {WIDTH{1'b0}};
            valid_out <= 1'b0;
        end else begin
            // Handle input buffering and flow control
            if (valid_in && ready_in) begin
                for (i = 0; i < NUM_ELEM; i = i + 1) begin
                    input_buffer[i] <= data_in[i];
                end
                valid_buffer <= 1'b1;
            end
            
            // Process buffered data and compute output
            if (valid_buffer && ready_out) begin
                // Update maximum value and outputs
                max_buffer <= final_max;
                max_value <= final_max;
                
                for (i = 0; i < NUM_ELEM; i = i + 1) begin
                    data_out[i] <= normalized_value[i];
                end
                
                // Check for overflow/underflow conditions
                // Overflow occurs when max value is too large
                if (max_buffer[WIDTH-1:WIDTH-4] != 4'b0000 && 
                    max_buffer[WIDTH-1:WIDTH-4] != 4'b1111) begin
                    overflow_flag <= 1'b1;
                end else begin
                    overflow_flag <= 1'b0;
                end
                
                // Underflow occurs when values are too small
                underflow_flag <= 1'b0;
                
                valid_out <= 1'b1;
                valid_buffer <= 1'b0;
            end else if (!ready_out) begin
                valid_out <= 1'b0;
            end
        end
    end
    
    // ========================================================================
    // Ready Signal Generation (Flow Control)
    // ========================================================================
    
    always @(*) begin
        // Ready to accept new input when buffer is free
        ready_in = !valid_buffer || (valid_buffer && ready_out);
    end
    
    // ========================================================================
    // Assertions and Checks (Simulation)
    // ========================================================================
    
    `ifdef ENABLE_ASSERTIONS
        // Assert that output values are in valid range
        always @(posedge clk) begin
            if (valid_out && ready_out) begin
                for (i = 0; i < NUM_ELEM; i = i + 1) begin
                    if (data_out[i] !== {WIDTH{1'bx}} && 
                        data_out[i] !== {WIDTH{1'bz}}) begin
                        // Output should be within reasonable range
                        assert (data_out[i][WIDTH-1] == input_buffer[i][WIDTH-1] || 
                               data_out[i] == 0) 
                            else $display("ERROR: Invalid output value at index %d", i);
                    end
                end
            end
        end
        
        // Check that maximum value is indeed the maximum
        always @(posedge clk) begin
            if (valid_out && ready_out) begin
                for (i = 0; i < NUM_ELEM; i = i + 1) begin
                    assert (max_buffer >= input_buffer[i]) 
                        else $display("ERROR: Max value is not maximum at index %d", i);
                end
            end
        end
    `endif

endmodule

// ============================================================================
// End of prenorm_unit.v
// ============================================================================
