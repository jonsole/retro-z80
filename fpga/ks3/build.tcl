# retro-z80: the Vivado build for the KS3 (non-project batch mode; issue
# #121). From fpga/ks2/build.tcl. Run through build.sh:
#   vivado -mode batch -source build.tcl -tclargs <repo root> <build dir>
# build.sh has put boot.hex in the build folder.

set root   [file normalize [lindex $argv 0]]
set out    [file normalize [lindex $argv 1]]
set part   xc7a35tcsg324-2
set rtl    $root/fpga/rtl
set hw     $root/fpga/retro-hw

cd $out
set_part $part

read_verilog [list \
    $root/fpga/third_party/tv80/tv80_core.v $root/fpga/third_party/tv80/tv80_alu.v \
    $root/fpga/third_party/tv80/tv80_mcode.v $root/fpga/third_party/tv80/tv80_reg.v \
    $rtl/z80_cpu.v $rtl/cpu_cen.v $rtl/bus_if.v $rtl/dbgunit.v $rtl/mmu.v $rtl/intpages.v \
    $rtl/bootrom.v $rtl/serial.v $rtl/sysregs.v $rtl/intc.v $rtl/bpldma.v $rtl/sprites.v $rtl/video.v $rtl/copper.v $rtl/dmx.v $rtl/geom.v $rtl/timers.v \
    $rtl/ps2kb.v $rtl/ps2map.v $rtl/keys.v $rtl/joy.v $rtl/audio.v $rtl/sdcard.v \
    $rtl/retroz80.v $root/fpga/ks3/top_ks3.v \
    $rtl/platform/artix7/ks3_clocks.v $rtl/platform/artix7/vga_out.v $hw/platform/artix7/hdmi_out.v \
    $hw/platform/artix7/oddr.v ] [lsearch -all -inline -not [glob $hw/rtl/*.v] */geom.v]
# (retro-hw's geom.v is left out until it replaces ours: issue #108)
read_xdc $root/fpga/ks3/ks3.xdc

# tv80 counts R and drives rfsh_n only with TV80_REFRESH (spec 1)
synth_design -top top_ks3 -include_dirs $rtl -verilog_define TV80_REFRESH
write_checkpoint -force post_synth.dcp
report_utilization -file utilization_synth.txt

# As the KS2's: the harder directives, and physical optimisation once more
# after routing if a path is still short
opt_design
place_design -directive ExtraTimingOpt
phys_opt_design -directive AggressiveExplore
route_design -directive Explore
if {[get_property SLACK [get_timing_paths -max_paths 1 -nworst 1 -setup]] < 0} {
    phys_opt_design -directive AggressiveExplore
}
write_checkpoint -force post_route.dcp

report_utilization     -file utilization.txt
report_utilization     -hierarchical -file utilization_hier.txt
report_timing_summary  -file timing.txt -max_paths 20
report_clock_interaction -file clocks.txt
report_clocks          -file clock_list.txt
report_drc             -file drc.txt
report_io              -file io.txt

set wns [get_property SLACK [get_timing_paths -max_paths 1 -nworst 1 -setup]]
set whs [get_property SLACK [get_timing_paths -max_paths 1 -nworst 1 -hold]]
puts "retro-z80: worst setup slack $wns ns, worst hold slack $whs ns"

write_bitstream -force retroz80_ks3.bit
# A raw image for the configuration flash (as a Next core, later; not used yet)
write_cfgmem -force -format bin -interface SPIx4 -size 16 \
    -loadbit "up 0x0 retroz80_ks3.bit" -file retroz80_ks3.bin

if {$wns < 0 || $whs < 0} {
    puts "retro-z80: TIMING NOT MET (see timing.txt)"
    exit 2
}
puts "retro-z80: build done, timing met"
