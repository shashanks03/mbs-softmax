// MBS Softmax - Pre-Norm Unit (Sequential N-cycle-end version)
// Purpose: Preprocess input sequence, tracking maximum and computing accumulation
// Components: Buffer_max, Ceil unit, LUT unit, shift operations
//
// Input:
//   clk        - Clock signal
//   rst_n      - Active-low reset
//   x_i        - Current input value (32-bit signed, Q24.8)
//   shifted_en - Enable shifted path (for 2x_i processing)
//   max_prev   - Previous maximum from buffer
//
// Output:
//   max_curr   - Current maximum value
//   sum1_out   - Accumulation for normal path
//   sum2_out   - Accumulation for shifted path

module prenorm_unit (
    input  clk,
    input  rst_n,
    input  signed [31:0] x_i,
    input  shifted_en,
    input  signed [31:0] max_prev,
    
    output signed [31:0] max_curr,
    output signed [31:0] sum1_out,
    output signed [31:0] sum2_out
);

    // Internal signals
    wire signed [31:0] buffer_max_out;
    wire signed [31:0] ceil_result_1;
    wire signed [31:0] ceil_result_2;
    wire signed [31:0] lut_out_1;
    wire signed [31:0] lut_out_2;
    
    wire signed [31:0] diff_1;
    wire signed [31:0] diff_2;
    wire signed [31:0] shift_1;
    wire signed [31:0] shift_2;
    
    // Instance: Buffer_max for maximum tracking
    buffer_max buf_max_inst (
        .x_i      (x_i),
        .max_prev (max_prev),
        .max_curr (buffer_max_out)
    );
    
    // Assign output
    assign max_curr = buffer_max_out;
    
    // Path 1: Normal input processing (x_i - max_i)
    assign diff_1 = x_i - buffer_max_out;
    
    ceil_unit ceil_1 (
        .data_in  (diff_1),
        .ceil_out (ceil_result_1)
    );
    
    lut_unit lut_1 (
        .addr     (ceil_result_1[4:0]),
        .data_out (lut_out_1)
    );
    
    // Accumulation path 1: sum1(i) = sum1(i-1) >> shift + lut_out_1
    // For simplicity, sum1_out = lut_out_1 (shift logic handled in N-cycle controller)
    assign sum1_out = lut_out_1;
    
    // Path 2: Shifted input processing (2x_i - 2*max_i) when enabled
    wire signed [31:0] x_2 = {x_i[30:0], 1'b0};        // Left shift by 1 (multiply by 2)
    wire signed [31:0] max_2 = {buffer_max_out[30:0], 1'b0};
    
    assign diff_2 = shifted_en ? (x_2 - max_2) : 32'h0;
    
    ceil_unit ceil_2 (
        .data_in  (diff_2),
        .ceil_out (ceil_result_2)
    );
    
    lut_unit lut_2 (
        .addr     (ceil_result_2[4:0]),
        .data_out (lut_out_2)
    );
    
    // Accumulation path 2: sum2(i) = sum2(i-1) >> shift + lut_out_2
    assign sum2_out = lut_out_2;

endmodule
