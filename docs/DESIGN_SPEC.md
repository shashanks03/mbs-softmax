# MBS Softmax Design Specification

## Document Information

- **Project**: Mixed-Base Softmax (MBS) Hardware Accelerator
- **Version**: 1.0
- **Date**: 2025
- **Status**: Final
- **Author**: MBS Implementation Team

---

## 1. Executive Summary

This document specifies the complete design requirements and implementation details for the MBS Softmax Hardware Accelerator. The design implements a high-precision, efficient softmax approximation using mixed-base methodology with a three-stage pipeline architecture.

### Key Specifications

| Aspect | Value |
|--------|-------|
| **Input Vector Size (N)** | 16 elements |
| **Data Width** | 32 bits (signed fixed-point Q24.8) |
| **Pipeline Depth** | 3 stages |
| **Total Latency** | 11 cycles |
| **Steady-State Throughput** | 1 vector/cycle |
| **Clock Frequency (FPGA)** | 500 MHz |
| **Clock Frequency (ASIC)** | 1 GHz |
| **Approximation Segments** | 32 |
| **Approximation Error** | < 0.1% |

---

## 2. Functional Requirements

### 2.1 Softmax Computation

The design shall compute the softmax function:

$$P_i = \frac{\exp(x_i)}{\sum_{j=0}^{N-1} \exp(x_j)}$$

where:
- $x_i$ are input values (32-bit signed fixed-point)
- $P_i$ are output probabilities (32-bit fixed-point in range [0, 1])
- N = 16 (number of elements)

### 2.2 Numerical Stability

The design shall use pre-normalization to ensure numerical stability:

$$y_i = x_i - \max(x_0, x_1, ..., x_{N-1})$$

This prevents overflow in exponential computation.

### 2.3 Approximation Method

The design shall use mixed-base piecewise linear approximation:

1. **Decompose**: $y_i = \log_2(x_i) = E_i + M_i$
   - $E_i$: Biased exponent (integer part)
   - $M_i$: Normalized mantissa (fractional part in [0, 1))

2. **Approximate**: $\log_2(y_i) \approx E_i + \text{LUT}[M_i]$
   - Use 32-segment lookup table
   - Linear interpolation within segments

3. **Compute**: $P_i = \exp(\log_{\text{approx}}) / Z$
   - $Z = \sum_j \exp(\log_j)$

### 2.4 Error Budget

| Operation | Maximum Error |
|-----------|---|
| Log Approximation | ±0.05% |
| Fixed-Point Rounding | ±0.02% |
| Division Rounding | ±0.03% |
| **Total** | **±0.1%** |

---

## 3. Data Format Specification

### 3.1 Fixed-Point Representation

**Format**: Q24.8 (24-bit integer part, 8-bit fractional part)

- **Total Width**: 32 bits
- **Sign**: 1 bit (two's complement)
- **Integer Range**: [-128, 127]
- **Fractional Resolution**: 1/256 ≈ 0.0039
- **Dynamic Range**: ±128

### 3.2 Input Specification

- **Count**: 16 elements per vector
- **Format**: Q24.8 fixed-point
- **Valid Range**: [-128, 127]
- **Invalid Values**: NaN, Inf (not supported)

### 3.3 Output Specification

- **Count**: 16 probabilities
- **Format**: Q24.8 fixed-point
- **Valid Range**: [0, 1] (clamped)
- **Sum Property**: $\sum P_i \approx 1.0$ (±0.01 tolerance)

---

## 4. Architecture Specification

### 4.1 Pipeline Stages

#### Stage 1: Pre-Normalization (PreNorm)

```
Operation:  y[i] = x[i] - max(x)
Latency:    4 cycles
Throughput: 1 vector/cycle
```

**Sub-blocks**:
1. Tree-based maximum finding (4 stages)
2. Parallel subtraction with saturation (1 stage)

**Error Conditions**:
- Overflow: Result exceeds [MIN, MAX]
- Underflow: Result approaches zero too closely

#### Stage 2: Logarithm Approximation (Log)

```
Operation:  log_approx[i] = log_2(y[i])
Latency:    3 cycles
Throughput: 1 vector/cycle
```

**Sub-blocks**:
1. Exponent/mantissa extraction (1 cycle)
2. LUT lookup and interpolation (2 cycles)

**LUT Configuration**:
- Entries: 32
- Entry Width: 16 bits
- Segment Size: 1/32 of [1, 2) range

#### Stage 3: Normalization (Norm)

```
Operation:  P[i] = exp(log_approx[i]) / sum(exp)
Latency:    4 cycles
Throughput: 1 vector/cycle
```

**Sub-blocks**:
1. Exponential computation (1 cycle)
2. Tree summation (2 cycles)
3. Division and clamping (1 cycle)

### 4.2 Flow Control

**Protocol**: Valid-Ready Handshake

```verilog
// Producer to Consumer
output [WIDTH-1:0] data_out;
output             valid_out;    // Data is valid
input              ready_in;     // Consumer ready

// Transaction occurs when:
if (valid_out && ready_in) begin
    data_out <= consumed on next clock
end
```

### 4.3 Error Handling

**Error Flags**:
- `prenorm_overflow`: Pre-norm exceeds valid range
- `prenorm_underflow`: Pre-norm result too small
- `log_range_error`: Log input out of valid range
- `norm_underflow`: Normalization result underflows

**Error Code Encoding**:

| Bits | Error Type |
|------|-----------|
| [0] | PRENORM_OVERFLOW |
| [1] | PRENORM_UNDERFLOW |
| [2] | LOG_RANGE_ERROR |
| [3] | NORM_UNDERFLOW |

---

## 5. Interface Specification

### 5.1 Port List

```verilog
// Clock and Reset
input  logic               clk               // 32-bit word
input  logic               rst_n             // Active-low async reset

// Input Interface
input  logic [31:0]        input_data [15:0] // Input vector (16 × 32-bit)
input  logic               input_valid       // Input valid
output logic               input_ready       // Ready for input

// Output Interface
output logic [31:0]        output_prob [15:0] // Output probabilities
output logic               output_valid      // Output valid
input  logic               output_ready      // Ready for output

// Status Signals
output logic               error_flag        // Any error occurred
output logic [3:0]         error_code        // Error type

// Debug Signals
output logic [1:0]         current_stage     // Pipeline stage (0-3)
output logic [31:0]        debug_max_val     // Debug max value
output logic [31:0]        debug_sum_val     // Debug sum value
output logic [31:0]        perf_cycle_count  // Cycle counter
output logic [31:0]        perf_trans_count  // Transaction counter
```

### 5.2 Signal Timing

**All signals are synchronized to rising edge of `clk`.**

```
Clock:      ─┐  ┌─┐  ┌─┐  ┌─┐  ┌─┐  ┌─
            ─┘  └─┘  └─┘  └─┘  └─┘  └─

input_valid: ─────┐────┐────────┐────
            ────┘────┘────┘─────┘

input_ready: ┐────┐────┐────┐────┐────
            ────┘────┘────┘────┘────┘

Data:       stable ├────X────► stable
```

---

## 6. Performance Requirements

### 6.1 Timing

| Metric | Specification |
|--------|---|
| **Clock Frequency (FPGA)** | ≥ 500 MHz |
| **Clock Frequency (ASIC)** | ≥ 1 GHz |
| **Setup Time** | ≤ 0.2 ns |
| **Hold Time** | ≤ 0.1 ns |
| **Output Delay** | ≤ 2 ns |

### 6.2 Throughput

| Scenario | Throughput |
|----------|---|
| Continuous Operation | 1 vector/cycle |
| With Back-Pressure | Limited by input ready |
| Worst Case | 1 vector/11 cycles |

### 6.3 Latency

| Operation | Cycles |
|-----------|--------|
| Pre-Normalization | 4 |
| Logarithm | 3 |
| Normalization | 4 |
| **Total (input to output)** | **11** |

### 6.4 Resource Utilization

#### FPGA (Xilinx 7-Series)

| Resource | Usage |
|----------|-------|
| LUTs | ~3,500 |
| FFs | ~1,200 |
| BRAM | 1 × 18K |
| DSP | 8 |

#### ASIC (90nm)

| Metric | Target |
|--------|--------|
| Gate Count | ~100K |
| Area | ~0.1 mm² |
| Power (1 GHz) | 250-350 mW |

---

## 7. Precision and Accuracy

### 7.1 Fixed-Point Arithmetic

**Multiplication**: Q24.8 × Q24.8

```
result[63:0] = input1[31:0] × input2[31:0]
output[31:0] = result[55:24]  // Round and truncate
```

**Division**: Q24.8 ÷ Q24.8

```
result = (input1 × 2^8) ÷ input2
output = result[31:0]
```

### 7.2 Accuracy Metrics

**Test Vector**: Random inputs in [-10, 10]

| Metric | Value |
|--------|-------|
| Mean Absolute Error | < 0.08% |
| Max Absolute Error | < 0.15% |
| Probability Sum Error | < 0.01 |
| Correlation with float64 | > 0.9999 |

---

## 8. Design Constraints

### 8.1 Area Constraints

- **FPGA**: Maximum 5,000 LUTs
- **ASIC**: Maximum 150K gates

### 8.2 Power Constraints

- **FPGA @ 500 MHz**: < 5W total
- **ASIC @ 1 GHz**: < 500 mW

### 8.3 Timing Constraints

- **FPGA**: ≥ 500 MHz achievable
- **ASIC**: ≥ 1 GHz achievable
- **Setup/Hold**: < 0.3 ns

### 8.4 Temperature Range

- **Operating**: 0°C to 85°C
- **Storage**: -40°C to 125°C

---

## 9. Design Implementation

### 9.1 File Organization

```
mbs/
├── rtl/
│   ├── defines.v              // Global parameters
│   ├── prenorm_unit.v         // Pre-normalization stage
│   ├── log_unit.v             // Log approximation stage
│   ├── norm_unit.v            // Normalization stage
│   └── mbs_softmax_top.v      // Top-level integration
├── testbench/
│   ├── test_utilities.v       // Common test utilities
│   ├── tb_prenorm_unit.v      // Pre-norm unit tests
│   ├── tb_log_unit.v          // Log unit tests
│   ├── tb_norm_unit.v         // Norm unit tests
│   └── tb_mbs_softmax_top.v   // Integration tests
├── sim/
│   ├── run_sim.sh             // Single testbench runner
│   └── run_all_tests.sh       // Full test suite
└── docs/
    ├── README.md              // Project overview
    ├── ARCHITECTURE.md        // Architecture details
    ├── DESIGN_SPEC.md         // This file
    └── TEST_PLAN.md           // Test specification
```

### 9.2 Module Hierarchy

```
mbs_softmax_top
├── prenorm_unit
│   ├── max_find_tree
│   └── subtraction_pipeline
├── log_unit
│   ├── exp_mantissa_extractor
│   ├── log_lut
│   └── interpolator
└── norm_unit
    ├── exp_computer
    ├── sum_tree
    └── divider
```

---

## 10. Verification Plan

### 10.1 Test Coverage

| Category | Tests | Coverage |
|----------|-------|----------|
| Functional | 20+ | 95%+ |
| Corner Cases | 8+ | Key scenarios |
| Performance | 5+ | Throughput, latency |
| Integration | 7+ | Full pipeline |

### 10.2 Simulation Environment

- **Simulator**: iverilog / ModelSim / QuestaSim
- **Test Framework**: SystemVerilog testbenches
- **Waveform Viewing**: GTKWave / ModelSim

### 10.3 Synthesis Validation

- **FPGA Synthesis**: Vivado / Quartus
- **Timing Analysis**: Post-place & route
- **Power Analysis**: XPower / PowerPlay

---

## 11. Compliance and Standards

### 11.1 Verilog Standard

- **Standard**: IEEE 1364-2005 (Verilog-2005)
- **Synthesis Compatibility**: Xilinx, Altera, Synopsys

### 11.2 Design Guidelines

- **Naming Convention**: snake_case for signals, CamelCase for modules
- **Comments**: DocString style with purpose and interface
- **Assertions**: ifdef ENABLE_ASSERTIONS
- **Debug Output**: ifdef DEBUG_LOG

---

## 12. Performance Characteristics (Summary)

### 12.1 Latency Analysis

```
Input → PreNorm: 4 cycles
  ↓
PreNorm → Log: 3 cycles (pipelined)
  ↓
Log → Norm: 4 cycles (pipelined)
  ↓
Output
─────────────────
Total: 11 cycles
```

### 12.2 Throughput Analysis

- **Best Case**: 1 vector/cycle (continuous input)
- **Steady State**: 1 vector/cycle (after initial fill)
- **Worst Case**: 1 vector/11 cycles (single vector)

### 12.3 Power Analysis (Estimated, 90nm @ 1GHz)

| Component | Power |
|-----------|-------|
| Combinational Logic | 80 mW |
| Sequential Logic | 70 mW |
| Clocking | 50 mW |
| Interconnect | 30 mW |
| Memory (LUT) | 20 mW |
| **Total** | **250 mW** |

---

## 13. Future Enhancements

1. **Configurable N**: Support variable vector sizes
2. **Higher Precision**: Q16.16 format option
3. **Lower Precision**: Q28.4 for area reduction
4. **Streaming Mode**: Continuous input without buffering
5. **Approximate Modes**: Lower power approximations

---

## 14. References

- IEEE 1364-2005: Verilog Standard
- Paper: "MBS: A High-Precision Approximation Method for Softmax"
- Fixed-Point Arithmetic Handbook

---

**Document Version**: 1.0  
**Last Updated**: 2025  
**Classification**: Open Source
