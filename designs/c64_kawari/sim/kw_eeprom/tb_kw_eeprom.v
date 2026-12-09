// SPDX-License-Identifier: GPL-3.0-or-later
// K1.6: Kawari's settings EEPROM (cores/icepi/kw_eeprom.v) with Kawari itself (vicii_kawari.v, HAVE_EEPROM, our patch trx64uk 09)
// and the app's side of our IO block (trx_io.v page 9), as c64_core.v and top.v join them: Kawari on the gated clock (the machine
// pause's BUFGCE), kw_eeprom on the clock before the gate, trx_io in the app's 100 MHz clock; the C64's bus driven as the bus arbiter
// drives it (a CPU access from one PHI2 falling edge to the next); c64_core's restart (RELOAD: reset_req for 8 clocks) modelled.
// kw_pal.v takes Kawari's colour register writes, as the host's copies do.
// Checks:
//   1 after configuration Kawari reads the bitstream's image: the 6569R3, its black level, the palette
//   2 (a) the app writes an image (the 6567R8, colour 6, a black level): nothing changes in Kawari until RELOAD; after it Kawari
//     runs the 6567R8 and its registers and the host's palette copy hold the image's values; STATUS shows BUSY during the
//     restart and the chip after it
//   3 (b) the utility's way: unlock, VIDEO_MEM_FLAGS with the persist bit, a colour register through port 1: the byte lands in
//     the image of the running chip's bank, DIRTY, WCOUNT and trx_io's IRQ cause b1 follow; CTRL b0 clears DIRTY
//   4 (c) the live path: image bytes and a LIVE range: Kawari's colour and luma registers and the host's copy take them with no
//     C64 bus cycle (no register write through the bus, no turbo write), and the CPU's port pointer stays where it was; a CPU
//     write through port 1 then moves it (auto-increment, upstream #45)
//   5 the window answers while the gated clock stands; the live push waits for it and completes when it runs again
`timescale 1ns / 1ps
module tb_kw_eeprom;
    reg cpu_clk = 0, sys_clk = 0;
    always #5 cpu_clk = ~cpu_clk;           // 100 MHz, the app's
    always #15.859 sys_clk = ~sys_clk;      // 31.5 MHz, the C64's dot4x
    reg ce = 1'b1, ce_next = 1'b1;          // the gate (BUFGCE): changes at the clock's low phase
    always @(negedge sys_clk) ce <= ce_next;
    wire gclk = sys_clk & ce;

    // ---- Kawari on the gated clock --------------------------------------------------------------------------------------
    reg         rst_dot4x = 1'b1;
    reg   [5:0] adi = 6'd0;
    reg   [7:0] dbi = 8'hFF;
    reg         cen = 1'b1, we = 1'b0;
    wire        vic_rst, phi2_n;
    wire        spi_c, spi_d, spi_s, spi_q, hw_tgl, hw_ack;
    wire  [7:0] hw_a, hw_d;
    wire  [1:0] chip;
    wire [22:0] pal_w;
    wire [27:0] luma_o;
    // c64_core's restart: RELOAD gives reset_req for 8 gclk edges
    wire        reload_tgl;
    reg         reload_ack = 1'b0;
    reg   [3:0] trq = 4'd0;
    always @(posedge gclk)
        if (trq != 4'd0) trq <= trq - 4'd1;
        else if (reload_tgl != reload_ack) begin reload_ack <= reload_tgl; trq <= 4'd8; end
    vicii_kawari kaw (
        .clk_dot4x(gclk), .rst_dot4x(rst_dot4x), .standard_sw(1'b1), .clk_dvi(1'b0), .rst_dvi(1'b0),
        .spi_c(spi_c), .spi_d(spi_d), .eeprom_s(spi_s), .spi_q(spi_q),
        .hw_tgl(hw_tgl), .hw_a(hw_a), .hw_d(hw_d), .hw_ack(hw_ack), .chip(chip),
        .reset(vic_rst), .reset_req(trq != 4'd0), .cpu_reset(1'b0), .stall(1'b0),
        .clk_phi(), .phi2_l(), .phi2_p(), .phi2_h(), .phi2_n(phi2_n), .clk_dot_ext(), .hsync(), .vsync(),
        .adi(adi), .fw_we(1'b0), .fw_a(6'd0), .fw_d(8'd0), .ado(), .dbi(dbi), .dbo(), .dbh(4'hF),
        .cen(cen), .we(we), .irq(), .lp(1'b1), .aec(), .ba(), .ras(), .cas(), .cas_glitch(), .cas_glitch_disable(1'b1),
        .vic_write_db(), .vic_write_ab(),
        .pix_color(), .pix_x(), .pix_y(), .pix_h(), .pal_w(pal_w), .luma_o(luma_o), .sb_regs(),
        .tmds_0(), .tmds_1(), .tmds_2(), .h_count_dvi(), .v_count_dvi(),
        .overlay_pixel(24'd0), .overlay_pixel_valid(1'b0),
        .audio_sample_word_0(24'd0), .audio_sample_word_1(24'd0), .audio_sample_en());

    // ---- the image, before the gate -------------------------------------------------------------------------------------
    wire        kw_tgl, kw_we, kw_rs_tgl, kw_wr_tgl;
    wire [10:0] kw_addr;
    wire  [7:0] kw_wdata, kw_rdata;
    kw_eeprom kwe (
        .clk(sys_clk), .spi_c(spi_c), .spi_d(spi_d), .spi_s(spi_s), .spi_q(spi_q),
        .a_tgl(kw_tgl), .a_addr(kw_addr), .a_we(kw_we), .a_wdata(kw_wdata), .a_rs_tgl(kw_rs_tgl), .a_rdata(kw_rdata),
        .wr_tgl(kw_wr_tgl), .chip(chip), .vic_rst(vic_rst), .reload_tgl(reload_tgl), .reload_ack(reload_ack),
        .hw_tgl(hw_tgl), .hw_a(hw_a), .hw_d(hw_d), .hw_ack(hw_ack));

    // ---- the app's side ------------------------------------------------------------------------------------------------
    reg         a_we = 0, a_re = 0;
    reg  [16:0] a_addr = 0;
    reg   [7:0] a_wdata = 0;
    wire  [7:0] a_rdata;
    wire        a_ack, a_irq;
    trx_io tio (
        .clk(cpu_clk), .we(a_we), .re(a_re), .addr(a_addr), .wdata(a_wdata), .rdata(a_rdata), .ack(a_ack), .irq(a_irq),
        .rq_tgl(), .rq_addr(), .rq_we(), .rq_wdata(), .rs_tgl(1'b0), .rs_rdata(8'd0), .stop_tgl(1'b0),
        .sm_tgl(), .sm_addr(), .sm_we(), .sm_wdata(), .sm_rs_tgl(1'b0), .sm_rdata(8'd0),
        .kw_tgl(kw_tgl), .kw_addr(kw_addr), .kw_we(kw_we), .kw_wdata(kw_wdata), .kw_rs_tgl(kw_rs_tgl), .kw_rdata(kw_rdata),
        .kw_wr_tgl(kw_wr_tgl),
        .p6_we(), .p6_re(), .p6_rdata(8'd0), .ev_vsync(1'b0), .ev_flip(1'b0),
        .fl_enable(), .fl_magic1(), .fl_magic2(), .fl_mask(), .fl_id(), .cart_desc(), .evt_tgl(1'b0), .evt_word(34'd0),
        .fl_ack_tgl(), .inval_tgl(), .rom_sel(), .ee_tgl(1'b0), .ee_addr(), .ee_we(), .ee_wdata(), .ee_rdata(8'd0),
        .build(32'd0), .ddr_cal(64'd0), .caps3(8'd0), .rs8_cfg());

    // the host's copy of the palette (vic_scaler.v, av_out.v), written with Kawari's writes
    reg   [3:0] pidx = 4'd0;
    wire [23:0] prgb;
    kw_pal kpal (.clk_w(gclk), .pal_w(pal_w), .idx(pidx), .rgb(prgb));

    // Kawari's activation counter has no initial value and no reset (registers_common.vi): the FPGA's configuration
    // gives a register without one 0, which the simulator does not
    initial kaw.vic_inst.vic_registers.extra_regs_activation_ctr = 2'd0;

    integer fails = 0;
    task check(input ok, input [8*72-1:0] what);
        begin
            if (!ok) begin fails = fails + 1; $display("FAIL: %0s", what); end
            else $display("ok   %0s", what);
        end
    endtask

    // one byte access of the app (as ultimate_sys: the next after the ack)
    task access(input w, input [16:0] a, input [7:0] d, output [7:0] q);
        begin
            @(posedge cpu_clk) #1;
            a_addr = a; a_wdata = d; a_we = w; a_re = !w;
            @(posedge cpu_clk) #1;
            a_we = 0; a_re = 0;
            while (!a_ack) begin @(posedge cpu_clk) #1; end
            q = a_rdata;
        end
    endtask
    reg [7:0] q, st;
    task kw_wr(input [10:0] a, input [7:0] d); access(1, 17'h9000 + a, d, q); endtask
    task kw_rd(input [10:0] a, output [7:0] r); access(0, 17'h9000 + a, 8'd0, r); endtask

    // a CPU access on the C64 bus: address and data from one PHI2 falling edge to the next, as the arbiter has them
    task phi2_fall;
        begin
            @(posedge gclk);
            while (!phi2_n) @(posedge gclk);
        end
    endtask
    task cpu_wr(input [5:0] r, input [7:0] d);
        begin
            phi2_fall; #1 adi = r; dbi = d; cen = 1'b0; we = 1'b1;
            phi2_fall; #1 cen = 1'b1; we = 1'b0; dbi = 8'hFF;
        end
    endtask

    // the bus path's register write in Kawari, and the turbo's (none of those in check 4)
    integer bus_wr = 0;
    always @(posedge gclk)
        if (kaw.vic_inst.vic_registers.aec && !kaw.vic_inst.vic_registers.ce && kaw.vic_inst.vic_registers.addr_latch_done &&
            !kaw.vic_inst.vic_registers.rw && kaw.vic_inst.vic_registers.phi_phase_start[0])
            bus_wr = bus_wr + 1;

    task wait_idle;    // Kawari out of reset and its read of the image over
        integer n;
        begin
            n = 0;
            while (vic_rst || kaw.vic_inst.vic_registers.eeprom_state != 2'd3) begin
                @(posedge sys_clk); n = n + 1;
                if (n > 1500000) begin $display("FAIL: Kawari's read of the image does not end"); $finish; end
            end
        end
    endtask

    // the app's wait for a live push: STATUS b2 until Kawari took the last register, then its read-modify-write of a colour or
    // luma register (3 clocks)
    task wait_live;
        integer n;
        begin
            n = 0;
            st = 8'h04;
            while (st[2]) begin
                kw_rd(11'h400, st); n = n + 1;
                if (n > 5000) begin $display("FAIL: the live push does not end"); $finish; end
            end
            repeat (4) @(posedge gclk);
        end
    endtask

    function [17:0] col(input [3:0] i);
        col = kaw.vic_inst.vic_registers.color_regs.ram_dual_port[i][23:6];
    endfunction
    function [17:0] lum(input [3:0] i);
        lum = kaw.vic_inst.vic_registers.luma_regs.ram_dual_port[i];
    endfunction
    function [17:0] host(input [3:0] i);   // kw_pal's entry, 6 bits a channel
        host = kpal.pal[i];
    endfunction

    reg  [7:0] wc;
    reg  [7:0] lo1;
    reg [17:0] l2;
    integer i, busy_seen, t0;
    initial begin
        repeat (8) @(posedge sys_clk);
        rst_dot4x = 1'b0;

        // ---- 1 the bitstream's image after configuration -----------------------------------------------------------------
        wait_idle;
        check(chip == 2'd1, "1 the bitstream's image: Kawari runs the 6569R3");
        check(luma_o[27:22] == 6'h19, "1 the 6569R3's black level 0x19 from the image (reset value 12)");
        check(col(4'd1) == 18'h3FFFF && host(4'd1) == 18'h3FFFF, "1 colour 1 white in Kawari and in the host's copy");
        check(lum(4'd2) == {6'h30, 8'h43, 4'he}, "1 colour 2's luma, phase, amplitude: the 6569R3's of the image");
        kw_rd(11'h400, st);
        check(st[5:4] == 2'd1 && st[1:0] == 2'b00, "1 STATUS: chip 1, not busy, not dirty");

        // ---- 2 (a) the app writes an image, RELOAD ---------------------------------------------------------------------
        kw_wr(11'h01F, 8'd0);                                   // CHIP_MODEL 6567R8
        kw_wr(11'h058, 8'd1); kw_wr(11'h059, 8'd2); kw_wr(11'h05A, 8'd3);     // bank 0, colour 6 = 1, 2, 3
        kw_wr(11'h080, 8'h11);                                  // bank 0 black level
        kw_wr(11'h0A5, 8'h2C); kw_wr(11'h0B5, 8'h9A); kw_wr(11'h0C5, 8'h07);   // bank 0 colour 5 luma, phase, amplitude
        kw_rd(11'h058, q);
        check(q == 8'd1, "2 the image reads back");
        repeat (200) @(posedge sys_clk);
        check(chip == 2'd1 && col(4'd6) == 18'h0D3B1, "2 without RELOAD Kawari keeps its chip and colour 6");
        kw_wr(11'h404, 8'h02);                                  // RELOAD
        busy_seen = 0;
        for (i = 0; i < 40; i = i + 1) begin kw_rd(11'h400, st); if (st[1]) busy_seen = 1; end
        check(busy_seen == 1, "2 STATUS BUSY while Kawari restarts");
        wait_idle;
        check(chip == 2'd0, "2 (a) Kawari runs the image's chip, the 6567R8");
        check(col(4'd6) == {6'd1, 6'd2, 6'd3}, "2 (a) Kawari's colour 6 is the image's 1, 2, 3");
        check(host(4'd6) == {6'd1, 6'd2, 6'd3}, "2 (a) the host's copy (kw_pal) has colour 6 = 1, 2, 3");
        check(luma_o[27:22] == 6'h11, "2 (a) black level 0x11 from the image");
        check(lum(4'd5) == {6'h2C, 8'h9A, 4'h7}, "2 (a) colour 5's luma, phase, amplitude from the image");
        kw_rd(11'h400, st);
        check(st[5:4] == 2'd0 && st[1] == 1'b0, "2 STATUS: chip 0, not busy");

        // ---- 3 (b) the utility's persist write -------------------------------------------------------------------------
        bus_wr = 0;
        cpu_wr(6'h3F, 8'd86); cpu_wr(6'h3F, 8'd73); cpu_wr(6'h3F, 8'd67); cpu_wr(6'h3F, 8'd50);
        check(kaw.vic_inst.vic_registers.extra_regs_activated == 1'b1 && bus_wr == 4,
              "3 the extensions unlocked through the bus (4 bus writes counted)");
        cpu_wr(6'h3F, 8'h60);                                   // VMEM_FLAG_REGS_BIT | VMEM_FLAG_PERSIST_BIT
        cpu_wr(6'h39, 8'h44);                                   // VIDEO_MEM_1_LO: colour 1, red
        cpu_wr(6'h3B, 8'h15);                                   // VIDEO_MEM_1_VAL
        check(kaw.vic_inst.vic_registers.eeprom_busy == 1'b1, "3 Kawari's persist busy (VIDEO_MEM_FLAGS b4)");
        t0 = 0;
        while (kaw.vic_inst.vic_registers.eeprom_busy) begin
            @(posedge sys_clk); t0 = t0 + 1;
            if (t0 > 400000) begin $display("FAIL: the persist write does not end"); $finish; end
        end
        kw_rd(11'h044, q);
        check(q == 8'h15, "3 (b) the byte is in the image, bank 0 (the 6567R8), register 0x44");
        kw_rd(11'h144, q);
        check(q == 8'h3F, "3 (b) bank 1's register 0x44 untouched (0x3F)");
        kw_rd(11'h400, st); kw_rd(11'h401, wc);
        check(st[0] == 1'b1 && wc == 8'd1, "3 (b) STATUS DIRTY, WCOUNT 1");
        access(0, 17'h00014, 8'd0, q);
        check(q[1] == 1'b1, "3 (b) trx_io IRQ_CAUSE b1: Kawari wrote its image");
        check(col(4'd1) == {6'h15, 6'h3F, 6'h3F} && host(4'd1) == {6'h15, 6'h3F, 6'h3F}, "3 Kawari's colour 1 and the copy took the write");
        kw_wr(11'h404, 8'h01);
        kw_rd(11'h400, st);
        check(st[0] == 1'b0, "3 CTRL b0 clears DIRTY");

        // ---- 4 (c) the live path --------------------------------------------------------------------------------------
        cpu_wr(6'h3F, 8'h21);                                   // REGS_BIT, port 1 auto-increment
        lo1 = kaw.vic_inst.vic_registers.port_lo_1;
        kw_wr(11'h048, 8'd7); kw_wr(11'h049, 8'd8); kw_wr(11'h04A, 8'd9);      // bank 0 colour 2 = 7, 8, 9
        kw_wr(11'h0A2, 8'h22);                                  // colour 2's luma
        kw_wr(11'h081, 8'h05);                                  // burst amplitude
        bus_wr = 0;
        kw_wr(11'h402, 8'h48); kw_wr(11'h403, 8'hA2);           // LIVE 0x48-0xA2
        kw_rd(11'h400, st);
        check(st[2] == 1'b1, "4 STATUS LIVE while the range is pushed");
        wait_live;
        check(col(4'd2) == {6'd7, 6'd8, 6'd9}, "4 (c) Kawari's colour 2 is 7, 8, 9");
        check(host(4'd2) == {6'd7, 6'd8, 6'd9}, "4 (c) the host's copy has colour 2 = 7, 8, 9");
        l2 = lum(4'd2);
        check(l2[17:12] == 6'h22, "4 (c) colour 2's luma 0x22");
        check(luma_o[21:18] == 4'h5, "4 (c) burst amplitude 5");
        check(col(4'd1) == {6'h15, 6'h3F, 6'h3F}, "4 colour 1 as the image holds it (0x15, 0x3F, 0x3F)");
        check(bus_wr == 0, "4 (c) no register write through the C64 bus during the push");
        check(kaw.vic_inst.vic_registers.port_lo_1 == lo1, "4 the CPU's port 1 pointer did not move");
        // K8 (upstream #45, 3f8381b): a CPU write through port 1 into a colour register moves the pointer; the value is the one
        // colour 1's red already holds, so the later checks see the same palette
        cpu_wr(6'h3B, 8'h15);                                   // VIDEO_MEM_1_VAL: colour 1, red
        phi2_fall; phi2_fall;
        check(kaw.vic_inst.vic_registers.port_lo_1 == lo1 + 8'd1, "4 a CPU write through port 1 moves its pointer (#45)");

        // ---- 5 the gated clock stands ---------------------------------------------------------------------------------
        @(posedge sys_clk) ce_next = 1'b0;
        repeat (4) @(posedge sys_clk);
        kw_wr(11'h04C, 8'h3E);                                  // colour 3 red
        kw_rd(11'h04C, q);
        check(q == 8'h3E, "5 the window answers while the machine's clock stands");
        kw_wr(11'h402, 8'h4C); kw_wr(11'h403, 8'h4C);
        repeat (2000) @(posedge sys_clk);
        kw_rd(11'h400, st);
        check(st[2] == 1'b1 && col(4'd3) != {6'h3E, 6'h36, 6'h33}, "5 the push waits while the clock stands");
        @(posedge sys_clk) ce_next = 1'b1;
        wait_live;
        check(col(4'd3) == {6'h3E, 6'h36, 6'h33} && host(4'd3) == {6'h3E, 6'h36, 6'h33}, "5 and completes when it runs");

        if (fails == 0) $display("PASS kw_eeprom");
        else $display("FAIL kw_eeprom: %0d checks", fails);
        $finish;
    end
endmodule
