// ============================================================================
// File: defines.v
// Description: Global parameter and macro definitions for MBS Softmax
//              Hardware Implementation
// Author: MBS Implementation Team
// Date: 2025
// ============================================================================

// ============================================================================
// Data Width Configuration
// ============================================================================

// Input/Output data width in bits
`define INPUT_WIDTH     32

// Fixed-point representation widths
`define FRAC_WIDTH      24      // Fractional part bits (Q format)
`define INTEGER_WIDTH   8       // Integer part bits
`define TOTAL_WIDTH     32      // Total bits (INTEGER_WIDTH + FRAC_WIDTH)

// ============================================================================
// Vector Dimensions
// ============================================================================

// Number of elements in input vector (must be power of 2 for tree structures)
`define NUM_ELEMENTS    16

// Log2 of number of elements (used for indexing)
`define LOG_NUM_ELEM    4

// ============================================================================
// Mixed-Base Logarithm Parameters
// ============================================================================

// Number of segments for piecewise linear approximation of log_2
`define LOG_SEGMENTS    32

// Log2 of LOG_SEGMENTS (used for segment indexing)
`define LOG_SEG_WIDTH   5

// Width of LUT (Look-Up Table) entries in bits
`define LUT_WIDTH       16

// Number of stages in logarithm computation pipeline
`define LOG_PIPELINE_STAGES     2

// ============================================================================
// Precision and Error Control Parameters
// ============================================================================

// Maximum acceptable relative error (as percentage: 0.5 means 0.5%)
`define MAX_RELATIVE_ERROR  0.005

// Maximum acceptable absolute error
`define MAX_ABS_ERROR       0.001

// Number of bits for error tracking/reporting
`define ERROR_WIDTH     16

// ============================================================================
// Exponent and Range Parameters
// ============================================================================

// Minimum supported exponent (for underflow protection)
`define EXPONENT_MIN    -8

// Maximum supported exponent (for overflow protection)
`define EXPONENT_MAX    8

// Exponent width in bits
`define EXPONENT_WIDTH  4

// Mantissa width for log computation
`define MANTISSA_WIDTH  16

// ============================================================================
// Pipeline Stage Definitions
// ============================================================================

// Pipeline stage encoding
`define STAGE_PRENORM   3'b000
`define STAGE_LOG       3'b001
`define STAGE_NORM      3'b010
`define STAGE_IDLE      3'b111

// ============================================================================
// Status and Control Codes
// ============================================================================

// Status codes for operations
`define STATUS_IDLE     2'b00
`define STATUS_BUSY     2'b01
`define STATUS_DONE     2'b10
`define STATUS_ERROR    2'b11

// Error codes
`define ERR_NONE        4'b0000
`define ERR_OVERFLOW    4'b0001
`define ERR_UNDERFLOW   4'b0010
`define ERR_INVALID_IN  4'b0100
`define ERR_NAN         4'b1000

// ============================================================================
// Performance Counter Parameters
// ============================================================================

// Width of performance counters
`define PERF_COUNTER_WIDTH  32

// Cycle counter for throughput measurement
`define CYCLE_COUNTER_WIDTH 32

// ============================================================================
// Address and Memory Parameters
// ============================================================================

// Address width for LUT access
`define LUT_ADDR_WIDTH  8

// LUT depth (number of entries)
`define LUT_DEPTH       256

// Base address for different functional units in shared memory
`define LUT_BASE_ADDR   16'h0000
`define CONFIG_BASE     16'h0100
`define STATUS_BASE     16'h0200

// ============================================================================
// Test and Debug Parameters (Simulation Only)
// ============================================================================

`ifdef SIMULATION

    // Enable detailed logging
    `define DEBUG_LOG

    // Enable assertion checks
    `define ENABLE_ASSERTIONS

    // Enable coverage collection
    `define ENABLE_COVERAGE

    // Random seed for reproducibility
    `define RANDOM_SEED 12345

    // Maximum simulation time in nanoseconds
    `define SIM_MAX_TIME 100000

    // Number of random test vectors to generate
    `define NUM_RANDOM_TESTS 1000

`endif

// ============================================================================
// Utility Macros
// ============================================================================

// Maximum function
`define MAX(a, b) ((a) > (b) ? (a) : (b))

// Minimum function
`define MIN(a, b) ((a) < (b) ? (a) : (b))

// Absolute value
`define ABS(a) (((a) >= 0) ? (a) : (-(a)))

// Sign extension macro
`define SIGN_EXTEND(value, in_width, out_width) \
    {{(out_width - in_width){value[in_width-1]}}, value}

// Zero extension macro
`define ZERO_EXTEND(value, in_width, out_width) \
    {{(out_width - in_width){1'b0}}, value}

// ============================================================================
// Fixed-Point Arithmetic Macros
// ============================================================================

// Convert fixed-point Q format to floating point (simulation)
`define FXP_TO_FLOAT(fxp_val) \
    (($real'(fxp_val)) / (2.0 ** `FRAC_WIDTH))

// Convert floating point to fixed-point Q format (simulation)
`define FLOAT_TO_FXP(float_val) \
    ($rtoi((float_val) * (2.0 ** `FRAC_WIDTH)))

// Fixed-point multiplication
`define FXP_MUL(a, b) (((a) * (b)) >>> `FRAC_WIDTH)

// Fixed-point division
`define FXP_DIV(a, b) (((a) <<< `FRAC_WIDTH) / (b))

// ============================================================================
// Simulation Time Units
// ============================================================================

`define CLOCK_PERIOD    10  // 10 ns for 100 MHz clock
`define TSETUP          2   // Setup time
`define THOLD           1   // Hold time

// ============================================================================
// End of defines.v
// ============================================================================
