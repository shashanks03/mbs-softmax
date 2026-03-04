#===============================================================================
# File: mbs.sdc
# Description: Synopsys Design Constraints for MBS Softmax Accelerator
# Target: Vivado / Quartus / Synopsys
# Date: 2025
#===============================================================================

# ============================================================================
# 1. CLOCK DEFINITIONS
# ============================================================================

# Main system clock
create_clock -name clk -period 2.0 -waveform {0 1.0} [get_ports clk]

# Clock uncertainty (process, voltage, temperature variations)
set_clock_uncertainty 0.15 [get_clocks clk]

# ============================================================================
# 2. INPUT DELAYS (from external pins)
# ============================================================================

# Input data arrival time (relative to clock)
set_input_delay -clock clk -max 0.5 [get_ports input_data*]
set_input_delay -clock clk -min 0.1 [get_ports input_data*]

# Input control signals
set_input_delay -clock clk -max 0.5 [get_ports input_valid]
set_input_delay -clock clk -min 0.1 [get_ports input_valid]
set_input_delay -clock clk -max 0.5 [get_ports output_ready]
set_input_delay -clock clk -min 0.1 [get_ports output_ready]

# ============================================================================
# 3. OUTPUT DELAYS (to external pins)
# ============================================================================

# Output data and control signals
set_output_delay -clock clk -max 0.8 [get_ports output_prob*]
set_output_delay -clock clk -min -0.2 [get_ports output_prob*]

set_output_delay -clock clk -max 0.8 [get_ports output_valid]
set_output_delay -clock clk -min -0.2 [get_ports output_valid]

set_output_delay -clock clk -max 0.8 [get_ports input_ready]
set_output_delay -clock clk -min -0.2 [get_ports input_ready]

# Error and status signals
set_output_delay -clock clk -max 0.8 [get_ports error_flag]
set_output_delay -clock clk -min -0.2 [get_ports error_flag]

set_output_delay -clock clk -max 0.8 [get_ports error_code*]
set_output_delay -clock clk -min -0.2 [get_ports error_code*]

# ============================================================================
# 4. TIMING CONSTRAINTS
# ============================================================================

# Setup time requirement
set_max_delay 2.0 -from [get_ports input_*] -to [get_ports output_*]

# Propagation delay through pipeline
# 11 cycles latency, so up to 22 ns (11 * 2.0 ns)
set_max_delay 22.0 -from [get_ports input_data*] -to [get_ports output_prob*]

# Hold time requirement
set_min_delay 0.0 -from [get_ports input_*] -to [get_ports output_*]

# ============================================================================
# 5. CLOCK-TO-OUTPUT TIMING
# ============================================================================

# All outputs must be stable before next clock
# Typical: 60% of clock period
set_max_delay 1.2 [get_ports output_prob*]
set_max_delay 1.2 [get_ports output_valid]
set_max_delay 1.2 [get_ports input_ready]

# ============================================================================
# 6. RESET CONSTRAINTS
# ============================================================================

# Asynchronous reset - no timing constraints
set_false_path -to [get_ports rst_n]

# ============================================================================
# 7. FALSE PATHS (No timing requirement)
# ============================================================================

# Debug signals - not critical path
set_false_path -to [get_ports current_stage*]
set_false_path -to [get_ports debug_max_val*]
set_false_path -to [get_ports debug_sum_val*]
set_false_path -to [get_ports perf_cycle_count*]
set_false_path -to [get_ports perf_trans_count*]

# ============================================================================
# 8. MULTICYCLE PATHS
# ============================================================================

# Pipeline stages can be 2-4 cycles internally
# Allow 4 cycles for complex operations
set_multicycle_path 4 -from [get_pins prenorm_unit/output_reg*] \
                         -to [get_pins log_unit/input_reg*]

# ============================================================================
# 9. AREA AND POWER CONSTRAINTS
# ============================================================================

# Optimize for area after meeting timing
set_max_area 0 ; # Let tool decide

# Power optimization
set_preference ConstraintPreferenceMaxDelay

# ============================================================================
# 10. SYNTHESIS DIRECTIVES (Tool-specific)
# ============================================================================

# For Vivado:
# set_property ASYNC_REG TRUE [get_cells rst_sync_reg*]
# set_property IOB TRUE [get_ports input_data*]

# For Quartus:
# set_instance_assignment -name ALTERA_CHIP_PIN_LATCH ON -to output_valid

# For Synopsys DC:
# set_host_options -max_cores 4
# set_app_var pack_parallel_effort high

# ============================================================================
# 11. OPERATING CONDITIONS
# ============================================================================

# Temperature: 0-85°C (functional range)
# Voltage: ±10% nominal

# FPGA: 3.3V I/O, 1.2V core
# ASIC: 1.2V nominal (±10%)

# ============================================================================
# 12. SIMULATION CONSTRAINTS
# ============================================================================

# Setup time for functional simulation
set_min_delay 0.2 -from [get_ports *] -to [all_registers]

# Propagation delay through combinational logic
set_max_delay 1.5 [all_registers]

# ============================================================================
# 13. DESIGN RULE CHECKS (DRC)
# ============================================================================

# No latches allowed (all sequential logic must be flip-flops)
set_prohibit_latches

# Maximum fanout per net
set_max_fanout 256 [get_designs *]

# Maximum capacitance per net
# set_max_capacitance 2.0 [all_nets]

# ============================================================================
# 14. CROSS-DOMAIN CLOCK HANDLING
# ============================================================================

# Only single clock domain in this design
# If multiple clocks added in future:
# set_false_path -from [get_clocks clk1] -to [get_clocks clk2]

# ============================================================================
# 15. I/O STANDARDS (for specific platforms)
# ============================================================================

# FPGA (Xilinx 7-Series)
# set_property IOSTANDARD LVCMOS33 [get_ports *]
# set_property DRIVE 12 [get_ports output_*]
# set_property SLEW FAST [get_ports output_*]

# ASIC (90nm Standard Cell)
# set_input_drive 0.3 [get_ports input_*]
# set_output_load 0.05 [get_ports output_*]

# ============================================================================
# 16. TIMING OPTIMIZATION
# ============================================================================

# Optimize for timing closure
set_option -keep_temporal_sdc_information true

# Report timing paths
report_timing -num_paths 10 -max_paths 10

# ============================================================================
# End of mbs.sdc
# ============================================================================
