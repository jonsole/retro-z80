# retro-z80 on the KS3

The full machine on the ZX Spectrum Next KS3 (issue 5, XC7A35T-2CSG324), issue #121. The KS2 build (`fpga/ks2/`) leaves parts out to fit the XC7A15T. This one builds them all (design plan, branch 21).

```
fpga/ks3/build.sh                 # -> fpga/ks3/build/retroz80_ks3.bit (and .bin)
fpga/ks3/build.sh --program       # build, then load it over JTAG
fpga/ks3/build.sh --program-only  # load the last build
```

You need Vivado 2026.1 (the free edition covers the XC7A35T), sjasmplus and Python 3, as for the KS2. On Windows, from Git Bash:

```
VIVADO=/c/AMDDesignTools/2026.1/Vivado/bin/vivado.bat bash fpga/ks3/build.sh --program
```

Loading over JTAG (a Xilinx Platform Cable USB on the KS3's JTAG header) changes only the FPGA, until the next power-off. The flash and the Next core are not touched.

## What is built

| Part | KS3 | KS2 |
|------|-----|-----|
| SRAM | 4 MB (CHIPMB = 4) | 2 MB |
| Layers | 3 | 1 |
| Sprites | 8 | 2 |
| DMA engine | With the blitter's 1 bpp mask image and the rasteriser's triangles | No mask image; lines only |
| Geometry unit | Built, beside the DMA engine | Only with `--geom`, in place of the DMA engine |
| Copper | Built | Built (`--no-copper` leaves it out) |
| Sound | Interpolation and channel read-back | Neither (spec 13, AU6) |
| HDMI | With sound; VIDCON.DVI for plain DVI | The same |
| VGA | 8 bits per colour through the board's ADV7125 | 3 bits per colour from the pads |

The rest is as the KS2's (`fpga/ks2/README.md`): the boot ROM and monitor, the FT232H on the accelerator port, the PS/2 keyboard, the membrane keyboard, the joysticks, and the sound on the jack and the speaker. The SD card unit (#25, spec 11) is built: the internal slot, where the KS3's card normally is, is on CS1. The flash is held deselected.

**The Raspberry Pi.** The KS3 here has the Next's Raspberry Pi Zero W in the accelerator socket, on the FT232H's pins (`accel_io[n]` is the Pi's GPIO n). The link's pins are retro-hw's `link_port.v`, built with `LINK_PI = 1`: the Pi holds PI# (`accel_io[13]`, E16) low, and after 2.6 ms of that the link speaks the Pi's handshake on the same pins (retro-hw's `docs/spec/link_port.md`, from retro-spectrum's Pi link). With an FT232H instead, PI# floats high and the link is the FT232H's, as before. On the Pi, retro-spectrum's `zxrelay` passes the link's bytes to TCP port 4710, so the PC reaches the board over Wi-Fi:

```
python3 tools/rz80_bridge.py --port tcp:zxpi.local:4710
python3 tools/rlink.py -p tcp:zxpi.local:4710 reset
```

Before `link_port`, the first build took the Pi's DIR and REQ lines for the FT232H's RXF# and TXE#, read junk from them, and the monitor took no keys from the keyboard.

## The board

Pins come from the Next's own `zxnext_pins_issue5.xdc` (https://gitlab.com/SpectrumNext/ZX_Spectrum_Next_FPGA, `cores/zxnext/src`). The part, XC7A35T-2CSG324, is the one in the Next's issue 5 project. Issue 5 differs from issue 4 (the KS2) in three places only:

| What | Issue 4 (KS2) | Issue 5 (KS3) |
|------|---------------|---------------|
| PS/2 | `ps2_clk_io` K1, `ps2_data_io` L4 | N5, N6 |
| SRAM | 20 address lines | 21; lines 8–13 and 19 on other pins, line 20 on N4 |
| VGA | 3 pins per colour through resistors | 4 pins per colour at double rate into an ADV7125, with `vgaclk_o` (A3) and `vgaclkn_o` (C2) |

All 112 pins in `ks3.xdc` were checked against the Next's file. The configuration settings are the Next's (SPI ×4, 32-bit addresses, 40 MHz).

- **Clocks** (`ks3_clocks.v`, from retro68k): MMCM 1 makes the 100 MHz system clock. MMCM 2 (VCO 1350 MHz) makes the 27 MHz pixel clock, the 135 MHz HDMI serialiser clock, and the 27 MHz clock 3 ns late that the VGA DAC's data leaves on. The two are asynchronous clock groups, as on the KS2.
- **VGA** (`vga_out.v`, from retro68k, as the Next drives it): the low 4 bits of each colour go out in the first half of each pixel and are latched by a 74ALVC574 on `vgaclkn`. The high 4 bits go out in the second half, and `vgaclk` makes the ADV7125 take all 8.

## Files

| File | What |
|------|------|
| `build.sh` | Boot ROM, Vivado, JTAG |
| `build.tcl` | Vivado non-project flow |
| `program.tcl` | Load the bitstream over JTAG |
| `ks3.xdc` | Pins, configuration and timing constraints |
| `top_ks3.v` | The top level |

## Results

Vivado 2026.1, 6 December 2026, XC7A35T-2CSG324, the first build:

| Resource | Used | Of | % |
|----------|------|----|---|
| LUTs | 16,427 (15,621 logic, 806 memory) | 20,800 | 79.0 |
| Flip-flops | 12,447 | 41,600 | 29.9 |
| Block RAM tiles | 11 | 50 | 22.0 |
| DSPs | 14 | 90 | 15.6 |

Timing met: worst setup +0.263 ns, worst hold +0.061 ns. No critical warnings, no multi-driven nets. The video unit is 4,891 LUTs, the geometry unit 1,447, tv80 1,364 and sound 981. The build takes about 15 minutes.

On the board (6 December 2026): it boots to the monitor on HDMI: "Z80 at 20 MHz, 4 MB SRAM", "Self-test ok", so the RAM test covers all 4 MB. With the Pi guard (16,435 LUTs, +0.325 ns setup, +0.048 ns hold) the case keyboard works at the monitor. With `link_port` (16,549 LUTs, +0.665 ns setup, +0.029 ns hold): over the Pi and Wi-Fi, the bridge attaches and reads memory and registers, RESET reaches the board ("Reset: USB."), and `examples/sound/tone.asm` uploaded through it plays on HDMI. A power cycle (the FPGA reloaded, the Pi rebooted) needs only a new bridge connection. With the SD card unit (#25; 16,603 LUTs, +0.599 ns setup, +0.033 ns hold): the card in the internal slot answers on CS1, starts at 400 kHz and reads block 0 at 25 MHz (`examples/sd/sdread.asm`). Not tried yet: VGA (no monitor on it) and a PS/2 keyboard.
