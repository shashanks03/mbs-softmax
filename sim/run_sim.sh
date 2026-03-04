#!/bin/bash

# ============================================================================
# File: run_sim.sh
# Description: Individual simulation runner for MBS testbenches
# Author: MBS Implementation Team
# Date: 2025
# ============================================================================

# Usage: ./run_sim.sh [testbench_name] [simulator]
# Example: ./run_sim.sh tb_prenorm_unit iverilog
#          ./run_sim.sh tb_log_unit modelsim

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
RTL_DIR="$PROJECT_ROOT/rtl"
TB_DIR="$PROJECT_ROOT/testbench"
SIM_DIR="$SCRIPT_DIR"

# Color codes
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# ============================================================================
# Helper Functions
# ============================================================================

print_usage() {
    cat << EOF
Usage: $0 [OPTIONS]

OPTIONS:
    -t, --testbench TB_NAME     Testbench to run (default: tb_mbs_softmax_top)
    -s, --simulator SIM         Simulator: iverilog|modelsim (default: iverilog)
    -w, --waveform              Generate waveform file
    -v, --verbose               Verbose output
    -h, --help                  Print this help message

AVAILABLE TESTBENCHES:
    - tb_prenorm_unit
    - tb_log_unit
    - tb_norm_unit
    - tb_mbs_softmax_top

SIMULATORS:
    - iverilog  : Open-source Verilog simulator
    - modelsim  : Mentor ModelSim simulator

EXAMPLES:
    $0 --testbench tb_prenorm_unit --simulator iverilog
    $0 -t tb_log_unit -s modelsim --waveform
    $0 --verbose

EOF
}

# ============================================================================
# Parse Command Line Arguments
# ============================================================================

TESTBENCH="tb_mbs_softmax_top"
SIMULATOR="iverilog"
WAVEFORM=false
VERBOSE=false

while [[ $# -gt 0 ]]; do
    case $1 in
        -t|--testbench)
            TESTBENCH="$2"
            shift 2
            ;;
        -s|--simulator)
            SIMULATOR="$2"
            shift 2
            ;;
        -w|--waveform)
            WAVEFORM=true
            shift
            ;;
        -v|--verbose)
            VERBOSE=true
            shift
            ;;
        -h|--help)
            print_usage
            exit 0
            ;;
        *)
            echo -e "${RED}Unknown option: $1${NC}"
            print_usage
            exit 1
            ;;
    esac
done

# ============================================================================
# Validate Inputs
# ============================================================================

TB_FILE="$TB_DIR/${TESTBENCH}.v"

if [ ! -f "$TB_FILE" ]; then
    echo -e "${RED}Error: Testbench not found: $TB_FILE${NC}"
    exit 1
fi

# ============================================================================
# Create simulation directory
# ============================================================================

mkdir -p $SIM_DIR/work
cd $SIM_DIR

# ============================================================================
# Run with iverilog
# ============================================================================

if [ "$SIMULATOR" = "iverilog" ]; then
    echo -e "${YELLOW}========================================${NC}"
    echo -e "${YELLOW}MBS Softmax - Testbench Simulation${NC}"
    echo -e "${YELLOW}========================================${NC}"
    echo -e "Testbench:   ${BLUE}$TESTBENCH${NC}"
    echo -e "Simulator:   ${BLUE}iverilog${NC}"
    echo -e "Verbose:     ${BLUE}$VERBOSE${NC}"
    echo -e "Waveform:    ${BLUE}$WAVEFORM${NC}"
    echo -e "${YELLOW}========================================${NC}\n"
    
    echo -e "${YELLOW}[1/3] Compiling...${NC}"
    
    COMPILE_OPTS="-I$RTL_DIR"
    if [ "$VERBOSE" = true ]; then
        COMPILE_OPTS="$COMPILE_OPTS -v"
    fi
    
    if [ "$WAVEFORM" = true ]; then
        COMPILE_OPTS="$COMPILE_OPTS -DDUMP_WAVEFORM"
    fi
    
    iverilog $COMPILE_OPTS \
        -o $SIM_DIR/test_${TESTBENCH} \
        $RTL_DIR/defines.v \
        $RTL_DIR/prenorm_unit.v \
        $RTL_DIR/log_unit.v \
        $RTL_DIR/norm_unit.v \
        $RTL_DIR/mbs_softmax_top.v \
        $TB_DIR/test_utilities.v \
        $TB_FILE
    
    if [ $? -eq 0 ]; then
        echo -e "${GREEN}✓ Compilation successful${NC}\n"
    else
        echo -e "${RED}✗ Compilation failed${NC}"
        exit 1
    fi
    
    echo -e "${YELLOW}[2/3] Running simulation...${NC}\n"
    
    vvp $SIM_DIR/test_${TESTBENCH}
    
    if [ $? -eq 0 ]; then
        echo -e "\n${GREEN}✓ Simulation completed${NC}\n"
    else
        echo -e "\n${RED}✗ Simulation failed${NC}"
        exit 1
    fi
    
    if [ "$WAVEFORM" = true ] && [ -f "dump.vcd" ]; then
        echo -e "${YELLOW}[3/3] Waveform generated${NC}"
        echo -e "Location: ${BLUE}$SIM_DIR/dump.vcd${NC}\n"
        echo -e "To view waveform: gtkwave $SIM_DIR/dump.vcd"
    fi

# ============================================================================
# Run with ModelSim
# ============================================================================

elif [ "$SIMULATOR" = "modelsim" ]; then
    echo -e "${YELLOW}========================================${NC}"
    echo -e "${YELLOW}MBS Softmax - Testbench Simulation${NC}"
    echo -e "${YELLOW}========================================${NC}"
    echo -e "Testbench:   ${BLUE}$TESTBENCH${NC}"
    echo -e "Simulator:   ${BLUE}ModelSim${NC}"
    echo -e "Verbose:     ${BLUE}$VERBOSE${NC}"
    echo -e "Waveform:    ${BLUE}$WAVEFORM${NC}"
    echo -e "${YELLOW}========================================${NC}\n"
    
    # Check if ModelSim is available
    if ! command -v vlog &> /dev/null; then
        echo -e "${RED}Error: ModelSim not found in PATH${NC}"
        echo "Please install ModelSim or use iverilog simulator"
        exit 1
    fi
    
    echo -e "${YELLOW}[1/3] Compiling with vlog...${NC}"
    
    vlog -work $SIM_DIR/work -I$RTL_DIR \
        $RTL_DIR/defines.v \
        $RTL_DIR/prenorm_unit.v \
        $RTL_DIR/log_unit.v \
        $RTL_DIR/norm_unit.v \
        $RTL_DIR/mbs_softmax_top.v \
        $TB_DIR/test_utilities.v \
        $TB_FILE
    
    if [ $? -eq 0 ]; then
        echo -e "${GREEN}✓ Compilation successful${NC}\n"
    else
        echo -e "${RED}✗ Compilation failed${NC}"
        exit 1
    fi
    
    echo -e "${YELLOW}[2/3] Running simulation with vsim...${NC}\n"
    
    if [ "$WAVEFORM" = true ]; then
        vsim -c -work $SIM_DIR/work \
            -do "add wave *; run -all; exit" \
            $TESTBENCH
    else
        vsim -c -work $SIM_DIR/work \
            -do "run -all; exit" \
            $TESTBENCH
    fi
    
    if [ $? -eq 0 ]; then
        echo -e "\n${GREEN}✓ Simulation completed${NC}\n"
    else
        echo -e "\n${RED}✗ Simulation failed${NC}"
        exit 1
    fi
    
    if [ "$WAVEFORM" = true ]; then
        echo -e "${YELLOW}[3/3] Waveform available${NC}"
        echo -e "To view: vsim -view $SIM_DIR/work/vsim.wdb"
    fi

else
    echo -e "${RED}Error: Unknown simulator '$SIMULATOR'${NC}"
    echo "Supported simulators: iverilog, modelsim"
    exit 1
fi

echo -e "${YELLOW}========================================${NC}"
echo -e "${GREEN}Simulation Complete${NC}"
echo -e "${YELLOW}========================================${NC}\n"

exit 0

# ============================================================================
# End of run_sim.sh
# ============================================================================
