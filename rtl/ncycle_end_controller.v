// MBS Softmax - N-cycle-end Controller
// Purpose: Manage sequential processing over N cycles
// Tracks: cycle counter, maximum values, accumulation sums
// Outputs updated values at the Nth cycle
//
// Input:
//   clk        - Clock signal
//   rst_n      - Active-low reset
//   valid_in   - Valid input signal
//   cycle_N    - Cycle number (N total cycles)
//   max_i      - Current max from Pre-Norm
//   max_i_prev - Previous max from Pre-Norm
//   sum1_i     - Accumulation path 1 from Pre-Norm
//   sum2_i     - Accumulation path 2 from Pre-Norm
//
// Output:
//   valid_out  - Valid output signal (asserted at cycle N)
//   max_N      - Final maximum after N cycles
//   max_2N     - Final 2*max after N cycles
//   sum1_N     - Final sum1 accumulation
//   sum2_N     - Final sum2 accumulation

module ncycle_end_controller (
    input  clk,
    input  rst_n,
    input  valid_in,
    input  [7:0] cycle_N,
    input  signed [31:0] max_i,
    input  signed [31:0] max_i_prev,
    input  signed [31:0] sum1_i,
    input  signed [31:0] sum2_i,
    
    output reg valid_out,
    output reg signed [31:0] max_N,
    output reg signed [31:0] max_2N,
    output reg signed [31:0] sum1_N,
    output reg signed [31:0] sum2_N
);

    reg [7:0] cycle_counter;
    reg signed [31:0] sum1_accum;
    reg signed [31:0] sum2_accum;
    reg signed [31:0] max_buffer;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cycle_counter <= 8'h0;
            max_N <= 32'h0;
            max_2N <= 32'h0;
            sum1_N <= 32'h0;
            sum2_N <= 32'h0;
            sum1_accum <= 32'h0;
            sum2_accum <= 32'h0;
            max_buffer <= 32'h0;
            valid_out <= 1'b0;
        end else if (valid_in) begin
            cycle_counter <= cycle_counter + 1;
            
            // Accumulate sums with shift logic (lines 10-11 of Algorithm 1)
            // sum1(i) = sum1(i-1) >> l_li + l_li
            // sum2(i) = sum2(i-1) >> u_1i + l_2i
            // Shift amount depends on max difference
            wire signed [31:0] shift_amount_1 = max_i - max_i_prev;
            wire signed [31:0] shift_amount_2 = {max_i[30:0], 1'b0} - {max_i_prev[30:0], 1'b0};  // 2*max
            
            // Right shift previous accumulation by shift amount
            sum1_accum <= (sum1_accum >>> shift_amount_1) + sum1_i;
            sum2_accum <= (sum2_accum >>> shift_amount_2) + sum2_i;
            
            // Track maximum
            max_buffer <= max_i;
            
            // At cycle N, output final results
            if (cycle_counter == cycle_N - 1) begin
                max_N <= max_i;
                max_2N <= {max_i[30:0], 1'b0};
                sum1_N <= sum1_accum;
                sum2_N <= sum2_accum;
                valid_out <= 1'b1;
                cycle_counter <= 8'h0;
            end else begin
                valid_out <= 1'b0;
            end
        end else begin
            valid_out <= 1'b0;
        end
    end

endmodule
