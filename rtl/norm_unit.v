// MBS Softmax - Norm Unit
// Purpose: Final normalization computation
// Inputs: max values, log result, input data
// Outputs: Probability values after exponential and division
//
// Input:
//   clk        - Clock signal
//   rst_n      - Active-low reset
//   valid_in   - Valid input signal
//   x_i        - Input value (for current cycle)
//   max_N      - Final maximum from N-cycle controller
//   max_2N     - Final 2*max from N-cycle controller
//   log_out    - Log result from LOG unit
//
// Output:
//   valid_out  - Valid output signal
//   prob_out   - Probability output (softmax result for x_i)

module norm_unit (
    input  clk,
    input  rst_n,
    input  valid_in,
    input  signed [31:0] x_i,
    input  signed [31:0] max_N,
    input  signed [31:0] max_2N,
    input  signed [31:0] log_out,
    
    output reg valid_out,
    output reg signed [31:0] prob_out
);

    // Path 1: Normal processing (x_i - max_N - log_out)
    wire signed [31:0] u_1j = x_i - max_N - log_out;
    
    // Path 2: Shifted processing (2*x_i - 2*max_N - log_out)
    wire signed [31:0] x_2j = {x_i[30:0], 1'b0};  // Left shift by 1 (multiply by 2)
    wire signed [31:0] u_2j = x_2j - max_2N - log_out;
    
    // Ceil operations
    wire signed [31:0] ceil_u_1j;
    wire signed [31:0] ceil_u_2j;
    
    ceil_unit ceil_1 (
        .data_in  (u_1j),
        .ceil_out (ceil_u_1j)
    );
    
    ceil_unit ceil_2 (
        .data_in  (u_2j),
        .ceil_out (ceil_u_2j)
    );
    
    // LUT lookups for exponential approximation
    wire signed [31:0] lut_1;
    wire signed [31:0] lut_2;
    
    lut_unit lut_exp_1 (
        .addr     (ceil_u_1j[4:0]),
        .data_out (lut_1)
    );
    
    lut_unit lut_exp_2 (
        .addr     (ceil_u_2j[4:0]),
        .data_out (lut_2)
    );
    
    // Shift operations for integer part
    // l_2j = LUT(2^ceil(u_1j)) >> ceil(-u_1j)
    // l_3j = LUT(2^ceil(u_2j)) >> ceil(-u_2j)
    wire signed [31:0] l_2j = lut_1 >>> (0 - ceil_u_1j);  // Right shift by -ceil_u_1j
    wire signed [31:0] l_3j = lut_2 >>> (0 - ceil_u_2j);
    
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            prob_out <= 32'h0;
            valid_out <= 1'b0;
        end else if (valid_in) begin
            // F_MBS(x_i) = l_2j + l_3j
            prob_out <= l_2j + l_3j;
            valid_out <= 1'b1;
        end else begin
            valid_out <= 1'b0;
        end
    end

endmodule
