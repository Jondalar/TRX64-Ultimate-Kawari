# U25: out-of-context synthesis of Kawari v1.20's vicii, one configuration per run (argv 0 = cfg dir name)
set cfg [lindex $argv 0]
set_part xc7a50tfgg484-1
set hdl /w/hdl
file mkdir /w/run_$cfg
cd /w/run_$cfg
foreach f [glob $hdl/*.bin] { file copy -force $f . }
set srcs {}
foreach f [glob $hdl/*.v] { if {[lsearch -exact {pll_drp.v hires_dvi_sync.v hires_dvi_sync_legacy.v hires_dvi_sync_scaled.v registers_scaled.v} [file tail $f]] < 0} { lappend srcs $f } }
read_verilog -sv $srcs
synth_design -top vicii -mode out_of_context -include_dirs [list /w/cfg_$cfg $hdl] -flatten_hierarchy rebuilt
report_utilization -file util.rpt
report_utilization -hierarchical -hierarchical_depth 3 -file util_hier.rpt
