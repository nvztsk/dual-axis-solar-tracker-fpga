# ==============================================================================
# Vivado Project Creation Script - Dual-Axis Solar Tracking System (Basys 3, VHDL)
# Usage: Run the following command in the Xilinx Vivado Tcl Console:
#   source <path-to-repo>/create_project.tcl
# ==============================================================================

set script_dir [file dirname [file normalize [info script]]]
set proj_name  "solar_tracker_vivado"
set proj_dir   "$script_dir/$proj_name"
set part_name  "xc7a35tcpg236-1"

create_project $proj_name $proj_dir -part $part_name -force
set_property target_language VHDL [current_project]
set_property simulator_language VHDL [current_project]

# Design Sources (.vhd)
add_files -fileset sources_1 [list \
    "$script_dir/src/sync_debounce.vhd" \
    "$script_dir/src/clock_enable_gen.vhd" \
    "$script_dir/src/control_fsm.vhd" \
    "$script_dir/src/direction_logic.vhd" \
    "$script_dir/src/axis_counter.vhd" \
    "$script_dir/src/servo_pwm.vhd" \
    "$script_dir/src/seven_seg_driver.vhd" \
    "$script_dir/src/lcd16x2_driver.vhd" \
    "$script_dir/src/solar_tracker_top.vhd" \
]

# Constraints (.xdc)
add_files -fileset constrs_1 [list \
    "$script_dir/constrs/basys3_solar_tracker.xdc" \
]

# Simulation Sources (VHDL Testbenches)
add_files -fileset sim_1 [list \
    "$script_dir/sim/tb_servo_pwm.vhd" \
    "$script_dir/sim/tb_solar_tracker_top.vhd" \
]

# Set top-level entities
set_property top solar_tracker_top [current_fileset]
set_property top tb_solar_tracker_top [get_filesets sim_1]

update_compile_order -fileset sources_1
update_compile_order -fileset sim_1

puts "=================================================================="
puts "VHDL Project successfully created at: $proj_dir"
puts "Top Entity : solar_tracker_top"
puts "Sim Top    : tb_solar_tracker_top"
puts "=================================================================="
