// MBS Softmax Accelerator - Top Level
// Implements N-cycle-end sequential architecture per IEEE paper
// Hardware Architecture:
//   - Two parallel Pre-Norm paths (normal and shifted)
//   - N-cycle-end controller for iteration management
//   - LOG unit for log computation
//   - Two parallel Norm paths (normal and shifted)
//
// Input:
//   clk        - Clock signal
//   rst_n      - Active-low reset
//   valid_in   - Input valid signal
//   x_i        - Input value (32-bit signed, Q24.8 format)
//   cycle_N    - Number of cycles (N)
//
// Output:
//   valid_out  - Output valid signal
//   prob_out   - Probability output (softmax result)

module mbs_softmax_top (
    input  clk,
    input  rst_n,
    input  valid_in,
    input  signed [31:0] x_i,
    input  [7:0] cycle_N,
    
    output valid_out,
    output signed [31:0] prob_out
);

    // Pre-Norm stage outputs (both paths)
    wire signed [31:0] max_curr_1, max_curr_2;
    wire signed [31:0] sum1_1, sum1_2;
    wire signed [31:0] sum2_1, sum2_2;
    
    // N-cycle-end controller outputs
    wire valid_ncycle;
    wire signed [31:0] max_N, max_2N;
    wire signed [31:0] sum1_N, sum2_N;
    
    // LOG unit output
    wire valid_log;
    wire signed [31:0] log_result;
    
    // Norm stage outputs
    wire valid_norm;
    wire signed [31:0] prob_result;
    
    // Pipeline registers for max values
    reg signed [31:0] max_prev_1;
    reg signed [31:0] max_prev_2;
    
    // Initialize max buffers
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            max_prev_1 <= 32'h80_00_00_00;  // Most negative value
            max_prev_2 <= 32'h80_00_00_00;
        end else if (valid_ncycle) begin
            max_prev_1 <= max_curr_1;
            max_prev_2 <= max_curr_2;
        end
    end
    
    // ===== STAGE 1: PRE-NORM (Path 1 - Normal) =====
    prenorm_unit prenorm_1 (
        .clk        (clk),
        .rst_n      (rst_n),
        .x_i        (x_i),
        .shifted_en (1'b0),
        .max_prev   (max_prev_1),
        
        .max_curr   (max_curr_1),
        .sum1_out   (sum1_1),
        .sum2_out   (sum2_1)
    );
    
    // ===== STAGE 1: PRE-NORM (Path 2 - Shifted) =====
    wire signed [31:0] x_2i = {x_i[30:0], 1'b0};  // 2 * x_i
    
    prenorm_unit prenorm_2 (
        .clk        (clk),
        .rst_n      (rst_n),
        .x_i        (x_2i),
        .shifted_en (1'b1),
        .max_prev   (max_prev_2),
        
        .max_curr   (max_curr_2),
        .sum1_out   (sum1_2),
        .sum2_out   (sum2_2)
    );
    
    // ===== N-CYCLE-END CONTROLLER =====
    ncycle_end_controller ncycle_ctrl (
        .clk        (clk),
        .rst_n      (rst_n),
        .valid_in   (valid_in),
        .cycle_N    (cycle_N),
        .max_i      (max_curr_1),
        .max_i_prev (max_prev_1),
        .sum1_i     (sum1_1),
        .sum2_i     (sum2_1),
        
        .valid_out  (valid_ncycle),
        .max_N      (max_N),
        .max_2N     (max_2N),
        .sum1_N     (sum1_N),
        .sum2_N     (sum2_N)
    );
    
    // ===== LOG UNIT =====
    log_unit log_inst (
        .clk       (clk),
        .rst_n     (rst_n),
        .valid_in  (valid_ncycle),
        .sum1_N    (sum1_N),
        .sum2_N    (sum2_N),
        
        .valid_out (valid_log),
        .log_out   (log_result)
    );
    
    // ===== NORM UNIT =====
    norm_unit norm_inst (
        .clk       (clk),
        .rst_n     (rst_n),
        .valid_in  (valid_log),
        .x_i       (x_i),
        .max_N     (max_N),
        .max_2N    (max_2N),
        .log_out   (log_result),
        
        .valid_out (valid_norm),
        .prob_out  (prob_result)
    );
    
    // Output assignment
    assign valid_out = valid_norm;
    assign prob_out = prob_result;

endmodule
