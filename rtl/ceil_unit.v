// MBS Softmax - Ceil Unit
// Purpose: Extract integer part (ceiling) from exponent value
// Used in Pre-Norm unit for log approximation and Norm unit for exponential computation
//
// Input:
//   data_in    - Input value to be ceiled (32-bit signed, Q24.8 format)
// Output:
//   ceil_out   - Ceiling result (integer part)

module ceil_unit (
    input  signed [31:0] data_in,
    output signed [31:0] ceil_out
);

    // Ceiling operation: if fractional part exists, round up
    // For Q24.8 format: fractional bits are [7:0]
    wire has_fraction = |data_in[7:0];  // Check if any fractional bit is set
    
    wire signed [31:0] integer_part = {{8{data_in[31]}}, data_in[31:8]};  // Sign-extend integer part
    
    // If has fraction and positive, add 1. If has fraction and negative, subtract 1
    assign ceil_out = (data_in[31] == 1'b0 && has_fraction) ? (integer_part + 1) : 
                      (data_in[31] == 1'b1 && has_fraction) ? (integer_part - 1) :
                      integer_part;

endmodule
