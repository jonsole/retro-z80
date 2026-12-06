// sdcard.v (spec 11) on its own, against an SPI mode 0 device: the
// registers, a byte each way, AUTO's read-ahead, the selects, writes ignored
// while BUSY, and SDCON0's unused bits.
`timescale 1ns/1ps
`include "regmap.vh"

module tb_sd;
    reg clk = 1'b0;
    always #5 clk = !clk;              // 100 MHz
    reg rst = 1'b1;

    reg         rb_rd = 1'b0, rb_wr = 1'b0;
    reg  [12:0] rb_addr = 13'd0;
    reg  [7:0]  rb_wdata = 8'd0;
    wire [7:0]  rb_rdata;
    wire        rb_hit;
    wire        sclk, mosi, cs0_n, cs1_n;
    reg         miso = 1'b1;

    sdcard dut (
        .clk(clk), .rst(rst),
        .rb_rd(rb_rd), .rb_wr(rb_wr), .rb_addr(rb_addr), .rb_wdata(rb_wdata),
        .rb_rdata(rb_rdata), .rb_hit(rb_hit),
        .sd_sclk(sclk), .sd_mosi(mosi), .sd_miso(miso), .sd_cs0_n(cs0_n), .sd_cs1_n(cs1_n)
    );

    // ---------------------------------------------------------------- the device: mode 0
    // Takes MOSI at each rising edge, puts its next bit out after each
    // falling edge; it answers with the bytes in reply[], in turn. It sees
    // SCLK only while selected, as a card does (and so not SCLK's first step
    // from x at reset).
    reg [7:0] got, reply [0:7], out_sh;
    integer   nbits = 0, nreply = 0, ngot = 0;
    reg [7:0] gotq [0:7];
    wire on = cs0_n === 1'b0 || cs1_n === 1'b0;
    always @(posedge sclk) if (on) begin
        got   = {got[6:0], mosi};
        nbits = nbits + 1;
        if (nbits == 8) begin
            gotq[ngot % 8] = got;  ngot = ngot + 1;  nbits = 0;
        end
    end
    always @(negedge sclk) if (on) begin
        if (nbits == 0) begin          // a byte ended: the next byte's first bit
            out_sh = reply[nreply % 8];  nreply = nreply + 1;
        end else
            out_sh = {out_sh[6:0], 1'b1};
        #3 miso = out_sh[7];
    end

    // ---------------------------------------------------------------- bus helpers
    integer errors = 0;
    task wr(input [12:0] a, input [7:0] d);
        begin
            @(negedge clk) rb_addr = a; rb_wdata = d; rb_wr = 1'b1;
            @(negedge clk) rb_wr = 1'b0;
        end
    endtask
    task rd(input [12:0] a, output [7:0] d);
        begin
            @(negedge clk) rb_addr = a; rb_rd = 1'b1;
            @(negedge clk) rb_rd = 1'b0;
            d = rb_rdata;
            if (!rb_hit) begin $display("FAIL: no hit at %h", a); errors = errors + 1; end
        end
    endtask
    task expect(input [255:0] what, input [7:0] got_v, input [7:0] want);
        if (got_v !== want) begin
            $display("FAIL: %0s: %h, want %h", what, got_v, want); errors = errors + 1;
        end
    endtask
    task wait_idle;
        reg [7:0] s;
        begin
            s = 8'h01;
            while (s[0]) rd(`RM_SDSTAT, s);
        end
    endtask

    reg [7:0] v;
    integer i;
    initial begin
        reply[0] = 8'hA5; reply[1] = 8'h3C; reply[2] = 8'h00; reply[3] = 8'hFF;
        reply[4] = 8'h81; reply[5] = 8'h7E; reply[6] = 8'h12; reply[7] = 8'hFE;
        out_sh = reply[0];  nreply = 1;  miso = reply[0][7];      // the first byte's first bit
        repeat (4) @(negedge clk);
        rst = 1'b0;

        // After reset: off, deselected, CLKDIV 125, SDDATA 0xFF
        rd(`RM_SDCON0, v);  expect("SDCON0 after reset", v, 8'h00);
        rd(`RM_SDCON1, v);  expect("SDCON1 after reset", v, 8'd125);
        rd(`RM_SDDATA, v);  expect("SDDATA after reset", v, 8'hFF);
        if (!cs0_n || !cs1_n) begin $display("FAIL: selected after reset"); errors = errors + 1; end

        // A write with EN 0 starts nothing
        wr(`RM_SDDATA, 8'h55);
        repeat (20) @(negedge clk);
        if (nbits != 0 || ngot != 0) begin $display("FAIL: an exchange with EN 0"); errors = errors + 1; end

        // On, CS0, fast; bits 6-3 not stored
        wr(`RM_SDCON1, 8'd2);
        wr(`RM_SDCON0, 8'h7B);         // EN, CS0, bits 6-3 set, CS1 clear, AUTO clear
        rd(`RM_SDCON0, v);  expect("SDCON0 keeps EN CS0 only", v, 8'h03);
        if (cs0_n || !cs1_n) begin $display("FAIL: selects with CS0"); errors = errors + 1; end

        // A byte each way
        wr(`RM_SDDATA, 8'h96);
        rd(`RM_SDSTAT, v);  expect("BUSY during an exchange", v, 8'h01);
        wr(`RM_SDDATA, 8'h11);         // while BUSY: ignored
        wait_idle;
        expect("device got the byte", gotq[0], 8'h96);
        rd(`RM_SDDATA, v);  expect("SDDATA the reply", v, 8'hA5);
        repeat (40) @(negedge clk);
        if (ngot != 1) begin $display("FAIL: %0d exchanges, the write while BUSY was not ignored", ngot); errors = errors + 1; end

        // AUTO off: a read starts nothing
        rd(`RM_SDDATA, v);
        repeat (40) @(negedge clk);
        if (ngot != 1) begin $display("FAIL: a read with AUTO 0 started an exchange"); errors = errors + 1; end

        // AUTO on, CS1: each read returns the last byte and starts an 0xFF exchange
        wr(`RM_SDCON0, 8'h85);         // EN, CS1, AUTO
        if (!cs0_n || cs1_n) begin $display("FAIL: selects with CS1"); errors = errors + 1; end
        rd(`RM_SDDATA, v);  expect("AUTO first read: the last byte", v, 8'hA5);
        for (i = 0; i < 4; i = i + 1) begin
            wait_idle;
            rd(`RM_SDDATA, v);
            expect("AUTO read", v, reply[1 + i]);
            expect("AUTO sends 0xFF", gotq[1 + i], 8'hFF);
        end

        // EN 0 deselects both and drops a byte under way
        wr(`RM_SDCON0, 8'h00);
        if (!cs0_n || !cs1_n) begin $display("FAIL: selected with EN 0"); errors = errors + 1; end
        rd(`RM_SDSTAT, v);  expect("not BUSY with EN 0", v, 8'h00);

        if (errors == 0) $display("TEST PASSED");
        else             $display("TEST FAILED: %0d errors", errors);
        $finish;
    end
    initial begin #2000000; $display("TEST FAILED: timeout"); $finish; end
endmodule
