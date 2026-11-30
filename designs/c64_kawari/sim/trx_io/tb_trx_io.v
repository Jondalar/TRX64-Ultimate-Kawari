// SPDX-License-Identifier: GPL-3.0-or-later
// The app's side of our IO block (iverilog, run.sh): trx_io.v in the app's
// 100 MHz clock with trx_sys.v in the C64's 31.5 MHz clock, as top.v joins
// them, driven as ultimate_sys drives it (one byte access at a time, the
// next after the ack). Checks: page 0 below 0x100 answers in one clock, the
// pages in the C64 clock over the handshake; 32-bit registers commit on byte
// 3 and latch on byte 0, also with two masters' bytes interleaved; the stop
// toggle sets IRQ_CAUSE b0 and the line; the pages and registers of the
// state bus, the capture and the engine (K1 D8) read 0.
`timescale 1ns / 1ps
module tb_trx_io;
    reg cpu_clk = 0, sys_clk = 0;
    always #5 cpu_clk = ~cpu_clk;           // 100 MHz
    always #15.859 sys_clk = ~sys_clk;      // 31.5 MHz

    reg         we = 0, re = 0;
    reg  [16:0] addr = 0;
    reg   [7:0] wdata = 0;
    wire  [7:0] rdata;
    wire        ack, irq;
    wire        rq_tgl, rq_we, rs_tgl;
    wire [15:0] rq_addr;
    wire  [7:0] rq_wdata, rs_rdata;
    reg         stop_tgl = 0;
    wire  [1:0] rom_sel;
    reg         evt_tgl = 1'b0;
    reg  [33:0] evt_word = 34'd0;

    trx_io tio (
        .clk(cpu_clk), .we(we), .re(re), .addr(addr), .wdata(wdata), .rdata(rdata), .ack(ack), .irq(irq),
        .rq_tgl(rq_tgl), .rq_addr(rq_addr), .rq_we(rq_we), .rq_wdata(rq_wdata),
        .rs_tgl(rs_tgl), .rs_rdata(rs_rdata), .stop_tgl(stop_tgl),
        .fl_enable(), .fl_magic1(), .fl_magic2(), .fl_mask(), .fl_id(),
        .evt_tgl(evt_tgl), .evt_word(evt_word), .fl_ack_tgl(), .inval_tgl(), .rom_sel(rom_sel), .ee_tgl(1'b0),
        .ee_addr(), .ee_we(), .ee_wdata(), .ee_rdata(8'd0),
        .kw_tgl(), .kw_addr(), .kw_we(), .kw_wdata(), .kw_rs_tgl(1'b0), .kw_rdata(8'd0), .kw_wr_tgl(1'b0),
        .p6_we(), .p6_re(), .p6_rdata(8'd0), .ev_vsync(1'b0), .ev_flip(1'b0),
        .build(32'h6A1B2C3D), .ddr_cal(64'hCAFE0123_C0FFEE45)
    );

    wire gate_frz;
    wire [15:0] tx_view;
    trx_sys tsys (
        .clk(sys_clk),
        .rq_tgl(rq_tgl), .rq_addr(rq_addr), .rq_we(rq_we), .rq_wdata(rq_wdata),
        .rs_tgl(rs_tgl), .rs_rdata(rs_rdata),
        .gate_frz(gate_frz),
        .turbo_stat(32'h8A5A0D07), .turbo_w1(32'h12345678), .turbo_w2(32'h0009ABCD), .turbo_ran_clr(),
        .slot_wr_en(), .slot_status(32'h80000000), .slot_cnt0(32'd0), .slot_cnt1(32'd0), .slot_last(32'd0),
        .gate_shut(1'b1), .halted(1'b1),
        .tx_view(tx_view)
    );

    integer fails = 0, clocks;
    task access(input w, input [16:0] a, input [7:0] d, output [7:0] q);
        begin
            @(posedge cpu_clk) #1;
            addr = a; wdata = d; we = w; re = !w;
            @(posedge cpu_clk) #1;
            we = 0; re = 0;
            clocks = 1;
            while (!ack) begin @(posedge cpu_clk) #1; clocks = clocks + 1; end
            q = rdata;
        end
    endtask
    reg [7:0] q;
    reg [31:0] v, w;
    integer i;
    task rd32(input [16:0] a, output [31:0] r);
        integer i;
        begin
            for (i = 0; i < 4; i = i + 1) begin access(0, a + i, 0, q); r[8 * i +: 8] = q; end
        end
    endtask
    task wr32(input [16:0] a, input [31:0] d);
        integer i;
        begin
            for (i = 0; i < 4; i = i + 1) access(1, a + i, d[8 * i +: 8], q);
        end
    endtask
    task check(input ok, input [8*48-1:0] what);
        if (!ok) begin fails = fails + 1; $display("FAIL: %0s", what); end
    endtask


    // Two masters' 32-bit accesses interleaved byte by byte (two firmware tasks, a task and an app): each
    // reads or writes its own registers. A reads DDR_CAL0 (0xC0FFEE45), writes TX_VIEW (bytes 2, 1 = 0x22,
    // 0x33, byte 0 below 0x80); B reads DDR_CAL1 (0xCAFE0123), writes GATE_CTRL (bytes 2, 1 = 0x44, 0x55,
    // byte 0 from 0x80). A torn read gives the other register's bytes 1-3, a torn write the other's bytes
    // 0-2. GATE_CTRL keeps b0 only, so the word trx_sys commits is checked (its op_wd), every commit.
    integer ia, ib, na, nb, step, ma, mb, torn_r, torn_w, seed, ev_a, ev_b;
    reg [31:0] va, vb, ra, rb;
    reg il = 1'b0;                          // the interleave runs
    always @(posedge sys_clk)
        if (il && tsys.ost == tsys.O_RUN && tsys.op_we) begin
            if (tsys.op_a == 14'h140A) begin
                if (tsys.op_wd[23:8] != 16'h2233 || tsys.op_wd[7]) begin torn_w = torn_w + 1; $display("torn write of TX_VIEW: %08X", tsys.op_wd); end
                ev_a = ev_a + 1;
            end
            if (tsys.op_a == 14'h0040) begin
                if (tsys.op_wd[23:8] != 16'h4455 || !tsys.op_wd[7]) begin torn_w = torn_w + 1; $display("torn write of GATE_CTRL: %08X", tsys.op_wd); end
                ev_b = ev_b + 1;
            end
        end
    task interleave(input integer rounds);
        integer r;
        begin
            ia = 4; ib = 4; ma = 0; mb = 0; torn_r = 0; torn_w = 0; ev_a = 0; ev_b = 0; il = 1'b1;
            for (r = 0; r < rounds * 8; r = r + 1) begin
                step = $random(seed);
                if (ia == 4) begin ma = $random(seed) & 1; ia = 0; ra = 0; va = {8'h11, 8'h22, 8'h33, 8'h00} | (($random(seed) & 8'h7F)); end
                if (ib == 4) begin mb = $random(seed) & 1; ib = 0; rb = 0; vb = {8'h00, 8'h44, 8'h55, 8'h80} | ($random(seed) & 8'h7F); end
                if (step[0]) begin                    // A's next byte
                    if (ma) access(1, 17'h05028 + ia, va[8 * ia +: 8], q);
                    else begin access(0, 17'h00020 + ia, 0, q); ra[8 * ia +: 8] = q; end
                    ia = ia + 1;
                    if (ia == 4 && !ma && ra != 32'hC0FFEE45) begin torn_r = torn_r + 1; $display("torn read A: %08X", ra); end
                end else begin                        // B's
                    if (mb) access(1, 17'h00100 + ib, vb[8 * ib +: 8], q);
                    else begin access(0, 17'h00024 + ib, 0, q); rb[8 * ib +: 8] = q; end
                    ib = ib + 1;
                    if (ib == 4 && !mb && rb != 32'hCAFE0123) begin torn_r = torn_r + 1; $display("torn read B: %08X", rb); end
                end
            end
            repeat (40) @(posedge cpu_clk);
            il = 1'b0;
        end
    endtask

    initial begin
        #200;
        rd32(17'h00000, v);
        $display("ID %08X (%0d clocks for its last byte)", v, clocks);
        check(v == 32'h32585254 && clocks == 1, "ID, one clock");
        access(0, 17'h00004, 0, q);
        check(q == 8'hF1, "CAPS 0xF1: no state bus, engine, debug page");
        access(0, 17'h00005, 0, q);
        check(q == 8'h42, "CAPS2 0x42: BUILD and turbo only");
        access(0, 17'h00006, 0, q);
        check(q[1] == 1'b0, "CAPS3 b1: no I/O look");
        rd32(17'h00008, v);
        $display("BUILD %08X", v);
        check(v == 32'h6A1B2C3D, "BUILD: the USR_ACCESS stamp");
        rd32(17'h00020, v); rd32(17'h00024, w);
        $display("DDR_CAL %08X %08X", w, v);
        check(v == 32'hC0FFEE45 && w == 32'hCAFE0123 && clocks == 1, "DDR_CAL0/1: the calibration result words, one clock");
        rd32(17'h00100, v);
        $display("GATE_CTRL %08X (%0d clocks for its last byte)", v, clocks);
        check(v == 32'h00000300 && gate_frz == 0, "GATE_CTRL reset value");
        // bytes 0-2 only collect
        access(1, 17'h00100, 8'h01, q);
        repeat (20) @(posedge cpu_clk);
        check(gate_frz == 0, "GATE_CTRL took byte 0 alone");
        access(1, 17'h00101, 8'h00, q); access(1, 17'h00102, 8'h00, q); access(1, 17'h00103, 8'h00, q);
        repeat (20) @(posedge cpu_clk);
        check(gate_frz == 1, "GATE_CTRL b0 not set by the byte 3 commit");
        rd32(17'h00100, v);
        check(v == 32'h00000301, "GATE_CTRL read back");
        // the capture registers are gone (K1 D8): 0x104-0x13F read 0
        v = 0;
        for (i = 0; i < 15; i = i + 1) begin rd32(17'h00104 + 4 * i, w); v = v | w; if (w) $display("%03X: %08X", 17'h104 + 4 * i, w); end
        check(v == 32'd0, "0x104-0x13F (CAP_CTRL etc.) read 0");
        // T29: the turbo's status words through page 0
        rd32(17'h00140, v); check(v == 32'h8A5A0D07, "TURBO_STAT");
        rd32(17'h00148, v); check(v == 32'h12345678, "TURBO_W1");
        rd32(17'h0014C, v); check(v == 32'h0009ABCD, "TURBO_W2");
        // T16: page 7, SLOT_CTRL b1 read back, SLOT_STATUS
        wr32(17'h07000, 32'h000000FF);
        rd32(17'h07000, v); check(v == 32'h00000002, "SLOT_CTRL: b1 only");
        wr32(17'h07000, 32'h00000000);
        rd32(17'h07004, v); check(v == 32'h80000000, "SLOT_STATUS");
        // the freeze session registers are gone (SLIM D1, D3): they read 0 and ignore writes
        v = 0;
        for (i = 0; i < 8; i = i + 1) begin rd32(17'h05000 + 4 * i, w); v = v | w; end
        check(v == 32'd0, "SH_CTRL .. SH_COMMIT read 0");
        wr32(17'h05000, 32'h0000030F);
        rd32(17'h05000, v);
        check(v == 32'd0, "SH_CTRL ignores writes");
        rd32(17'h05080, v);
        check(v == 32'd0, "the overlay window reads 0");
        // TX_VIEW: the text layer's view of the VIC (reset value = the freeze menu's)
        rd32(17'h05028, v);
        check(v == 32'h00000243 && tx_view == 16'h0243, "TX_VIEW reset value");
        wr32(17'h05028, 32'h0000A5C3);
        rd32(17'h05028, v);
        check(v == 32'h0000A5C3 && tx_view == 16'hA5C3, "TX_VIEW read back and out");
        // the state bus page (1) and the engine and debug pages (2, 3) are gone: they read 0, one clock
        wr32(17'h01000, 32'h00000103);
        v = 0;
        for (i = 1; i < 4; i = i + 1) begin rd32(17'h00000 + 17'h1000 * i, w); v = v | w; rd32(17'h00004 + 17'h1000 * i, w); v = v | w; end
        check(v == 32'd0 && clocks == 1, "pages 1-3 read 0");
        // interrupt causes
        wr32(17'h00010, 32'h0000000F);          // IRQ_EN b0-b3: b1-b3 have no source any more
        repeat (5) @(posedge cpu_clk);
        check(irq == 0, "irq without a cause");
        stop_tgl = 1;
        repeat (40) @(posedge cpu_clk);
        access(0, 17'h00014, 0, q);
        check(q == 8'h01 && irq == 1, "stop cause");
        access(1, 17'h00014, 8'h01, q);
        repeat (5) @(posedge cpu_clk);
        check(irq == 0, "W1C");
        repeat (40) @(posedge cpu_clk);
        access(0, 17'h00014, 0, q);
        check(q == 8'h00 && irq == 0, "no cause in b1-b3");
        // T60: ROM_SEL (page 4, 0x030): 0 at reset, 2 bits, read back, out to cart_fill
        access(0, 17'h04030, 0, q);
        check(q == 8'h00 && rom_sel == 2'd0, "ROM_SEL reset value 0");
        access(1, 17'h04030, 8'hFD, q); access(0, 17'h04030, 0, q);
        check(q == 8'h01 && rom_sel == 2'd1, "ROM_SEL: bits 1:0 only");
        access(1, 17'h04030, 8'h02, q); access(0, 17'h04030, 0, q);
        check(q == 8'h02 && rom_sel == 2'd2, "ROM_SEL 2");
        access(1, 17'h04030, 8'h00, q);
        // T51: XPORT_CAPS, the event word's two high bits (EVT_HI), the EF3 buttons
        access(0, 17'h04038, 0, q);
        check(q == 8'h03, "XPORT_CAPS: 8 MiB window and EasyFlash 3 banking");
        evt_word = {2'b10, 2'b10, 1'b0, 21'h15A5A5, 8'h3C};
        evt_tgl = 1'b1;
        repeat (20) @(posedge cpu_clk);
        access(0, 17'h04020, 0, q); check(q == 8'h3C, "EVT byte 0");
        access(0, 17'h04021, 0, q); check(q == 8'hA5, "EVT byte 1");
        access(0, 17'h04022, 0, q); check(q == 8'hA5, "EVT byte 2");
        access(0, 17'h04023, 0, q); check(q == 8'h95, "EVT byte 3 (cmd, chip, address 28:24)");
        access(0, 17'h04024, 0, q); check(q == 8'h02, "EVT_HI: address 22:21");
        seed = 12345;
        interleave(2000);
        $display("interleaved: %0d torn reads, %0d torn writes (%0d TX_VIEW, %0d GATE_CTRL commits)", torn_r, torn_w, ev_a, ev_b);
        check(torn_r == 0 && torn_w == 0, "interleaved 32-bit accesses of two masters");
        check(ev_a > 100 && ev_b > 100, "interleave exercised the writes");
        if (fails == 0) $display("PASS"); else $display("%0d FAILED", fails);
        $finish;
    end
endmodule
