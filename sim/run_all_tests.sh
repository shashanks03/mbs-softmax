#!/bin/bash

# ============================================================================
# File: run_all_tests.sh
# Description: Master test script to run all testbenches
# Author: MBS Implementation Team
# Date: 2025
# ============================================================================

set -e  # Exit on error

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
RTL_DIR="$PROJECT_ROOT/rtl"
TB_DIR="$PROJECT_ROOT/testbench"
SIM_DIR="$SCRIPT_DIR"

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${YELLOW}========================================${NC}"
echo -e "${YELLOW}  MBS SOFTMAX - COMPREHENSIVE TEST SUITE${NC}"
echo -e "${YELLOW}========================================${NC}"
echo ""

# Create results directory
mkdir -p $SIM_DIR/results
TIMESTAMP=$(date +"%Y%m%d_%H%M%S")
RESULTS_DIR="$SIM_DIR/results/${TIMESTAMP}"
mkdir -p $RESULTS_DIR

echo -e "${YELLOW}Simulation Results: $RESULTS_DIR${NC}\n"

# Test counters
TOTAL_TESTS=0
PASSED_TESTS=0
FAILED_TESTS=0

# ============================================================================
# Function: Run Single Testbench
# ============================================================================

run_testbench() {
    local tb_name=$1
    local tb_file="$TB_DIR/${tb_name}.v"
    local output_file="$RESULTS_DIR/${tb_name}.log"
    
    TOTAL_TESTS=$((TOTAL_TESTS + 1))
    
    if [ ! -f "$tb_file" ]; then
        echo -e "${RED}[FAIL]${NC} Testbench not found: $tb_file"
        FAILED_TESTS=$((FAILED_TESTS + 1))
        return 1
    fi
    
    echo -e "${YELLOW}Running: $tb_name${NC}"
    
    # Run simulation (using iverilog/vvp as default)
    cd $SIM_DIR
    
    if command -v iverilog &> /dev/null; then
        # Using iverilog
        iverilog -I$RTL_DIR -o $SIM_DIR/test_$tb_name \
                 $RTL_DIR/defines.v \
                 $RTL_DIR/prenorm_unit.v \
                 $RTL_DIR/log_unit.v \
                 $RTL_DIR/norm_unit.v \
                 $RTL_DIR/mbs_softmax_top.v \
                 $TB_DIR/test_utilities.v \
                 $tb_file 2>&1 | tee -a $output_file
        
        vvp $SIM_DIR/test_$tb_name >> $output_file 2>&1
        
    elif command -v vlog &> /dev/null && command -v vsim &> /dev/null; then
        # Using ModelSim/QuestaSim
        vlog -work work -I$RTL_DIR \
             $RTL_DIR/defines.v \
             $RTL_DIR/prenorm_unit.v \
             $RTL_DIR/log_unit.v \
             $RTL_DIR/norm_unit.v \
             $RTL_DIR/mbs_softmax_top.v \
             $TB_DIR/test_utilities.v \
             $tb_file >> $output_file 2>&1
        
        vsim -c -do "run -all; quit" ${tb_name} >> $output_file 2>&1
        
    else
        echo -e "${RED}[ERROR]${NC} No simulation tool found (install iverilog or ModelSim)"
        FAILED_TESTS=$((FAILED_TESTS + 1))
        return 1
    fi
    
    # Check for PASS/FAIL
    if grep -q "\[PASS\]" $output_file; then
        echo -e "${GREEN}[PASS]${NC} $tb_name completed"
        PASSED_TESTS=$((PASSED_TESTS + 1))
        return 0
    else
        echo -e "${RED}[FAIL]${NC} $tb_name failed"
        FAILED_TESTS=$((FAILED_TESTS + 1))
        return 1
    fi
}

# ============================================================================
# Run All Testbenches
# ============================================================================

echo -e "${YELLOW}Running Individual Testbenches:${NC}\n"

run_testbench "tb_prenorm_unit"
run_testbench "tb_log_unit"
run_testbench "tb_norm_unit"
run_testbench "tb_mbs_softmax_top"

# ============================================================================
# Print Summary
# ============================================================================

echo ""
echo -e "${YELLOW}========================================${NC}"
echo -e "${YELLOW}TEST SUMMARY${NC}"
echo -e "${YELLOW}========================================${NC}"
echo -e "Total Tests:  $TOTAL_TESTS"
echo -e "Passed:       ${GREEN}$PASSED_TESTS${NC}"
echo -e "Failed:       ${RED}$FAILED_TESTS${NC}"

if [ $TOTAL_TESTS -gt 0 ]; then
    PASS_RATE=$((PASSED_TESTS * 100 / TOTAL_TESTS))
    echo -e "Pass Rate:    ${GREEN}$PASS_RATE%${NC}"
fi

echo -e "${YELLOW}========================================${NC}\n"

# ============================================================================
# Generate Report
# ============================================================================

REPORT_FILE="$RESULTS_DIR/SUMMARY.txt"
cat > $REPORT_FILE << EOF
================================================================================
MBS SOFTMAX TEST SUMMARY REPORT
Generated: $(date)
================================================================================

Test Results:
  Total Tests:    $TOTAL_TESTS
  Passed:         $PASSED_TESTS
  Failed:         $FAILED_TESTS

EOF

if [ $FAILED_TESTS -eq 0 ]; then
    echo -e "${GREEN}✓ ALL TESTS PASSED!${NC}"
    echo "Status: SUCCESS" >> $REPORT_FILE
else
    echo -e "${RED}✗ SOME TESTS FAILED${NC}"
    echo "Status: FAILURE" >> $REPORT_FILE
    echo ""
    echo "Failed Tests:" >> $REPORT_FILE
fi

cat >> $REPORT_FILE << EOF

Detailed Results:
  See individual log files in this directory for details.

================================================================================
EOF

echo -e "\nReport saved to: $REPORT_FILE"

# ============================================================================
# Cleanup
# ============================================================================

# Optional: Cleanup simulation artifacts (uncomment if desired)
# rm -f $SIM_DIR/test_* $SIM_DIR/*.vvp

# ============================================================================
# Exit with appropriate code
# ============================================================================

if [ $FAILED_TESTS -eq 0 ]; then
    exit 0
else
    exit 1
fi

# ============================================================================
# End of run_all_tests.sh
# ============================================================================
