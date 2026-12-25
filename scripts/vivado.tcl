# Run from project root. Optional -tclargs <part> overrides the example target.
set part xc7a35tcpg236-1
if {$argc > 0} {set part [lindex $argv 0]}
file mkdir results
foreach q {1 3} {
    create_project -in_memory -part $part
    read_verilog -sv rtl/trellis64.sv
    synth_design -top trellis64 -part $part -generic Q=$q -mode out_of_context
    create_clock -name core_clk -period 10.000 [get_ports clk]
    opt_design
    place_design
    route_design
    report_utilization -file results/vivado_util_Q$q.rpt
    report_timing_summary -report_unconstrained -file results/vivado_time_Q$q.rpt
    report_route_status -file results/vivado_route_Q$q.rpt
    close_project
}
