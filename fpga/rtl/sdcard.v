// The SD card (spec 11). 100 MHz.
//
// The register wrapper round retro-hw's spi_byte.v (revision 1, locked), the
// SPI byte master shared with retro68k: retro68k's sdspi.v registers
// narrowed to bytes, at registers 0x58-0x5B of page 0x00:
//   SDCON0  0x58  EN (0), CS0 (1), CS1 (2), AUTO (7); reset 0x00
//   SDCON1  0x59  CLKDIV (SCLK = 100 MHz / (2 x CLKDIV); 0 and 1 count as 2); reset 125
//   SDSTAT  0x5A  BUSY (0), read only
//   SDDATA  0x5B  write: send the byte; read: the byte received by the last
//                 exchange, 0xFF after reset. Also port 0x5B with any high
//                 byte (the bus interface gives it the same address)
// AUTO is retro-z80's (spec 11, section 3): a read of SDDATA also starts an
// exchange sending 0xFF, so INIR reads a block. The read returns the byte
// of the last exchange, which spi_byte changes only as an exchange ends.
// A write or AUTO read while BUSY is ignored by the core, as is anything
// while EN is 0. The select lines are 1 = selected (the line low), and only
// while EN is set.
//
// sd_cs1 is the KS3's internal slot, where its card normally is (#25); the
// KS2 has one slot, on sd_cs0.
`include "regmap.vh"

module sdcard (
    input  wire        clk,
    input  wire        rst,

    input  wire        rb_rd,
    input  wire        rb_wr,
    input  wire [12:0] rb_addr,
    input  wire [7:0]  rb_wdata,
    output reg  [7:0]  rb_rdata,
    output reg         rb_hit,

    output wire        sd_sclk,
    output wire        sd_mosi,
    input  wire        sd_miso,
    output wire        sd_cs0_n,
    output wire        sd_cs1_n
);
    wire sel = rb_addr >= `RM_SDCON && rb_addr <= `RM_SDDATA;

    reg  [7:0] con;                    // SDCON0: EN, CS0, CS1, AUTO
    reg  [7:0] clkdiv;
    wire       en   = con[`RM_SDCON_EN];
    wire       auto = con[`RM_SDCON_AUTO];

    assign sd_cs0_n = !(en && con[`RM_SDCON_CS0]);
    assign sd_cs1_n = !(en && con[`RM_SDCON_CS1]);

    always @(posedge clk)
        if (rst) begin
            con    <= 8'h00;
            clkdiv <= 8'd125;
        end else if (rb_wr) begin
            if (rb_addr == `RM_SDCON0) begin           // bits 6-3 are not stored: they read 0
                con <= 8'h00;
                con[`RM_SDCON_EN]   <= rb_wdata[`RM_SDCON_EN];
                con[`RM_SDCON_CS0]  <= rb_wdata[`RM_SDCON_CS0];
                con[`RM_SDCON_CS1]  <= rb_wdata[`RM_SDCON_CS1];
                con[`RM_SDCON_AUTO] <= rb_wdata[`RM_SDCON_AUTO];
            end
            if (rb_addr == `RM_SDCON1) clkdiv <= rb_wdata;
        end

    // ---------------------------------------------------------------- the shifter (retro-hw)
    wire       d_wr = rb_wr && rb_addr == `RM_SDDATA;
    wire       d_rd = rb_rd && rb_addr == `RM_SDDATA && auto;
    wire       busy;
    wire [7:0] rx;
    spi_byte spi (
        .clk(clk), .rst(rst), .en(en), .div(clkdiv),
        .go(d_wr || d_rd), .tx(d_wr ? rb_wdata : 8'hFF),
        .busy(busy), .rx(rx),
        .sclk(sd_sclk), .mosi(sd_mosi), .miso(sd_miso)
    );

    // ---------------------------------------------------------------- reads
    always @(posedge clk) begin
        rb_rdata <= 8'd0;
        rb_hit   <= rb_rd && sel;
        if (rb_rd) case (rb_addr)
            `RM_SDCON0:        rb_rdata <= con;
            `RM_SDCON1:        rb_rdata <= clkdiv;
            `RM_SDSTAT:        rb_rdata <= {7'd0, busy};
            `RM_SDDATA:        rb_rdata <= rx;
            default: ;
        endcase
    end
endmodule
