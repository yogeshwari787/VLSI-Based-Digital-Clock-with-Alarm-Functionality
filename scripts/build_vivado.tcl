# ==============================================================================
# Vivado build script for VLSI Digital Clock with Alarm Functionality
# Target: Digilent Nexys A7-100T
# ==============================================================================

# Define project name and paths
set project_name "clock_alarm"
set output_dir "vivado_project"
set rtl_dir "../rtl"
set constraint_file "../constraints/nexys_a7.xdc"
set part_number "xc7a100tcsg324-1"

# Create output directory
file mkdir $output_dir

# Create a project in memory (non-project flow)
# Alternatively, create a standard project if GUI usage is expected later
create_project -force -part $part_number $project_name $output_dir

# Add Verilog sources
add_files [glob $rtl_dir/*.v]

# Add constraints
add_files -fileset constrs_1 $constraint_file

# Synthesis
synth_design -top top -part $part_number

# Write synthesis checkpoint
write_checkpoint -force $output_dir/post_synth.dcp

# Report post-synthesis utilization
report_utilization -file $output_dir/post_synth_util.rpt

# Implementation (Placement)
place_design

# Implementation (Routing)
route_design

# Write routing checkpoint
write_checkpoint -force $output_dir/post_route.dcp

# Report timing and utilization after routing
report_timing_summary -file $output_dir/post_route_timing.rpt
report_utilization -file $output_dir/post_route_util.rpt

# Generate Bitstream
write_bitstream -force $output_dir/${project_name}.bit

puts "=============================================================================="
puts "Vivado build completed successfully."
puts "Bitstream generated at $output_dir/${project_name}.bit"
puts "=============================================================================="
