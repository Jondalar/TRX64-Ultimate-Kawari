// SPDX-License-Identifier: GPL-3.0-or-later
// The app's window and registers through ultimate_sys (tb_ultsys.cpp): c64_core with its gate (a BUFGCE
// model), dma_win.v, trx_sys.v and trx_io.v wired as top.v wires them, and the real ultimate_sys (ghdl
// synth of designs/c64_kawari/ultimate_sys.vhd, build.sh) in front: its dma_* to dma_win, its cw_* bus
// to trx_io (our IO block 0x101A0000), C64_STOP/C64_MODE out as app_stop/app_ultimax/app_reset. The
// RISC-V is replaced by rvlite_bfm.v: C++ makes the I/O accesses the app makes. No cartridge, no drive.
module tb_us_top (
    input  wire        clk,                 // C64 clock (31.5 MHz)
    input  wire        clk2x,               // 2 x clk (T29)
    input  wire        cpu_clk,             // the RISC-V's clock (100 MHz), ultimate_sys and trx_io
    input  wire        rst,
    input  wire        cpu_rst,
    input  wire [63:0] ult_keys,            // the physical keyboard matrix and joysticks ultimate_sys's KEYB_ROW / KEYB_JOY read
    input  wire        ult_restore,         // T62 G04: RESTORE pressed, in the cpu clock
    output wire        ult_scan_o,          // T62 G09: scanlines out of ultimate_sys
    input  wire  [9:0] ult_joys,            // port 2 in 9:5, port 1 in 4:0, 1 = pressed
    // the bench's own port into the C64 RAM, in the clocks the window leaves free (top.v: the text layer's)
    input  wire [15:0] dbg_addr,
    input  wire        dbg_we,
    input  wire  [7:0] dbg_wdata,
    output wire  [7:0] dbg_rdata,
    output wire        halted,
    output reg  [31:0] gclk_edges = 0,      // C64 clock edges that ran (32 per machine cycle)
    output wire        app_stop_o,          // C64_STOP as ultimate_sys gives it
    output wire        app_ultimax_o,
    output wire [31:0] dma_count,           // window bytes ultimate_sys has handed over
    output wire        c64_d7ff_seen        // T62 G17: the C64 wrote $D7FF at least once
);
    wire        d7ff_ev;
    wire  [7:0] d7ff_data;
    reg         ult_dbg_tgl = 1'b0;         // as top.v: toggle and held byte in the C64 clock
    reg   [7:0] ult_dbg_data = 8'd0;
    reg         d7ff_any = 1'b0;
    always @(posedge clk) if (d7ff_ev) begin ult_dbg_tgl <= ~ult_dbg_tgl; ult_dbg_data <= d7ff_data; d7ff_any <= 1'b1; end
    assign c64_d7ff_seen = d7ff_any;
    wire        dma_req_tgl, dma_we, dma_bus, dma_rom, dma_done_tgl;
    wire [15:0] dma_addr;
    wire  [7:0] dma_wdata, dma_rdata;
    wire        app_stop, app_ultimax, app_reset;
    reg  [31:0] dma_n = 32'd0;
    reg         dma_t = 1'b0;
    always @(posedge cpu_clk) begin dma_t <= dma_req_tgl; if (dma_t != dma_req_tgl) dma_n <= dma_n + 1; end
    assign dma_count = dma_n;
    assign app_stop_o = app_stop;
    assign app_ultimax_o = app_ultimax;

    // top.v's BUFGCE: CE taken while clk is low
    wire gate_ce, gclk;
    reg  gate_l = 1'b1;
    always @(negedge clk) gate_l <= gate_ce;
    assign gclk = clk & gate_l;
    always @(posedge gclk) gclk_edges <= gclk_edges + 1;

    // the app's C64_MODE / C64_STOP into the C64 clock (top.v app_s1/app_s2); C64_STOP pauses the whole
    // machine with GATE_CTRL b0, else only the CPU
    reg  [2:0] app_s1 = 3'b000, app_s2 = 3'b000;
    always @(posedge clk) begin app_s1 <= {app_ultimax, app_stop, app_reset}; app_s2 <= app_s1; end
    wire        gate_frz;
    wire        c64_stop = app_s2[1];
    wire        gate_shut;

    // the window (dma_win.v), then the bench's port, on the RAM's second port
    wire        win_port_use, win_port_rom, win_port_we;
    wire [15:0] win_port_addr;
    wire  [7:0] win_port_wdata, ram_rdata;
    wire        cyc_req, cyc_we, cyc_done;
    wire [15:0] cyc_addr;
    wire  [7:0] cyc_wdata, cyc_rdata;
    wire  [9:0] cram_addr;
    wire        cram_we, win_cram_use;
    wire  [3:0] cram_wdata, cram_rdata;
    dma_win win (
        .clk(clk),
        .dma_req_tgl(dma_req_tgl), .dma_addr(dma_addr), .dma_we(dma_we), .dma_wdata(dma_wdata),
        .dma_bus(dma_bus), .dma_rom(dma_rom), .dma_done_tgl(dma_done_tgl), .dma_rdata(dma_rdata),
        .port_use(win_port_use), .port_addr(win_port_addr),
        .port_rom(win_port_rom), .port_we(win_port_we), .port_wdata(win_port_wdata), .port_rdata(ram_rdata),
        .cyc_req(cyc_req), .cyc_addr(cyc_addr), .cyc_we(cyc_we), .cyc_wdata(cyc_wdata),
        .cram_addr(cram_addr), .cram_we(cram_we), .cram_wdata(cram_wdata), .cram_rdata(cram_rdata),
        .cram_use(win_cram_use),
        .cyc_done(cyc_done), .cyc_rdata(cyc_rdata)
    );
    wire [15:0] p_addr  = win_port_use ? win_port_addr : dbg_addr;
    wire        p_we    = win_port_use ? win_port_we : dbg_we;
    wire  [7:0] p_wdata = win_port_use ? win_port_wdata : dbg_wdata;
    wire        p_rom   = win_port_use && win_port_rom;
    assign dbg_rdata = ram_rdata;

    wire [3:0] pix_color; wire [9:0] pix_x; wire [8:0] pix_y; wire [4:0] leds;
    wire [23:0] reu_cmd_addr; wire reu_cmd_we, reu_cmd_valid; wire [15:0] reu_wdata; wire [1:0] reu_wdata_we;
    wire signed [23:0] audio_l, audio_r;
    wire [31:0] turbo_stat, turbo_w1, turbo_w2, slot_status, slot_cnt0, slot_cnt1, slot_last;
    wire        turbo_ran_clr, slot_wr_en;
    c64_core c64 (
        .vmode(2'd0),                   // T40: PAL
        .d7ff_ev(d7ff_ev), .d7ff_data(d7ff_data),
        .turbo_en(8'd0), .turbo_prefer(8'd0), .turbo_upd_tgl(1'b0), .turbo_stat(turbo_stat), .turbo_w1(turbo_w1),
        .turbo_w2(turbo_w2), .turbo_ran_clr(turbo_ran_clr), .turbo_on(),
        .clk(clk), .clk2x(clk2x), .dbg_req(1'b1), .gclk(gclk), .gate_ce(gate_ce), .rst(rst),
        .halt_req(c64_stop & gate_frz), .halted(halted),
        .snd_clk(clk), .snd_rst(rst), .audio_sample_en(1'b0),
        .audio_l(audio_l), .audio_r(audio_r),
        .pix_color(pix_color), .pix_x(pix_x), .pix_y(pix_y), .leds(leds),
        .keys(64'd0), .joy1(5'd0), .joy2(5'd0), .restore(1'b0),
        .dbg_addr(p_addr), .dbg_rom(p_rom), .dbg_we(p_we), .dbg_wdata(p_wdata), .dbg_rdata(ram_rdata),
        .reu_cmd_addr(reu_cmd_addr), .reu_cmd_we(reu_cmd_we), .reu_cmd_valid(reu_cmd_valid),
        .reu_cmd_ready(1'b1), .reu_en(1'b1), .reu_size(3'd5), .reu_wdata(reu_wdata), .reu_wdata_we(reu_wdata_we),
        .reu_rdata(16'd0), .reu_rdata_valid(1'b0),
        .cpu_reset_req(app_s2[0]), .cpu_pause_req(c64_stop & !gate_frz),
        .cart_type(8'd0), .cart_desc(344'd0), .cart_kill_tgl(1'b0), .cart_force_tgl(1'b0), .cart_active(),
        .cart_wclk(clk), .cart_req_tgl(), .cart_req_we(), .cart_req_addr(), .cart_req_data(),
        .cart_req_slot(), .cart_req_cached(), .cart_ack_tgl(1'b0),
        .cart_fill_be(8'd0), .cart_fill_addr(9'd0), .cart_fill_data(64'd0),
        .cart_fl_enable(1'b0), .cart_fl_magic1(16'd0), .cart_fl_magic2(16'd0), .cart_fl_mask(16'd0),
        .cart_fl_id(24'd0), .cart_evt_tgl(), .cart_evt_word(), .cart_fl_ack_tgl(1'b0), .cart_inval_tgl(1'b0),
        .cart_ee_tgl(),
        .cart_ee_clk(clk), .cart_ee_addr(11'd0), .cart_ee_we(1'b0), .cart_ee_wdata(8'd0), .cart_ee_rdata(),
        .dma_req(cyc_req), .dma_addr(cyc_addr), .dma_we(cyc_we), .dma_wdata(cyc_wdata),
        .dma_done(cyc_done), .dma_rdata(cyc_rdata), .ultimax(app_s2[2]),
        .iec_atn_o(), .iec_clk_o(), .iec_data_o(),
        .iec_atn_i(1'b1), .iec_clk_i(1'b1), .iec_data_i(1'b1),
        .gate_shut(gate_shut),
        .cram_addr(cram_addr), .cram_we(cram_we), .cram_wdata(cram_wdata), .cram_rdata(cram_rdata),
        .bus_addr(), .io_ev(), .io_ev_addr(), .io_ev_data(),
        .io_ev_we(), .io_ev_io(), .io_oe(1'b0), .io_dout(8'd0), .io_irq(1'b0),
        .slot_int(4'hF), .slot_ext(4'h0), .slot_wr_en(slot_wr_en),
        .slot_status(slot_status), .slot_cnt0(slot_cnt0), .slot_cnt1(slot_cnt1), .slot_last(slot_last),
        .slot_d_i(8'hFF),
        .slot_game(1'b1), .slot_exrom(1'b1), .slot_dma(1'b1), .slot_irq(1'b1), .slot_nmi(1'b1), .slot_rst_i(1'b0)
    );

    // our IO block: trx_io in the app's clock (ultimate_sys's cw_* bus), trx_sys in the C64's
    wire        cw_we, cw_re, cw_ack, cw_irq;
    wire [16:0] cw_addr;
    wire  [7:0] cw_wdata, cw_rdata;
    wire        trx_rq_tgl, trx_rq_we, trx_rs_tgl;
    wire [15:0] trx_rq_addr;
    wire  [7:0] trx_rq_wdata, trx_rs_rdata;
    reg         stop_tgl = 1'b0, halted_q = 1'b0;
    always @(posedge clk) begin
        halted_q <= halted;
        if (halted && !halted_q) stop_tgl <= ~stop_tgl;
    end
    trx_io tio (
        .clk(cpu_clk), .we(cw_we), .re(cw_re), .addr(cw_addr), .wdata(cw_wdata), .rdata(cw_rdata),
        .ack(cw_ack), .irq(cw_irq),
        .rq_tgl(trx_rq_tgl), .rq_addr(trx_rq_addr), .rq_we(trx_rq_we), .rq_wdata(trx_rq_wdata),
        .rs_tgl(trx_rs_tgl), .rs_rdata(trx_rs_rdata), .stop_tgl(stop_tgl),
        .sm_tgl(), .sm_addr(), .sm_we(), .sm_wdata(), .sm_rs_tgl(1'b0), .sm_rdata(8'd0),
        .kw_tgl(), .kw_addr(), .kw_we(), .kw_wdata(), .kw_rs_tgl(1'b0), .kw_rdata(8'd0), .kw_wr_tgl(1'b0),
        .p6_we(), .p6_re(), .p6_rdata(8'd0), .ev_vsync(1'b0), .ev_flip(1'b0),
        .fl_enable(), .fl_magic1(), .fl_magic2(), .fl_mask(), .fl_id(), .cart_desc(),
        .evt_tgl(1'b0), .evt_word(34'd0), .fl_ack_tgl(), .inval_tgl(), .rom_sel(),
        .ee_tgl(1'b0), .ee_addr(), .ee_we(), .ee_wdata(), .ee_rdata(8'd0),
        .build(32'd0), .ddr_cal(64'd0), .caps3(8'd0), .rs8_cfg()
    );
    trx_sys tsys (
        .clk(clk), .turbo_stat(turbo_stat), .turbo_w1(turbo_w1), .turbo_w2(turbo_w2), .turbo_ran_clr(turbo_ran_clr),
        .rq_tgl(trx_rq_tgl), .rq_addr(trx_rq_addr), .rq_we(trx_rq_we), .rq_wdata(trx_rq_wdata),
        .rs_tgl(trx_rs_tgl), .rs_rdata(trx_rs_rdata),
        .gate_frz(gate_frz),
        .slot_wr_en(slot_wr_en), .slot_status(slot_status), .slot_cnt0(slot_cnt0),
        .slot_cnt1(slot_cnt1), .slot_last(slot_last),
        .gate_shut(gate_shut), .halted(halted),
        .tx_view()
    );

    /*ULT_INST*/
endmodule
