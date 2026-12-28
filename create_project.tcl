# ==============================================================================
# Vivado Project Creation Script - Dual-Axis Solar Tracking System (Basys 3)
# Usage: Run the following command in the Xilinx Vivado Tcl Console:
#   source <path-to-repo>/create_project.tcl
# ==============================================================================

set script_dir [file dirname [file normalize [info script]]]
set proj_name  "solar_tracker_vivado"
set proj_dir   "$script_dir/$proj_name"
set part_name  "xc7a35tcpg236-1"

create_project $proj_name $proj_dir -part $part_name -force

# Design Sources (.v)
add_files -fileset sources_1 [list \
    "$script_dir/src/sync_debounce.v" \
    "$script_dir/src/clock_enable_gen.v" \
    "$script_dir/src/control_fsm.v" \
    "$script_dir/src/direction_logic.v" \
    "$script_dir/src/axis_counter.v" \
    "$script_dir/src/servo_pwm.v" \
    "$script_dir/src/seven_seg_driver.v" \
    "$script_dir/src/lcd16x2_driver.v" \
    "$script_dir/src/solar_tracker_top.v" \
]

# Constraints (.xdc)
add_files -fileset constrs_1 [list \
    "$script_dir/constrs/basys3_solar_tracker.xdc" \
]

# Simulation Sources (Testbenches)
add_files -fileset sim_1 [list \
    "$script_dir/sim/tb_servo_pwm.v" \
    "$script_dir/sim/tb_solar_tracker_top.v" \
]

# Set top-level modules
set_property top solar_tracker_top [current_fileset]
set_property top tb_solar_tracker_top [get_filesets sim_1]

update_compile_order -fileset sources_1
update_compile_order -fileset sim_1

puts "=================================================================="
puts "Project successfully created at: $proj_dir"
puts "Top Module : solar_tracker_top"
puts "Sim Top    : tb_solar_tracker_top"
puts "=================================================================="
