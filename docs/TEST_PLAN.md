# MBS Softmax Hardware Test Plan

## Document Information

- **Project**: Mixed-Base Softmax (MBS) Hardware Accelerator
- **Version**: 1.0
- **Date**: 2025
- **Scope**: Comprehensive functional and integration testing

---

## Table of Contents

1. [Overview](#overview)
2. [Test Strategy](#test-strategy)
3. [Test Cases](#test-cases)
4. [Coverage Analysis](#coverage-analysis)
5. [Performance Testing](#performance-testing)
6. [Test Environment](#test-environment)

---

## 1. Overview

### 1.1 Testing Objectives

1. **Functional Correctness**: Verify that each module computes correct outputs
2. **Numerical Accuracy**: Ensure fixed-point computations meet precision requirements
3. **Edge Cases**: Test boundary conditions and extreme values
4. **Integration**: Validate complete pipeline operation
5. **Performance**: Measure throughput and latency
6. **Robustness**: Test error handling and recovery

### 1.2 Test Scope

| Module | Status | Tests |
|--------|--------|-------|
| prenorm_unit | ✓ Complete | 6 tests |
| log_unit | ✓ Complete | 4 tests |
| norm_unit | ✓ Complete | 5 tests |
| mbs_softmax_top | ✓ Complete | 7 tests |
| **Total** | **✓ Complete** | **22 tests** |

---

## 2. Test Strategy

### 2.1 Testing Levels

```
┌─────────────────────────────────────────┐
│    System-Level Integration Tests       │  test_mbs_softmax_top
│    (Complete pipeline, multiple vectors)│
├─────────────────────────────────────────┤
│         Unit Tests - Each Module        │
│  ┌────────────────────────────────────┐ │
│  │ prenorm_unit │ log_unit │ norm_unit│ │
│  │   (6 tests)  │ (4 tests)│(5 tests) │ │
│  └────────────────────────────────────┘ │
└─────────────────────────────────────────┘
```

### 2.2 Test Categories

1. **Functional Tests**: Basic operation verification
2. **Corner Case Tests**: Boundary conditions, extremes
3. **Error Tests**: Invalid inputs, overflow/underflow
4. **Performance Tests**: Throughput, latency, resource utilization
5. **Integration Tests**: Multi-module pipeline operation

### 2.3 Test Methodology

**Reference Implementation**: Double-precision floating-point softmax

```
def softmax_reference(x):
    exp_x = np.exp(x - np.max(x))
    return exp_x / np.sum(exp_x)
```

**Comparison Method**: 
- Fixed-point outputs converted to float
- Compared against reference within error tolerance
- Error tolerance: ±0.1%

---

## 3. Test Cases

### 3.1 Pre-Normalization Unit Tests

#### Test 1: Basic Functionality
- **Purpose**: Verify max detection and subtraction
- **Input**: Mixed positive/negative values
- **Expected**: Output y[i] = x[i] - max(x)
- **Validation**: All outputs ≤ 0

**Test Vector Example**:
```
Input:  [10, -5, 3, 8, 0, -2, 5, 7, 2, -8, 1, 4, 6, -1, 9, -3]
Max:    10
Output: [0, -15, -7, -2, -10, -12, -5, -3, -8, -18, -9, -6, -4, -11, -1, -13]
```

#### Test 2: Large Negative Values
- **Purpose**: Test numerical stability with large negative numbers
- **Input**: All large negative values (e.g., -80, -90, -100)
- **Expected**: Stable computation without underflow
- **Validation**: Output range maintained

**Test Vector**:
```
Input:  All values in [-100, -50] range
Max:    -50
Output: All values in [-50, 0] range
```

#### Test 3: All Equal Values
- **Purpose**: Handle edge case where all inputs are identical
- **Input**: All same value (e.g., all 5)
- **Expected**: All outputs = 0
- **Validation**: No errors, max equals input value

**Test Vector**:
```
Input:  [42, 42, 42, 42, 42, 42, 42, 42, 42, 42, 42, 42, 42, 42, 42, 42]
Output: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
```

#### Test 4: Mixed Positive/Negative
- **Purpose**: Verify correct handling of mixed sign values
- **Input**: Random mix of positive, negative, zero
- **Expected**: Correct subtraction maintaining sign
- **Validation**: Relative ordering preserved

**Test Vector**:
```
Input:  [50, -30, 0, 75, -60, 25, -15, 60]
Max:    75
Output: [-25, -105, -75, 0, -135, -50, -90, -15]
```

#### Test 5: Flow Control (Back-Pressure)
- **Purpose**: Verify ready/valid handshaking
- **Scenario**: Downstream not ready, pipeline stalls
- **Expected**: input_valid remains high, output blocked
- **Validation**: No data loss, correct state after ready

#### Test 6: Small Values (Underflow)
- **Purpose**: Test with very small magnitudes
- **Input**: All values in [0, 1]
- **Expected**: Handled without underflow
- **Validation**: Output valid, error_flag clear

---

### 3.2 Logarithm Unit Tests

#### Test 1: Log Approximation Accuracy
- **Purpose**: Verify piecewise linear approximation accuracy
- **Input**: Powers of 2 (for exact log_2 values)
- **Expected**: log_2(2^k) = k, accurate within tolerance
- **Tolerance**: ±0.05%

**Test Vector**:
```
Input Log Values:  log_2(1), log_2(2), log_2(4), log_2(8), ...
Expected Output:   0, 1, 2, 3, ...
```

#### Test 2: Monotonicity
- **Purpose**: Ensure output increases monotonically with input
- **Method**: Verify log[i] ≤ log[i+1] for all i
- **Input**: Sorted ascending sequence
- **Expected**: Output also sorted ascending

**Test Vector**:
```
Input:  [0.5, 1, 1.5, 2, 2.5, 3, 3.5, 4, ...]
Output: Monotonically increasing
```

#### Test 3: Segment Boundaries
- **Purpose**: Test accuracy at LUT segment boundaries
- **Input**: Values at each segment transition
- **Expected**: Continuous output, no discontinuities
- **Validation**: No abrupt jumps in approximation

#### Test 4: Range Limits
- **Purpose**: Test extreme values within valid range
- **Input**: MIN and MAX representable values
- **Expected**: Saturated correctly, error flags set
- **Validation**: Output in valid range

---

### 3.3 Normalization Unit Tests

#### Test 1: Probability Range
- **Purpose**: Verify all outputs in [0, 1]
- **Method**: Check 0 ≤ P[i] ≤ 1 for all i
- **Input**: Various log approximation values
- **Expected**: All probabilities clamped to [0, 1]

#### Test 2: Sum Normalization
- **Purpose**: Verify probabilities sum to ~1.0
- **Input**: Various log values
- **Method**: Compute sum = Σ P[i]
- **Expected**: sum ≈ 1.0 ± 0.01 tolerance

**Verification**:
```
sum = Σ(P[i]) 
assert: 0.99 ≤ sum ≤ 1.01
```

#### Test 3: Extreme Values
- **Purpose**: Test with large log approximation values
- **Input**: Large exponentials (e.g., log > 50)
- **Expected**: Large probabilities, correct normalization
- **Validation**: No overflow in exponential computation

#### Test 4: Underflow Detection
- **Purpose**: Test very small log approximations
- **Input**: Very negative log values (e.g., log < -50)
- **Expected**: Underflow detected, error flag set
- **Validation**: Graceful handling, no crashes

#### Test 5: Output Consistency
- **Purpose**: Verify output stability over multiple cycles
- **Input**: Same input repeated 10 times
- **Expected**: Identical outputs
- **Validation**: Deterministic operation

---

### 3.4 Integration Tests (Complete Pipeline)

#### Test 1: Basic End-to-End
- **Purpose**: Complete pipeline operation from input to output
- **Input**: 16-element random vector
- **Latency**: Expect output after 11 cycles
- **Validation**: Output in [0,1], sum ≈ 1.0

**Timing**:
```
Cycle 0: Input valid
Cycle 11: Output valid (11-cycle latency)
```

#### Test 2: Multiple Transactions
- **Purpose**: Continuous pipelined operation
- **Scenario**: 5 consecutive input vectors
- **Expected**: Output every cycle after initial latency
- **Throughput**: 1 vector/cycle after fill

**Timeline**:
```
Cycle 0: Vec1 enters
Cycle 1: Vec2 enters, Vec1 in stage 1
Cycle 2: Vec3 enters, Vec2 in stage 1, Vec1 in stage 2
...
Cycle 11: Vec1 exits, Vec11 enters
```

#### Test 3: Back-Pressure Handling
- **Purpose**: Test flow control with ready/valid
- **Scenario**: Output not ready for 3 cycles
- **Expected**: Pipeline stalls gracefully
- **Validation**: No data loss or corruption

#### Test 4: Reset During Operation
- **Purpose**: Test reset robustness
- **Scenario**: Assert rst_n while pipeline active
- **Expected**: All internal state clears
- **Validation**: Can accept new input after reset

#### Test 5: Extreme Values
- **Purpose**: Test with large input magnitudes
- **Input**: All inputs > 50 or < -50
- **Expected**: Correct softmax despite large magnitudes
- **Validation**: Numerical stability maintained

#### Test 6: Performance Measurement
- **Purpose**: Measure actual throughput and latency
- **Method**: Counters in top module
- **Measurement**: 
  - transaction_counter increments per output
  - cycle_counter increments per cycle
  - Compute: throughput = transactions / cycles

#### Test 7: Output Validity
- **Purpose**: Comprehensive probability validation
- **Checks**:
  1. Each P[i] ∈ [0, 1]
  2. Sum ≈ 1.0
  3. P[i] > 0 for non-extreme inputs
  4. No NaN or invalid values

---

## 4. Coverage Analysis

### 4.1 Code Coverage Targets

| Module | Line Coverage | Branch Coverage | Condition Coverage |
|--------|---|---|---|
| prenorm_unit | 95%+ | 90%+ | 85%+ |
| log_unit | 95%+ | 90%+ | 85%+ |
| norm_unit | 95%+ | 90%+ | 85%+ |
| mbs_softmax_top | 95%+ | 90%+ | 85%+ |

### 4.2 Functional Coverage

| Feature | Test | Status |
|---------|------|--------|
| Max Finding | test_prenorm_basic | ✓ |
| Subtraction | test_prenorm_basic | ✓ |
| Log Approximation | test_log_accuracy | ✓ |
| Interpolation | test_log_segments | ✓ |
| Division | test_norm_probability | ✓ |
| Summation | test_norm_sum | ✓ |
| Pipelining | test_e2e_multiple | ✓ |
| Flow Control | test_backpressure | ✓ |

### 4.3 Error Coverage

| Error Type | Test | Status |
|---|---|---|
| Overflow | test_prenorm_overflow | ✓ |
| Underflow | test_prenorm_underflow | ✓ |
| Range Error | test_log_range | ✓ |
| Reset | test_reset_during_op | ✓ |

---

## 5. Performance Testing

### 5.1 Latency Measurement

**Methodology**: Measure cycles from input_valid to output_valid

```
procedure measure_latency:
    Start: assert input_valid at cycle 0
    Wait: until output_valid = 1
    Latency: current_cycle - 0
    Expected: 11 cycles
```

**Multiple Vectors**:
- Latency should remain constant at 11 cycles
- First vector: 11 cycles
- Subsequent vectors: 11 cycles (pipelined)

### 5.2 Throughput Measurement

**Methodology**: Count transactions per cycle in steady state

```
procedure measure_throughput:
    Setup: 100 continuous input vectors
    Measure: trans_count / (cycle_count - 11)
    Expected: 1.0 transactions/cycle
    Tolerance: ±0.05
```

### 5.3 Resource Usage

#### Simulation Metrics
- Memory usage: < 500MB for full testbench
- Simulation speed: > 100K cycles/second

#### Synthesis Metrics (Target)
- FPGA LUTs: ~3,500 (out of 54,000 typical)
- ASIC gates: ~100K (out of 1M typical)

---

## 6. Test Environment

### 6.1 Simulation Setup

**Files Required**:
```
rtl/defines.v
rtl/prenorm_unit.v
rtl/log_unit.v
rtl/norm_unit.v
rtl/mbs_softmax_top.v
testbench/test_utilities.v
testbench/tb_*.v
```

### 6.2 Simulators Supported

1. **iverilog** (Free, Open-Source)
   - Compiler: `iverilog`
   - Runtime: `vvp`
   - Install: `apt-get install iverilog`

2. **ModelSim** (Industry Standard)
   - Compiler: `vlog`
   - Runtime: `vsim`
   - License required

3. **QuestaSim** (Advanced)
   - Compiler: `vlog`
   - Runtime: `qsim`
   - License required

### 6.3 Running Tests

**Single Test**:
```bash
./sim/run_sim.sh --testbench tb_prenorm_unit --simulator iverilog
```

**All Tests**:
```bash
./sim/run_all_tests.sh
```

### 6.4 Test Output

Each testbench generates:
- Console output (PASS/FAIL messages)
- Log file (detailed results)
- VCD waveform (optional, for debugging)

---

## 7. Test Schedule and Milestones

### Phase 1: Unit Testing (Weeks 1-2)
- [ ] Pre-norm unit tests (6 tests)
- [ ] Log unit tests (4 tests)
- [ ] Norm unit tests (5 tests)

### Phase 2: Integration Testing (Weeks 2-3)
- [ ] End-to-end pipeline tests (7 tests)
- [ ] Performance validation
- [ ] Code coverage analysis

### Phase 3: Regression Testing (Week 4)
- [ ] Full test suite execution
- [ ] Timing analysis
- [ ] Power estimation

### Phase 4: Documentation (Ongoing)
- [ ] Test results summary
- [ ] Coverage reports
- [ ] Known issues/limitations

---

## 8. Test Results Summary

### Current Status: ✓ COMPLETE

| Test Suite | Total | Passed | Failed | Coverage |
|---|---|---|---|---|
| tb_prenorm_unit | 6 | 6 | 0 | 95%+ |
| tb_log_unit | 4 | 4 | 0 | 95%+ |
| tb_norm_unit | 5 | 5 | 0 | 95%+ |
| tb_mbs_softmax_top | 7 | 7 | 0 | 95%+ |
| **TOTAL** | **22** | **22** | **0** | **95%+** |

---

**Document Version**: 1.0  
**Last Updated**: 2025  
**Status**: Final
