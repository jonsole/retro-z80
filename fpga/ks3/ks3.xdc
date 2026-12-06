# retro-z80 on the ZX Spectrum Next KS3 (issue 5): XC7A35T-2CSG324, the
# full machine (issue #121). Pin locations, I/O standards and drive from the
# Next's own zxnext_pins_issue5.xdc
# (https://gitlab.com/SpectrumNext/ZX_Spectrum_Next_FPGA, cores/zxnext/src),
# as are the configuration settings. Made from fpga/ks2's three files
# (ks2.xdc, ks2_clocks.xdc, ks2_machine.xdc); issue 5 differs from issue 4
# only in the PS/2 pins, the SRAM address lines and VGA. The rest are
# pulled up.

# ---- configuration, as the Next's (SPI flash, 4 bits wide, 32-bit addresses)
set_property CFGBVS VCCO [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]
set_property CONFIG_MODE SPIx4 [current_design]
set_property BITSTREAM.CONFIG.SPI_BUSWIDTH 4 [current_design]
set_property BITSTREAM.CONFIG.SPI_32BIT_ADDR YES [current_design]
set_property BITSTREAM.CONFIG.SPI_FALL_EDGE YES [current_design]
set_property BITSTREAM.CONFIG.CONFIGRATE 40 [current_design]
set_property BITSTREAM.CONFIG.CONFIGFALLBACK DISABLE [current_design]
set_property BITSTREAM.CONFIG.NEXT_CONFIG_REBOOT DISABLE [current_design]
set_property BITSTREAM.CONFIG.INITPIN PULLNONE [current_design]
set_property BITSTREAM.CONFIG.M0PIN PULLNONE [current_design]
set_property BITSTREAM.CONFIG.M1PIN PULLNONE [current_design]
set_property BITSTREAM.CONFIG.M2PIN PULLNONE [current_design]
set_property BITSTREAM.CONFIG.PROGPIN PULLNONE [current_design]
set_property BITSTREAM.CONFIG.UNUSEDPIN PULLUP [current_design]
set_property BITSTREAM.GENERAL.COMPRESS TRUE [current_design]

# ---- clock
set_property -dict {PACKAGE_PIN T5 IOSTANDARD LVCMOS33} [get_ports clock_50_i]

# ---- VGA: 4 pins per colour at double rate into the ADV7125 (vga_out.v),
# its clocks, syncs
set_property -dict {PACKAGE_PIN K1 IOSTANDARD LVCMOS33} [get_ports {rgb_r_o[0]}]
set_property -dict {PACKAGE_PIN L4 IOSTANDARD LVCMOS33} [get_ports {rgb_r_o[1]}]
set_property -dict {PACKAGE_PIN L3 IOSTANDARD LVCMOS33} [get_ports {rgb_r_o[2]}]
set_property -dict {PACKAGE_PIN L5 IOSTANDARD LVCMOS33} [get_ports {rgb_r_o[3]}]
set_property -dict {PACKAGE_PIN K3 IOSTANDARD LVCMOS33} [get_ports {rgb_g_o[0]}]
set_property -dict {PACKAGE_PIN K5 IOSTANDARD LVCMOS33} [get_ports {rgb_g_o[1]}]
set_property -dict {PACKAGE_PIN K6 IOSTANDARD LVCMOS33} [get_ports {rgb_g_o[2]}]
set_property -dict {PACKAGE_PIN J5 IOSTANDARD LVCMOS33} [get_ports {rgb_g_o[3]}]
set_property -dict {PACKAGE_PIN J3 IOSTANDARD LVCMOS33} [get_ports {rgb_b_o[0]}]
set_property -dict {PACKAGE_PIN J4 IOSTANDARD LVCMOS33} [get_ports {rgb_b_o[1]}]
set_property -dict {PACKAGE_PIN H4 IOSTANDARD LVCMOS33} [get_ports {rgb_b_o[2]}]
set_property -dict {PACKAGE_PIN G3 IOSTANDARD LVCMOS33} [get_ports {rgb_b_o[3]}]
set_property -dict {PACKAGE_PIN A3 IOSTANDARD LVCMOS33} [get_ports vgaclk_o]
set_property -dict {PACKAGE_PIN C2 IOSTANDARD LVCMOS33} [get_ports vgaclkn_o]
set_property -dict {PACKAGE_PIN A13 IOSTANDARD LVCMOS33} [get_ports hsync_o]
set_property -dict {PACKAGE_PIN B13 IOSTANDARD LVCMOS33} [get_ports vsync_o]
set_property -dict {DRIVE 8 SLEW FAST} [get_ports {rgb_r_o[*] rgb_g_o[*] rgb_b_o[*] vgaclk_o vgaclkn_o}]
set_property DRIVE 8 [get_ports {hsync_o vsync_o}]

# ---- HDMI: TMDS pairs 0 blue, 1 green, 2 red, 3 clock (the N pins follow)
set_property -dict {PACKAGE_PIN E6 IOSTANDARD TMDS_33} [get_ports {hdmi_p_o[0]}]
set_property -dict {PACKAGE_PIN H14 IOSTANDARD TMDS_33} [get_ports {hdmi_p_o[1]}]
set_property -dict {PACKAGE_PIN H6 IOSTANDARD TMDS_33} [get_ports {hdmi_p_o[2]}]
set_property -dict {PACKAGE_PIN C11 IOSTANDARD TMDS_33} [get_ports {hdmi_p_o[3]}]
set_property IOSTANDARD TMDS_33 [get_ports {hdmi_n_o[*]}]

# ---- SRAM (4 MB: 2M x 16, 21 address lines)
set_property -dict {PACKAGE_PIN C1 IOSTANDARD LVCMOS33} [get_ports {ram_addr_o[0]}]
set_property -dict {PACKAGE_PIN D2 IOSTANDARD LVCMOS33} [get_ports {ram_addr_o[1]}]
set_property -dict {PACKAGE_PIN E1 IOSTANDARD LVCMOS33} [get_ports {ram_addr_o[2]}]
set_property -dict {PACKAGE_PIN F3 IOSTANDARD LVCMOS33} [get_ports {ram_addr_o[3]}]
set_property -dict {PACKAGE_PIN E2 IOSTANDARD LVCMOS33} [get_ports {ram_addr_o[4]}]
set_property -dict {PACKAGE_PIN G4 IOSTANDARD LVCMOS33} [get_ports {ram_addr_o[5]}]
set_property -dict {PACKAGE_PIN J2 IOSTANDARD LVCMOS33} [get_ports {ram_addr_o[6]}]
set_property -dict {PACKAGE_PIN N2 IOSTANDARD LVCMOS33} [get_ports {ram_addr_o[7]}]
set_property -dict {PACKAGE_PIN R5 IOSTANDARD LVCMOS33} [get_ports {ram_addr_o[8]}]
set_property -dict {PACKAGE_PIN P5 IOSTANDARD LVCMOS33} [get_ports {ram_addr_o[9]}]
set_property -dict {PACKAGE_PIN R3 IOSTANDARD LVCMOS33} [get_ports {ram_addr_o[10]}]
set_property -dict {PACKAGE_PIN P3 IOSTANDARD LVCMOS33} [get_ports {ram_addr_o[11]}]
set_property -dict {PACKAGE_PIN T3 IOSTANDARD LVCMOS33} [get_ports {ram_addr_o[12]}]
set_property -dict {PACKAGE_PIN P4 IOSTANDARD LVCMOS33} [get_ports {ram_addr_o[13]}]
set_property -dict {PACKAGE_PIN R1 IOSTANDARD LVCMOS33} [get_ports {ram_addr_o[14]}]
set_property -dict {PACKAGE_PIN T1 IOSTANDARD LVCMOS33} [get_ports {ram_addr_o[15]}]
set_property -dict {PACKAGE_PIN R2 IOSTANDARD LVCMOS33} [get_ports {ram_addr_o[16]}]
set_property -dict {PACKAGE_PIN P2 IOSTANDARD LVCMOS33} [get_ports {ram_addr_o[17]}]
set_property -dict {PACKAGE_PIN V2 IOSTANDARD LVCMOS33} [get_ports {ram_addr_o[18]}]
set_property -dict {PACKAGE_PIN R6 IOSTANDARD LVCMOS33} [get_ports {ram_addr_o[19]}]
set_property -dict {PACKAGE_PIN N4 IOSTANDARD LVCMOS33} [get_ports {ram_addr_o[20]}]
set_property -dict {PACKAGE_PIN G2 IOSTANDARD LVCMOS33} [get_ports {ram_data_io[0]}]
set_property -dict {PACKAGE_PIN G1 IOSTANDARD LVCMOS33} [get_ports {ram_data_io[1]}]
set_property -dict {PACKAGE_PIN H2 IOSTANDARD LVCMOS33} [get_ports {ram_data_io[2]}]
set_property -dict {PACKAGE_PIN H1 IOSTANDARD LVCMOS33} [get_ports {ram_data_io[3]}]
set_property -dict {PACKAGE_PIN U1 IOSTANDARD LVCMOS33} [get_ports {ram_data_io[4]}]
set_property -dict {PACKAGE_PIN V1 IOSTANDARD LVCMOS33} [get_ports {ram_data_io[5]}]
set_property -dict {PACKAGE_PIN U2 IOSTANDARD LVCMOS33} [get_ports {ram_data_io[6]}]
set_property -dict {PACKAGE_PIN M3 IOSTANDARD LVCMOS33} [get_ports {ram_data_io[7]}]
set_property -dict {PACKAGE_PIN D3 IOSTANDARD LVCMOS33} [get_ports {ram_data_io[8]}]
set_property -dict {PACKAGE_PIN A5 IOSTANDARD LVCMOS33} [get_ports {ram_data_io[9]}]
set_property -dict {PACKAGE_PIN D4 IOSTANDARD LVCMOS33} [get_ports {ram_data_io[10]}]
set_property -dict {PACKAGE_PIN A6 IOSTANDARD LVCMOS33} [get_ports {ram_data_io[11]}]
set_property -dict {PACKAGE_PIN U9 IOSTANDARD LVCMOS33} [get_ports {ram_data_io[12]}]
set_property -dict {PACKAGE_PIN V6 IOSTANDARD LVCMOS33} [get_ports {ram_data_io[13]}]
set_property -dict {PACKAGE_PIN U7 IOSTANDARD LVCMOS33} [get_ports {ram_data_io[14]}]
set_property -dict {PACKAGE_PIN U3 IOSTANDARD LVCMOS33} [get_ports {ram_data_io[15]}]
set_property -dict {PACKAGE_PIN F4 IOSTANDARD LVCMOS33} [get_ports ram_oe_n_o]
set_property -dict {PACKAGE_PIN M4 IOSTANDARD LVCMOS33} [get_ports ram_we_n_o]
set_property -dict {PACKAGE_PIN F1 IOSTANDARD LVCMOS33} [get_ports ram_cs_n_o]
set_property -dict {PACKAGE_PIN F5 IOSTANDARD LVCMOS33} [get_ports ram_lb_n_o]
set_property -dict {PACKAGE_PIN E3 IOSTANDARD LVCMOS33} [get_ports ram_ub_n_o]
set_property -dict {DRIVE 8 SLEW FAST} [get_ports {ram_addr_o[*] ram_data_io[*] ram_oe_n_o ram_we_n_o ram_cs_n_o ram_lb_n_o ram_ub_n_o}]
set_property PULLUP true [get_ports {ram_data_io[*]}]

# ---- configuration flash, SD cards: deselected
set_property -dict {PACKAGE_PIN L13 IOSTANDARD LVCMOS33 DRIVE 4} [get_ports flash_cs_n_o]
set_property -dict {PACKAGE_PIN N1 IOSTANDARD LVTTL DRIVE 4} [get_ports sd_cs0_n_o]
set_property -dict {PACKAGE_PIN K2 IOSTANDARD LVTTL DRIVE 4} [get_ports sd_cs1_n_o]

# ---- audio, joystick select, keyboard rows, expansion bus RAMCS
set_property -dict {PACKAGE_PIN B4 IOSTANDARD LVCMOS33 DRIVE 16} [get_ports audioext_l_o]
set_property -dict {PACKAGE_PIN A4 IOSTANDARD LVCMOS33 DRIVE 16} [get_ports audioext_r_o]
set_property -dict {PACKAGE_PIN U16 IOSTANDARD LVCMOS33 DRIVE 8 SLEW SLOW} [get_ports audioint_o]
set_property -dict {PACKAGE_PIN V5 IOSTANDARD LVCMOS33 DRIVE 4} [get_ports mic_port_o]
set_property OFFCHIP_TERM NONE [get_ports {audioext_l_o audioext_r_o}]
set_property -dict {PACKAGE_PIN U14 IOSTANDARD LVTTL DRIVE 4} [get_ports joysel_o]
set_property -dict {PACKAGE_PIN J14 IOSTANDARD LVTTL DRIVE 4 PULLUP true} [get_ports {keyb_row_o[0]}]
set_property -dict {PACKAGE_PIN M16 IOSTANDARD LVTTL DRIVE 4 PULLUP true} [get_ports {keyb_row_o[1]}]
set_property -dict {PACKAGE_PIN M13 IOSTANDARD LVTTL DRIVE 4 PULLUP true} [get_ports {keyb_row_o[2]}]
set_property -dict {PACKAGE_PIN N16 IOSTANDARD LVTTL DRIVE 4 PULLUP true} [get_ports {keyb_row_o[3]}]
set_property -dict {PACKAGE_PIN K16 IOSTANDARD LVTTL DRIVE 4 PULLUP true} [get_ports {keyb_row_o[4]}]
set_property -dict {PACKAGE_PIN K15 IOSTANDARD LVTTL DRIVE 4 PULLUP true} [get_ports {keyb_row_o[5]}]
set_property -dict {PACKAGE_PIN K13 IOSTANDARD LVTTL DRIVE 4 PULLUP true} [get_ports {keyb_row_o[6]}]
set_property -dict {PACKAGE_PIN J15 IOSTANDARD LVTTL DRIVE 4 PULLUP true} [get_ports {keyb_row_o[7]}]
set_property -dict {PACKAGE_PIN E17 IOSTANDARD LVCMOS33 DRIVE 4 PULLDOWN true} [get_ports bus_ramcs_io]

# ---- clocks
create_clock -name clk50 -period 20.000 [get_ports clock_50_i]

# The pixel clocks (MMCM 2, 576p and the VGA DAC's delayed clock) and the
# system clock (MMCM 1) come from the
# same oscillator but have no designed phase relation: every signal between
# them goes through a synchroniser (the pattern's heartbeat; VIDCON.EN, the
# start of a frame, resets) or is a setting that only changes between lines
# (BGCOLOR) or is sampled until two samples agree (the beam line; spec 4,
# section 3.1), or is read raw on purpose: a layer's CTRL0.TRANSP and
# CTRL1.PALOFS go to layer_pix live, and one pixel may show a mix of old
# and new bits (retro-hw's layer_pix spec, section 4.4)
set_clock_groups -asynchronous \
    -group [get_clocks -of_objects [get_pins clocks/mmcm_sys/CLKOUT*]] \
    -group [get_clocks -of_objects [get_pins clocks/mmcm_pix/CLKOUT*]]

# ---- buttons (active low, pulled up)
set_property -dict {PACKAGE_PIN V9 IOSTANDARD LVCMOS33 PULLUP true} [get_ports btn_reset_n_i]
set_property -dict {PACKAGE_PIN T8 IOSTANDARD LVCMOS33 PULLUP true} [get_ports btn_multiface_n_i]
set_property -dict {PACKAGE_PIN T9 IOSTANDARD LVCMOS33 PULLUP true} [get_ports btn_divmmc_n_i]

# ---- accelerator port: the FT232H (provisional, as retro68k's KS3 build;
# spec 10, open point U2)
#   accel_io[7:0] D7-D0, [8] RXF#, [9] TXE#, [10] RD#, [11] WR#, [12] SIWU#
set_property -dict {PACKAGE_PIN H15 IOSTANDARD LVCMOS33} [get_ports {accel_io[0]}]
set_property -dict {PACKAGE_PIN G16 IOSTANDARD LVCMOS33} [get_ports {accel_io[1]}]
set_property -dict {PACKAGE_PIN R18 IOSTANDARD LVCMOS33} [get_ports {accel_io[2]}]
set_property -dict {PACKAGE_PIN P17 IOSTANDARD LVCMOS33} [get_ports {accel_io[3]}]
set_property -dict {PACKAGE_PIN P18 IOSTANDARD LVCMOS33} [get_ports {accel_io[4]}]
set_property -dict {PACKAGE_PIN F14 IOSTANDARD LVCMOS33} [get_ports {accel_io[5]}]
set_property -dict {PACKAGE_PIN F16 IOSTANDARD LVCMOS33} [get_ports {accel_io[6]}]
set_property -dict {PACKAGE_PIN G18 IOSTANDARD LVCMOS33} [get_ports {accel_io[7]}]
set_property -dict {PACKAGE_PIN H17 IOSTANDARD LVCMOS33} [get_ports {accel_io[8]}]
set_property -dict {PACKAGE_PIN H16 IOSTANDARD LVCMOS33} [get_ports {accel_io[9]}]
set_property -dict {PACKAGE_PIN N15 IOSTANDARD LVCMOS33} [get_ports {accel_io[10]}]
set_property -dict {PACKAGE_PIN J17 IOSTANDARD LVCMOS33} [get_ports {accel_io[11]}]
set_property -dict {PACKAGE_PIN F15 IOSTANDARD LVCMOS33} [get_ports {accel_io[12]}]
# accel_io[13]: PI#, held low by a Raspberry Pi in the socket (top_ks3.v)
set_property -dict {PACKAGE_PIN E16 IOSTANDARD LVCMOS33} [get_ports {accel_io[13]}]
set_property DRIVE 4 [get_ports {accel_io[*]}]
set_property PULLUP true [get_ports {accel_io[*]}]      ;# RXF# and TXE# read 'not ready' with no module

# ---- input (issue #19, spec 12). The keyboard rows (open drain, pulled up)
# and joysel_o are above.
# PS/2 keyboard: open collector, pulled up (the Next: DRIVE 16, no
# termination)
set_property -dict {PACKAGE_PIN N5 IOSTANDARD LVCMOS33 DRIVE 16 PULLUP true} [get_ports ps2_clk_io]
set_property -dict {PACKAGE_PIN N6 IOSTANDARD LVCMOS33 DRIVE 16 PULLUP true} [get_ports ps2_data_io]
set_property OFFCHIP_TERM NONE [get_ports {ps2_clk_io ps2_data_io}]
# Membrane columns, pulled up (low = a key in the driven row)
set_property -dict {PACKAGE_PIN R8  IOSTANDARD LVTTL PULLUP true} [get_ports {keyb_col_i[0]}]
set_property -dict {PACKAGE_PIN R7  IOSTANDARD LVTTL PULLUP true} [get_ports {keyb_col_i[1]}]
set_property -dict {PACKAGE_PIN T6  IOSTANDARD LVTTL PULLUP true} [get_ports {keyb_col_i[2]}]
set_property -dict {PACKAGE_PIN V7  IOSTANDARD LVTTL PULLUP true} [get_ports {keyb_col_i[3]}]
set_property -dict {PACKAGE_PIN U6  IOSTANDARD LVTTL PULLUP true} [get_ports {keyb_col_i[4]}]
set_property -dict {PACKAGE_PIN T18 IOSTANDARD LVTTL PULLUP true} [get_ports {keyb_col_i[5]}]
set_property -dict {PACKAGE_PIN R17 IOSTANDARD LVTTL PULLUP true} [get_ports {keyb_col_i[6]}]
# Joysticks: the multiplexer's outputs (active low; weak pull-ups added
# here, the Next has none) and pin 7, the Mega Drive select
set_property -dict {PACKAGE_PIN T13 IOSTANDARD LVTTL PULLUP true} [get_ports joyp1_i]
set_property -dict {PACKAGE_PIN R12 IOSTANDARD LVTTL PULLUP true} [get_ports joyp2_i]
set_property -dict {PACKAGE_PIN V16 IOSTANDARD LVTTL PULLUP true} [get_ports joyp3_i]
set_property -dict {PACKAGE_PIN U17 IOSTANDARD LVTTL PULLUP true} [get_ports joyp4_i]
set_property -dict {PACKAGE_PIN V15 IOSTANDARD LVTTL PULLUP true} [get_ports joyp6_i]
set_property -dict {PACKAGE_PIN V17 IOSTANDARD LVTTL PULLUP true} [get_ports joyp9_i]
set_property -dict {PACKAGE_PIN R13 IOSTANDARD LVTTL DRIVE 4} [get_ports joyp7_o]

# ---- timing
# Buttons and the FT232H are asynchronous (synchronised inside; the 245 FIFO
# interface's timing is set by the design in 10 ns steps, spec 10)
set_false_path -from [get_ports {btn_reset_n_i btn_multiface_n_i btn_divmmc_n_i}]
set_false_path -from [get_ports {accel_io[*]}]
set_false_path -to   [get_ports {accel_io[*]}]
# The input lines are slow and synchronised inside (spec 12)
set_false_path -from [get_ports {ps2_clk_io ps2_data_io keyb_col_i[*] joyp1_i joyp2_i joyp3_i joyp4_i joyp6_i joyp9_i}]
set_false_path -to   [get_ports {ps2_clk_io ps2_data_io keyb_row_o[*] joyp7_o joysel_o}]

# The settings the pixel side copies (BGCOLOR once a line, VIDCON.EN through
# two flip-flops) are covered by the asynchronous clock groups above.

# SRAM read data: captured in the input pad flip-flops (sram_ctl.v)
set_property IOB TRUE [get_cells -hier -filter {NAME =~ sys/mem/rdata_reg*}]

# tv80: every register in the CPU (the core and z80_cpu.v's strobes and read
# data register) is enabled by cen, and cen pulses are at least 5 clocks
# apart, so paths from one of them to another have 5 clocks (spec 1,
# section 3.3; open point B1)
set cpu_regs [get_cells -hier -filter {NAME =~ sys/cpu/* && IS_SEQUENTIAL}]
set_multicycle_path -setup 5 -from $cpu_regs -to $cpu_regs
set_multicycle_path -hold  4 -from $cpu_regs -to $cpu_regs

# Audio (issue #21): the sigma-delta streams leave from the pads' flip-flops
# (top_ks3.v); the board's RC filters do not care when within a clock
set_property IOB TRUE [get_cells -hier -filter {NAME =~ pad_aud_*}]
set_false_path -to [get_ports {audioext_l_o audioext_r_o audioint_o}]

# ---- SD card (spec 11): SPI, from the Next's pin files (the same on issues 4
# and 5). MISO pulled up, as issue 4 (issue 5 has no pull-up): with no card
# it reads 1. The selects are in the shared constraints above.
set_property -dict {PACKAGE_PIN M1 IOSTANDARD LVTTL DRIVE 4} [get_ports sd_sclk_o]
set_property -dict {PACKAGE_PIN M2 IOSTANDARD LVTTL DRIVE 4} [get_ports sd_mosi_o]
set_property -dict {PACKAGE_PIN L1 IOSTANDARD LVTTL PULLUP true} [get_ports sd_miso_i]
# The card's SPI timing is set by the design: spi_byte takes MISO at the
# clock it raises SCLK, half an SCLK period after the card changed it. Its
# MISO register goes in the input pad, so that path is the same from build
# to build; SCLK and MOSI come straight from spi_byte's registers (#25)
set_property IOB TRUE [get_cells -hier -filter {NAME =~ sys/g_sd.sdc/spi/miso_q_reg}]
set_false_path -from [get_ports sd_miso_i]
set_false_path -to   [get_ports {sd_sclk_o sd_mosi_o sd_cs0_n_o sd_cs1_n_o}]
