// MBS Softmax - LUT Unit (Lookup Table for Log Approximation)
// Purpose: Approximates log2 values for mantissa in range [1, 2) or [0, 1)
// Uses 32-entry lookup table with Q8.8 fixed-point values
//
// Input:
//   addr       - Address for LUT access (5-bit, 0-31)
// Output:
//   data_out   - Log approximation value (32-bit signed, Q8.8 format)

module lut_unit (
    input  [4:0]  addr,
    output reg signed [31:0] data_out
);

    // 32-entry LUT storing log2 approximations in Q8.8 format
    // Values represent log2 approximation for normalized mantissa range
    always @(*) begin
        case(addr)
            5'h00: data_out = 32'h00_00;   // log2(1.000) ≈ 0.000
            5'h01: data_out = 32'h00_16;   // log2(1.063) ≈ 0.087
            5'h02: data_out = 32'h00_2B;   // log2(1.125) ≈ 0.170
            5'h03: data_out = 32'h00_42;   // log2(1.188) ≈ 0.248
            5'h04: data_out = 32'h00_59;   // log2(1.250) ≈ 0.322
            5'h05: data_out = 32'h00_6E;   // log2(1.313) ≈ 0.392
            5'h06: data_out = 32'h00_83;   // log2(1.375) ≈ 0.459
            5'h07: data_out = 32'h00_97;   // log2(1.438) ≈ 0.523
            5'h08: data_out = 32'h00_AA;   // log2(1.500) ≈ 0.585
            5'h09: data_out = 32'h00_BC;   // log2(1.563) ≈ 0.644
            5'h0A: data_out = 32'h00_CD;   // log2(1.625) ≈ 0.701
            5'h0B: data_out = 32'h00_DE;   // log2(1.688) ≈ 0.756
            5'h0C: data_out = 32'h00_EE;   // log2(1.750) ≈ 0.807
            5'h0D: data_out = 32'h00_FE;   // log2(1.813) ≈ 0.858
            5'h0E: data_out = 32'h01_0D;   // log2(1.875) ≈ 0.907
            5'h0F: data_out = 32'h01_1B;   // log2(1.938) ≈ 0.954
            5'h10: data_out = 32'h01_29;   // log2(2.000) = 1.000
            5'h11: data_out = 32'h01_37;   // Extended entries
            5'h12: data_out = 32'h01_44;
            5'h13: data_out = 32'h01_51;
            5'h14: data_out = 32'h01_5E;
            5'h15: data_out = 32'h01_6A;
            5'h16: data_out = 32'h01_76;
            5'h17: data_out = 32'h01_82;
            5'h18: data_out = 32'h01_8D;
            5'h19: data_out = 32'h01_99;
            5'h1A: data_out = 32'h01_A4;
            5'h1B: data_out = 32'h01_AF;
            5'h1C: data_out = 32'h01_B9;
            5'h1D: data_out = 32'h01_C4;
            5'h1E: data_out = 32'h01_CE;
            5'h1F: data_out = 32'h01_D8;
            default: data_out = 32'h00_00;
        endcase
    end

endmodule
