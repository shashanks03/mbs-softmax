// MBS Softmax - Buffer_max Cell
// Purpose: Compares current input with previous maximum and updates max value
// This cell is critical for sequential/iterative max tracking in Pre-Norm unit
//
// Input:
//   x_i        - Current input value (32-bit signed, Q24.8 format)
//   max_prev   - Previous maximum value from buffer
// Output:
//   max_curr   - Current maximum (updated if x_i > max_prev)

module buffer_max (
    input  signed [31:0] x_i,
    input  signed [31:0] max_prev,
    output signed [31:0] max_curr
);

    // Update logic: keep larger value
    // max_curr = (x_i >= max_prev) ? x_i : max_prev
    assign max_curr = (x_i >= max_prev) ? x_i : max_prev;

endmodule
