// MBS Softmax - LOG Unit
// Purpose: Compute logarithm of normalized denominator
// Process: Addition of sum1(N) and sum2(N), LOD extraction, LUT approximation
//
// Input:
//   clk        - Clock signal
//   rst_n      - Active-low reset
//   valid_in   - Valid input signal
//   sum1_N     - Accumulated sum path 1
//   sum2_N     - Accumulated sum path 2
//
// Output:
//   valid_out  - Valid output signal
//   log_out    - Final log output (log(sum(N)))

module log_unit (
    input  clk,
    input  rst_n,
    input  valid_in,
    input  signed [31:0] sum1_N,
    input  signed [31:0] sum2_N,
    
    output reg valid_out,
    output reg signed [31:0] log_out
);

    wire signed [31:0] sum_total;
    assign sum_total = sum1_N + sum2_N;
    
    // Leading One Detector (LOD) to extract p from sum(N) = 2^p * q
    // where 1 <= q < 2
    reg [4:0] p;
    reg signed [31:0] q;
    wire signed [31:0] lut_result;
    
    // LOD logic: find position of most significant bit
    always @(*) begin
        case(1'b1)
            sum_total[30]: p = 5'h1E;
            sum_total[29]: p = 5'h1D;
            sum_total[28]: p = 5'h1C;
            sum_total[27]: p = 5'h1B;
            sum_total[26]: p = 5'h1A;
            sum_total[25]: p = 5'h19;
            sum_total[24]: p = 5'h18;
            sum_total[23]: p = 5'h17;
            sum_total[22]: p = 5'h16;
            sum_total[21]: p = 5'h15;
            sum_total[20]: p = 5'h14;
            sum_total[19]: p = 5'h13;
            sum_total[18]: p = 5'h12;
            sum_total[17]: p = 5'h11;
            sum_total[16]: p = 5'h10;
            sum_total[15]: p = 5'h0F;
            sum_total[14]: p = 5'h0E;
            sum_total[13]: p = 5'h0D;
            sum_total[12]: p = 5'h0C;
            sum_total[11]: p = 5'h0B;
            sum_total[10]: p = 5'h0A;
            sum_total[9]:  p = 5'h09;
            sum_total[8]:  p = 5'h08;
            sum_total[7]:  p = 5'h07;
            sum_total[6]:  p = 5'h06;
            sum_total[5]:  p = 5'h05;
            sum_total[4]:  p = 5'h04;
            sum_total[3]:  p = 5'h03;
            sum_total[2]:  p = 5'h02;
            sum_total[1]:  p = 5'h01;
            sum_total[0]:  p = 5'h00;
            default:       p = 5'h00;
        endcase
    end
    
    // Normalize q: right shift sum_total by p positions
    assign q = sum_total >> p;
    
    // LUT lookup for log2(q)
    lut_unit lut_log (
        .addr     (q[4:0]),
        .data_out (lut_result)
    );
    
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            log_out <= 32'h0;
            valid_out <= 1'b0;
        end else if (valid_in) begin
            // log_out = p + lut_result (where p is integer part, lut_result is fractional)
            log_out <= {{8{p[4]}}, p} + lut_result;
            valid_out <= 1'b1;
        end else begin
            valid_out <= 1'b0;
        end
    end

endmodule
