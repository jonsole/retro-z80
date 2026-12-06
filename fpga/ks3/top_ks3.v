// retro-z80 on the ZX Spectrum Next KS3 (issue 5): the full machine
// (issue #121). After fpga/ks2/top_ks2.v; pin names follow the Next's own
// zxnext_top_issue5.vhd and zxnext_pins_issue5.xdc (fpga/ks3/ks3.xdc has
// the locations).
//
// The computer (retroz80.v) built whole (design plan, branch 21): three
// layers, eight sprites, the DMA engine with the blitter's mask image and
// the rasteriser's triangles, the geometry unit, the copper, and sound
// with interpolation and read-back, on HDMI with the sound in the blank
// (#117). The KS3's 4 MB SRAM (CHIPMB = 4): 2M words of 16 bits on 21
// address lines, one select.
//
// Issue 5 differs from issue 4 (the KS2) in three places only:
//   PS/2       ps2_clk_io N5, ps2_data_io N6
//   SRAM       21 address lines, some on other pins
//   VGA        4 bits per colour through the board's ADV7125 at double
//              rate, with vgaclk_o and vgaclkn_o (vga_out.v, from retro68k)
// The rest (the buttons, the FT232H on the accelerator port, the membrane
// keyboard, the joysticks, the audio pins, the flash and SD selects) are as
// on the KS2; see top_ks2.v for what each does.
//
// The FT232H USB module sits on the accelerator port (provisional pins;
// spec 10, open point U2):
//   accel_io[7:0] D7-D0, [8] RXF#, [9] TXE#, [10] RD#, [11] WR#, [12] SIWU#
// The KS3 can have the Next's Raspberry Pi Zero in that socket instead, on
// the same pins (accel_io[n] is the Pi's GPIO n). A Pi holds accel_io[13]
// (PI#) low, which the FT232H never drives; retro-hw's link_port.v
// (LINK_PI 1) then speaks the Pi's handshake on the same pins, and the PC
// reaches the link over Wi-Fi (the Pi's relay, tcp:zxpi.local:4710).
//
// SD card (#25, spec 11): sdcard.v; the internal slot, where the card
// normally is, is on sd_cs1, the outer one on sd_cs0.
//
// Not used yet (held where the Next's top level leaves them): the flash
// deselected, MIC low, expansion bus RAMCS
// pulled down. Other pins are weakly pulled up (ks3.xdc).
module top_ks3 (
    input  wire        clock_50_i,

    // SRAM
    output wire [20:0] ram_addr_o,
    inout  wire [15:0] ram_data_io,
    output wire        ram_lb_n_o, ram_ub_n_o, ram_oe_n_o, ram_we_n_o, ram_cs_n_o,

    // Video
    output wire [3:0]  rgb_r_o, rgb_g_o, rgb_b_o,
    output wire        hsync_o, vsync_o, vgaclk_o, vgaclkn_o,
    output wire [3:0]  hdmi_p_o, hdmi_n_o,

    // Buttons
    input  wire        btn_reset_n_i, btn_multiface_n_i, btn_divmmc_n_i,

    // Accelerator port: the FT232H
    inout  wire [13:0] accel_io,

    // Input
    inout  wire        ps2_clk_io, ps2_data_io,
    output wire [7:0]  keyb_row_o,
    input  wire [6:0]  keyb_col_i,
    input  wire        joyp1_i, joyp2_i, joyp3_i, joyp4_i, joyp6_i, joyp9_i,
    output wire        joyp7_o,
    output wire        joysel_o,

    // Held at safe levels
    output wire        flash_cs_n_o,
    output wire        sd_cs0_n_o, sd_cs1_n_o,
    output wire        sd_sclk_o, sd_mosi_o,
    input  wire        sd_miso_i,
    output wire        mic_port_o,
    inout  wire        bus_ramcs_io,

    // Audio (spec 7, section 10.2): sigma-delta streams to the board's RC
    // filters, the jack and the internal speaker
    output wire        audioext_l_o, audioext_r_o, audioint_o
);
    // ---------------------------------------------------------------- clocks and reset
    wire clk100, clk_pix, clk_pix5, clk_pixd, locked;
    ks3_clocks clocks (
        .clk50(clock_50_i), .clk100(clk100), .clk_pix(clk_pix), .clk_pix5(clk_pix5), .clk_pixd(clk_pixd),
        .locked(locked)
    );

    // Power-on reset: held until both MMCMs lock, then 256 more clocks
    (* ASYNC_REG = "TRUE" *) reg [1:0] lk_s = 2'b00;
    reg [7:0] por_cnt = 8'd0;
    reg       por = 1'b1;
    always @(posedge clk100) begin
        lk_s <= {lk_s[0], locked};
        if (!lk_s[1]) begin
            por_cnt <= 8'd0;
            por     <= 1'b1;
        end else if (por_cnt != 8'hFF)
            por_cnt <= por_cnt + 1'b1;
        else
            por <= 1'b0;
    end

    // Buttons: synchronise, then 2^20 clocks (10 ms) of agreement (as retro68k)
    (* ASYNC_REG = "TRUE" *) reg [2:0] btn_s0 = 3'b000;
    reg  [2:0]  btn_s1 = 3'b000, btn_q = 3'b000;    // 1 = pressed: reset, multiface, divmmc
    reg  [19:0] btn_t = 20'd0;
    wire [2:0]  btn_raw = {!btn_divmmc_n_i, !btn_multiface_n_i, !btn_reset_n_i};
    always @(posedge clk100) begin
        btn_s0 <= btn_raw;
        btn_s1 <= btn_s0;
        if (btn_s1 == btn_q) btn_t <= 20'd0;
        else if (&btn_t) begin btn_q <= btn_s1; btn_t <= 20'd0; end
        else btn_t <= btn_t + 1'b1;
    end

    // ---------------------------------------------------------------- the computer
    wire [20:0] a;
    wire        ce_n, ub_n, lb_n, oe_r, oe_f, we_r, we_f, t_r, t_f;
    wire [15:0] dq_o, dq_i;
    wire [7:0]  ft_d_i, ft_d_o;
    wire        ft_d_oe, ft_rd_n, ft_wr_n, ft_siwu_n;
    wire [23:0] rgb;
    wire        hs, vs, de;
    wire        ps2_clk_low, ps2_data_low;
    wire [7:0]  row_low;
    wire        aud_l, aud_r, aud_m;
    wire [15:0] pcm_l, pcm_r;
    wire        pcm_v, dvi;
    wire        sd_sclk, sd_mosi;

    // Everything: retroz80's defaults are the full machine, but for the layers
    retroz80 #(.ROM_INIT("boot.hex"), .CHIPMB(6'd4), .NLAYERS(3), .NSPRITES(8), .LINK_PI(1)) sys (
        .clk(clk100), .por(por),
        .btn_reset_n(!btn_q[0]), .buttons(btn_q[2:1]),
        .sram_a(a), .sram_ce_n(ce_n), .sram_ub_n(ub_n), .sram_lb_n(lb_n),
        .sram_oe_n_r(oe_r), .sram_oe_n_f(oe_f), .sram_we_n_r(we_r), .sram_we_n_f(we_f),
        .sram_dq_o(dq_o), .sram_dq_t_r(t_r), .sram_dq_t_f(t_f), .sram_dq_i(dq_i),
        .ft_rxf_n(accel_io[8]), .ft_txe_n(accel_io[9]), .ft_pi_n(accel_io[13]), .ft_d_i(ft_d_i), .ft_d_o(ft_d_o),
        .ft_d_oe(ft_d_oe), .ft_rd_n(ft_rd_n), .ft_wr_n(ft_wr_n), .ft_siwu_n(ft_siwu_n),
        .clk_pix(clk_pix), .clk_pix5(clk_pix5), .vid_rgb(rgb), .vid_hsync(hs), .vid_vsync(vs), .vid_de(de),
        .ps2_clk_i(ps2_clk_io), .ps2_data_i(ps2_data_io), .ps2_clk_low(ps2_clk_low), .ps2_data_low(ps2_data_low),
        .keyb_row_low(row_low), .keyb_col_i(keyb_col_i),
        .joy_pin_n({joyp9_i, joyp6_i, joyp4_i, joyp3_i, joyp2_i, joyp1_i}), .joy_sel(joysel_o), .joy_p7(joyp7_o),
        .audio_l(aud_l), .audio_r(aud_r), .audio_m(aud_m),
        .pcm_l(pcm_l), .pcm_r(pcm_r), .pcm_v(pcm_v), .vid_dvi(dvi),
        .sd_sclk(sd_sclk), .sd_mosi(sd_mosi), .sd_miso(sd_miso_i), .sd_cs0_n(sd_cs0_n_o), .sd_cs1_n(sd_cs1_n_o),
        .dma_req(1'b0), .dma_we(1'b0), .dma_addr(21'd0), .dma_wdata(16'd0), .dma_be(2'b00),
        .dma_ack(), .dma_rvalid(), .dma_rdata(),
        .dbg_sc()
    );

    // ---------------------------------------------------------------- SRAM pads
    // Output flip-flops in the pads (IOB), DDR registers for /OE, /WE and the
    // data bus enable; read data is taken by sram_ctl's rdata register, which
    // goes in the input pads (ks3.xdc). The 4 MB build drives physical
    // address bits 21-1 (sram_a[20:0]).
    (* IOB = "TRUE" *) reg [20:0] pad_a = 21'd0;
    (* IOB = "TRUE" *) reg        pce_n = 1'b1, pub_n = 1'b1, plb_n = 1'b1;
    (* IOB = "TRUE" *) reg [15:0] pdq = 16'd0;
    always @(posedge clk100) begin
        pad_a <= a;
        pce_n <= ce_n;
        pub_n <= ub_n;
        plb_n <= lb_n;
        pdq   <= dq_o;
    end
    assign ram_addr_o = pad_a;
    assign ram_cs_n_o = pce_n;
    assign ram_ub_n_o = pub_n;
    assign ram_lb_n_o = plb_n;

    oddr #(.INIT(1'b1)) o_oe (.clk(clk100), .d_r(oe_r), .d_f(oe_f), .q(ram_oe_n_o));
    oddr #(.INIT(1'b1)) o_we (.clk(clk100), .d_r(we_r), .d_f(we_f), .q(ram_we_n_o));

    genvar i;
    generate for (i = 0; i < 16; i = i + 1) begin : dq
        wire t;
        oddr #(.INIT(1'b1)) o_t (.clk(clk100), .d_r(t_r), .d_f(t_f), .q(t));
        IOBUF io (.IO(ram_data_io[i]), .I(pdq[i]), .O(dq_i[i]), .T(t));
    end endgenerate

    // ---------------------------------------------------------------- FT232H or Pi (link_port.v)
    generate for (i = 0; i < 8; i = i + 1) begin : ftd
        IOBUF io (.IO(accel_io[i]), .I(ft_d_o[i]), .O(ft_d_i[i]), .T(!ft_d_oe));
    end endgenerate
    assign accel_io[8]  = 1'bz;          // RXF#, TXE#: inputs (pulled up when no module)
    assign accel_io[9]  = 1'bz;
    assign accel_io[10] = ft_rd_n;       // RD# (the Pi's ACK)
    assign accel_io[11] = ft_wr_n;       // WR# (HAVE)
    assign accel_io[12] = ft_siwu_n;     // SIWU# (ROOM)
    assign accel_io[13] = 1'bz;          // PI#: low when a Pi is fitted (pulled up)

    // ---------------------------------------------------------------- input: open-drain outputs
    assign ps2_clk_io  = ps2_clk_low  ? 1'b0 : 1'bz;
    assign ps2_data_io = ps2_data_low ? 1'b0 : 1'bz;
    generate for (i = 0; i < 8; i = i + 1) begin : krow
        assign keyb_row_o[i] = row_low[i] ? 1'b0 : 1'bz;
    end endgenerate

    // ---------------------------------------------------------------- video out
    // Serialiser reset: held until both MMCMs lock, then released on clk_pix
    reg [2:0] prst = 3'b111;
    always @(posedge clk_pix) prst <= {prst[1:0], !locked};

    // HDMI with the sound in the blank (retro-hw's hdmi_packets, #117); DVI
    // while VIDCON.DVI is set
    hdmi_out #(.AUDIO(1)) hdmi (
        .clk_pix(clk_pix), .clk_pix5(clk_pix5), .rst(prst[2]),
        .rgb(rgb), .hsync(hs), .vsync(vs), .de(de),
        .hdmi_on(!dvi), .clk(clk100), .aud_l(pcm_l), .aud_r(pcm_r), .aud_v(pcm_v),
        .tmds_p(hdmi_p_o), .tmds_n(hdmi_n_o)
    );

    // VGA: all 8 bits of each colour through the ADV7125, 4 pins at double
    // rate, as the Next drives it (vga_out.v)
    vga_out vga (
        .clk_pix(clk_pix), .clk_pixd(clk_pixd), .rgb(rgb), .hsync(hs), .vsync(vs),
        .r(rgb_r_o), .g(rgb_g_o), .b(rgb_b_o), .hs(hsync_o), .vs(vsync_o),
        .vgaclk(vgaclk_o), .vgaclkn(vgaclkn_o)
    );

    // ---------------------------------------------------------------- audio
    // The three streams from the pads' flip-flops, as the Next registers its
    // DAC outputs (zxnext_top_issue5.vhd), so every edge leaves on the clock
    (* IOB = "TRUE" *) reg pad_aud_l = 1'b0, pad_aud_r = 1'b0, pad_aud_m = 1'b0;
    always @(posedge clk100) begin
        pad_aud_l <= aud_l;
        pad_aud_r <= aud_r;
        pad_aud_m <= aud_m;
    end
    assign audioext_l_o = pad_aud_l;
    assign audioext_r_o = pad_aud_r;
    assign audioint_o   = pad_aud_m;

    // ---------------------------------------------------------------- SD card (spec 11)
    // SCLK and MOSI straight from spi_byte's own registers, with no extra
    // register on the way: spi_byte takes MISO at the clock it raises SCLK,
    // so a clock's delay to the SCLK pin would take 10 ns from the card's
    // 20 ns at 25 MHz (#25). MISO's register is in the input pad (xdc).
    assign sd_sclk_o = sd_sclk;
    assign sd_mosi_o = sd_mosi;

    // ---------------------------------------------------------------- not used yet: safe levels
    assign flash_cs_n_o = 1'b1;            // configuration flash deselected
    assign mic_port_o   = 1'b0;
    assign bus_ramcs_io = 1'bz;            // expansion bus: pulled down, as on the Next
endmodule
