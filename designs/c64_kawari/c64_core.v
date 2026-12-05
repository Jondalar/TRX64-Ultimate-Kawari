// SPDX-License-Identifier: GPL-3.0-or-later
// The C64 part of c64_kawari: icepi's c64_top with its unused interfaces
// tied off, and block RAM for its memory port. Synthesized out of context and
// cached (tools/vivado_lib.tcl), so a change in top.v does not resynthesize it.
//
// Machine pause (T12 B): the C64 runs on gclk, clk through a BUFGCE in top.v
// whose CE is gate_ce. halt_req stops that clock right after a phi2 falling
// edge, so the VIC, CPU (mid-instruction as it is), CIAs with their TOD, SID,
// REU, cartridge and keyboard scan all stop on the same cycle boundary; only
// c64_mem's second port (the app's RAM DMA, the text layer) stays on clk. A bus DMA
// byte while halted opens the clock until its cycle is over: the first one
// also holds the CPU (RDY at its next read, as under the REU) for the rest of
// the pause, so each byte costs the machine one cycle, the way a real DMA
// does. Resume waits until the clock has been stopped for a whole number of
// VIC frames, so the VIC stays where vic_scaler's 1080p frame expects it.
//
// System Mode (T40, vmode from mode_ctl.v: 0 PAL, 1 NTSC, 2 PAL-60, 3
// NTSC-50; it changes only while the machine is halted or the clock stopped):
// the mode in use (vm) follows it with the gate open: the VIC restarts (kawari
// reset_req for 8 clocks), everything else keeps its state. The app's RELOAD
// (K1.6, kw_eeprom.v) restarts it the same way. With its EEPROM (HAVE_EEPROM)
// Kawari's reset lasts while it reads the image (its warm-up and chip passes,
// 2 x 16384 x 8 clocks, 8.3 ms; no PHI2 then): kept from the CPU and the
// other chips until it ends. The chip model is the image's (K1 D17), not the
// System Mode's: the app keeps the two in step.
module c64_core #(
    // flags as icepi's firmware/main.h numbers them: CIA and SID model, dual
    // SID, pan, auto mono, VA delay and fire = space as in icepi's reset value;
    // joystick invert off (joy1 = port 1, joy2 = port 2); REU off (bit 12 comes from reu_en);
    // overlay, DolphinDOS ROM and IEC disconnect off; cartridge (bit 11) when
    // the app has set a cartridge type. Bit 0 = 1: 8521 CIAs, 0: 6526.
    parameter [15:0] C64_FLAGS = 16'b0000_0001_0011_1111,
    parameter        SLOT_EN = 1,               // the real expansion port (slot_port.v); 0: idle
    parameter [22:0] TURBO_HOLD = 23'h400000    // T29: 2^22 PHI2 cycles at normal speed after a reset
) (
    input  wire       clk,                  // dot4x: 31.5278 MHz PAL (T40: per System Mode)
    input  wire       gclk,                 // clk through the BUFGCE, CE = gate_ce
    output wire       gate_ce,
    input  wire       rst,                  // sync to clk
    input  wire       halt_req,             // pause the whole machine (clk)
    output wire       halted,               // it is paused (also during a DMA's cycle)
    input  wire [1:0] vmode,                // System Mode (T40), see above
    input  wire       snd_clk,              // the SID's sample side (audio MCLK, 12.29 MHz)
    input  wire       snd_rst,              // sync to snd_clk
    input  wire       audio_sample_en,      // snd_clk, 48 kHz (the I2S frame)
    output wire signed [23:0] audio_l, audio_r, // snd_clk
    // T25.1 SID engine (cores/trx_sid): clk2x = 2 x clk from the same MMCM,
    // not gated (the engine idles between C64 cycles); the app's UltiSID
    // registers (quasi-static), filter curve writes (sid_cv_clk = the app's
    // clock), envelope levels (asynchronous read)
    input  wire       clk2x,
    input  wire [15:0] sid_cfg_base,
    input  wire [15:0] sid_cfg_mask,
    input  wire [2:0] sid_cfg_split,
    // T37 SID sockets: the app's C64_SID1/2_EN/BASE/MASK and C64_STEREO_ADDRSEL (0 Off, 1-5 = A5-A9),
    // any clock, quasi-static (synchronized here)
    input  wire [1:0] sock_en,
    input  wire [15:0] sock_base,
    input  wire [15:0] sock_mask,
    input  wire [2:0] stereo_sel,
    input  wire [1:0] sid_cfg_8580,
    input  wire [1:0] sid_cfg_res,
    input  wire [3:0] sid_cfg_digi,
    input  wire [49:0] sid_cfg_rs8,
    output wire       sid_resid8,       // CAPS3 b0 of trx_io: the 8-SID reDIP with the T25.5 filter control
    input  wire       sid_cv_clk,
    input  wire       sid_cv_we,
    input  wire [11:0] sid_cv_addr,
    input  wire [7:0] sid_cv_wdata,
    input  wire [4:0] sid_lv_addr,
    output wire [7:0] sid_lv_data,
    input  wire [31:0] sid_mix_gains,       // U64_AUDIO_MIXER bytes 0-3 (T25.3; quasi-static)
    input  wire [31:0] sid_mix_gains2,      // bytes 8-11: Sampler L / R (T25.6; quasi-static)
    // T25.6 sampler (trx_sampler.v): enable (C64_SAMPLER_ENABLE, any clock), the app's byte window (toggle
    // handshake, trx_io page 8), the DDR2 read it asks the REU's port for (toggle handshake, top.v)
    input  wire       smp_en,
    input  wire       smp_a_tgl,
    input  wire       smp_a_we,
    input  wire [7:0] smp_a_addr,
    input  wire [7:0] smp_a_wdata,
    output wire       smp_a_rs_tgl,
    output wire [7:0] smp_a_rdata,
    output wire       smp_f_req_tgl,
    output wire [26:0] smp_f_addr,
    input  wire       smp_f_done_tgl,
    input  wire [31:0] smp_f_data,
    output wire [3:0] pix_color,            // VIC pixel stream (clk): index, raster x, line,
    output wire [9:0] pix_x,
    output wire [8:0] pix_y,
    output wire       pix_h,                //   the half dot ({pix_x, pix_h} = Kawari's hires_raster_x)
    output wire [22:0] pal_w,               // Kawari's colour register writes {we, index, R6 G6 B6} (clk)
    output wire [27:0] luma_o,              // Kawari's composite registers (vicii_kawari.v) (clk)
    output wire [8:0] kw_flags,             // K1.8: Kawari's display flags (vicii_kawari.v flags_o; clk, quasi-static)
    output wire [1:0] kw_chip_o,            // K1.8: the chip model Kawari runs (common.vh CHIP*; clk, changes in Kawari's reset)
    // K1.6 Kawari's settings EEPROM (kw_eeprom.v): the app's byte window (toggle handshake, trx_io page 9), a toggle per
    // byte Kawari wrote (trx_io's IRQ cause b1)
    input  wire       kw_a_tgl,
    input  wire       kw_a_we,
    input  wire [10:0] kw_a_addr,
    input  wire [7:0] kw_a_wdata,
    output wire       kw_a_rs_tgl,
    output wire [7:0] kw_a_rdata,
    output wire       kw_wr_tgl,
    output wire [4:0] leds,
    input  wire [63:0] keys,                // board keyboard (clk), col*8 + row
    input  wire [4:0] joy1, joy2,           // up, down, left, right, fire (clk)
    input  wire       restore,
    input  wire       freeze_btn,           // a freezer cartridge's button, held (clk)
    // U29: the joystick ports' POT lines (c64_top, cores/trx_sid/rtl/pot_port.v): the comparators X1 Y1 X2 Y2 synchronised to clk,
    // the SID's discharge phase (gclk) for PADDLE_DIS / PADDLE_ADJ (top.v pot_pins), POT_MODE b0 and POT_X1 / POT_Y1 (trx_io,
    // the app's clock, quasi-static: pot_port takes them in)
    input  wire [3:0] pot_cmp,
    output wire       pot_dis,
    input  wire       pot_mode,
    input  wire [7:0] pot_x1,
    input  wire [7:0] pot_y1,
    input  wire [15:0] dbg_addr,            // the second port into the C64 RAM (clk; top.v: the DMA window, the text layer)
    input  wire       dbg_we,
    input  wire [7:0] dbg_wdata,
    output wire [7:0] dbg_rdata,
    // REU memory (icepi's p1 port: 16-bit words, valid/ready, rdata_valid later)
    output wire [23:0] reu_cmd_addr,
    output wire       reu_cmd_we,
    output wire       reu_cmd_valid,
    input  wire       reu_cmd_ready,
    output wire [15:0] reu_wdata,
    output wire [1:0] reu_wdata_we,
    input  wire [15:0] reu_rdata,
    input  wire       reu_rdata_valid,
    input  wire       reu_en,               // the app's REU_ENABLE (clk, quasi-static): REU present
    input  wire [2:0] reu_size,             // the app's REU_SIZE: 0 = 128 KB ... 7 = 16 MB (address mask)
    input  wire       cpu_reset_req,        // hold the CPU in reset (clk)
    input  wire       cpu_pause_req,        // stop the CPU at the next read cycle (clk)
    // T29 turbo (c64_turbo.v): the app's setting (page "011" 0x02, 0x2D and
    // the strobe 0x2E as a toggle; quasi-static), the engine's status words
    // and the clear of its sticky "ran" bit (a clk pulse), whether the engine
    // drives the CPU now; dbg_req: the outside wants c64_mem's second port in this clock
    input  wire [7:0] turbo_en,
    input  wire [7:0] turbo_prefer,
    input  wire       turbo_upd_tgl,
    output wire [31:0] turbo_stat,
    output wire [31:0] turbo_w1,
    output wire [31:0] turbo_w2,
    input  wire       turbo_ran_clr,
    output wire       turbo_on,
    input  wire       dbg_req,
    // cartridge (cart_slot): the app's CART_TYPE (taken at every CPU reset and
    // with a force), kill/force toggles, ACTIVE back; its requests to DDR2
    // (line fetches, byte writes) for cart_fill, which writes the cache's block
    // RAM in cart_wclk; for trx_io in the app's clock: the flash responder's
    // configuration (static while used), its pending operation, ACK and cache
    // invalidation (toggles), EEPROM changes, the GMod2 EEPROM's second port
    input  wire [7:0] cart_type,
    input  wire       cart_kill_tgl,
    input  wire       cart_force_tgl,
    output wire       cart_active,
    input  wire       cart_wclk,
    output wire       cart_req_tgl,
    output wire       cart_req_we,
    output wire [23:0] cart_req_addr,
    output wire [7:0] cart_req_data,
    output wire [5:0] cart_req_slot,
    output wire       cart_req_cached,
    input  wire       cart_ack_tgl,
    input  wire [7:0] cart_fill_be,
    input  wire [8:0] cart_fill_addr,
    input  wire [63:0] cart_fill_data,
    input  wire       cart_fl_enable,
    input  wire [15:0] cart_fl_magic1,
    input  wire [15:0] cart_fl_magic2,
    input  wire [15:0] cart_fl_mask,
    input  wire [23:0] cart_fl_id,
    input  wire [343:0] cart_desc,      // the cartridge's descriptor (trx_io page 4; static around reset)
    output wire       cart_evt_tgl,
    output wire [33:0] cart_evt_word,
    input  wire       cart_fl_ack_tgl,
    input  wire       cart_inval_tgl,
    output wire       cart_ee_tgl,
    input  wire       cart_ee_clk,
    input  wire [10:0] cart_ee_addr,
    input  wire       cart_ee_we,
    input  wire [7:0] cart_ee_wdata,
    output wire [7:0] cart_ee_rdata,
    // the Ultimate app's DMA as C64 bus cycles (clk), while the CPU is paused:
    // req pulses with addr/we/wdata, done pulses with rdata
    input  wire       dma_req,
    input  wire [15:0] dma_addr,
    input  wire       dma_we,
    input  wire [7:0] dma_wdata,
    output wire       dma_done,
    output wire [7:0] dma_rdata,
    input  wire       ultimax,              // C64_MODE bit 1 (clk)
    // serial bus (clk), '0' = line low: the C64's own pulls out, the bus in
    output wire       iec_atn_o, iec_clk_o, iec_data_o,
    input  wire       iec_atn_i, iec_clk_i, iec_data_i,
    // dbg_rom: the second RAM port reads and writes the ROM block (c64_mem.v)
    input  wire       dbg_rom,
    output wire       gate_shut,            // halted, the C64's clock stopped and no DMA cycle open
    // colour RAM second port (clk), low nibble, read data one clock later
    input  wire [9:0] cram_addr,
    input  wire       cram_we,
    input  wire [3:0] cram_wdata,
    output wire [3:0] cram_rdata,
    // the UCI's slot side (uci_unit.vhd, T28; clk): the bus address now;
    // io_ev pulses one clock after each phi2 falling edge with that edge's
    // address, data, direction and whether it was a real access to
    // $DE00-$DFFF with I/O mapped; a read takes io_dout while io_oe (before
    // the REU and the cartridge); io_irq is one more C64 IRQ source
    output wire [15:0] bus_addr,
    output reg        io_ev = 1'b0,
    output reg [15:0] io_ev_addr = 16'd0,
    output reg  [7:0] io_ev_data = 8'd0,
    output reg        io_ev_we = 1'b0,
    output reg        io_ev_io = 1'b0,
    // T62 G17: a CPU write to $D7FF (I/O mapped), one clock after the phi2 falling edge that ends it
    output reg        d7ff_ev = 1'b0,
    output reg  [7:0] d7ff_data = 8'd0,
    input  wire       io_oe,
    input  wire [7:0] io_dout,
    input  wire       io_irq,
    // the real expansion port (T16, slot_port.v; clk): the app's
    // C64_BUS_INTERNAL/EXTERNAL (quasi-static), SLOT_CTRL's ROM write enable,
    // SLOT_STATUS and the counters; the pins (top.v has the buffers)
    input  wire [3:0] slot_int,
    input  wire [3:0] slot_ext,
    input  wire       slot_wr_en,
    output wire [31:0] slot_status,
    output wire [31:0] slot_cnt0,
    output wire [31:0] slot_cnt1,
    output wire [31:0] slot_last,
    output wire [15:0] slot_a,
    output wire       slot_ahi_t,           // 1: A12-A15 and R/W released
    output wire       slot_rw,
    output wire [7:0] slot_d_o,
    output wire       slot_d_t,             // 1: D0-D7 not driven
    input  wire [7:0] slot_d_i,
    output wire       slot_adir, slot_aoen, slot_ddir, slot_doen,
    output wire       slot_roml, slot_romh, slot_io1, slot_io2,
    output wire       slot_phi2, slot_dotclk, slot_ba, slot_rst_o,
    output wire       slot_sid1, slot_sid2, slot_sid_a,    // T37: SLOT_SID1n/2n (low = selected), SLOT_SID_ADDR
    input  wire       slot_game, slot_exrom, slot_dma, slot_irq, slot_nmi, slot_rst_i
);
    wire [23:0] mem_cmd_addr;
    wire        mem_cmd_we, mem_cmd_valid, mem_cmd_ready;
    wire [15:0] mem_wdata, mem_rdata;
    wire  [1:0] mem_wdata_we;
    wire        mem_wdata_ready, mem_rdata_valid;
    wire        usb_dp_0, usb_dn_0, usb_dp_1, usb_dn_1;

    // the real port's side (slot_port below)
    wire        s_rom, s_io1_rd, s_io2_rd, s_io2_ext, s_irq_ext, s_present, s_game, s_exrom;
    wire        s_irq, s_nmi, s_rst_req, xc_vic, xc_ba;
    wire [11:0] xc_vaddr;
    wire  [7:0] s_dout;
    wire        port_rd;                    // this read is the port's
    // T37: the app's socket registers into clk; sk_sel[n] = this bus cycle is an access of socket n+1
    (* ASYNC_REG = "TRUE" *) reg [36:0] sk_c1 = 37'd0, sk_c = 37'd0;
    always @(posedge clk) begin
        sk_c1 <= {stereo_sel, sock_mask, sock_base, sock_en};
        sk_c  <= sk_c1;
    end
    wire  [1:0] sk_sel;
    wire        sk_we;                      // a socket cycle writes (not xc_we: the cartridge models must not see it)
    wire        cpu_rst_in = cpu_reset_req || s_rst_req;

    // bit 11, the cartridge: a CRT, or a resource of the real port (taken at reset)
    wire [15:0] flags = C64_FLAGS | {3'd0, reu_en, cart_type[4:0] != 5'd0 || s_present, 11'd0};

    wire [15:0] xc_addr;
    wire  [7:0] xc_din, xc_dout;
    wire        xc_we, xc_roml, xc_romh, xc_io1, xc_io2, xc_phi2_p, xc_phi2_h, xc_phi2_n, xc_reset;
    wire        xc_exrom, xc_game, xc_nmi, xc_irq, xc_io2_we_valid, xc_wait;
    wire        x_io_sel, x_io_we, x_dbg_we;
    // T29: the turbo CPU's port into c64_mem's second port, the words of its state
    wire [15:0] tb_addr;
    wire [14:0] tb_raddr;
    wire        tb_we, tb_took;
    wire  [7:0] tb_wdata, tb_ram_lo, tb_ram_hi, tb_rom_lo, tb_rom_hi;
    wire        turbo_inh;

    // ---- the gate (clk) ---------------------------------------------------------
    // ce is the CE for the next gclk edge; ce_d the one for the edge just past,
    // so a gclk register read here is fresh when ce_d is set. Pulses into the
    // C64 are handed over only with ce set; pulses out of it count only with
    // ce_d set (a stopped register keeps showing its last value).
    // dot4x clocks per VIC frame: 312 x 63 x 32 (PAL, NTSC-50), 263 x 65 x 32
    // (NTSC, PAL-60)
    reg  [1:0]  vm = 2'd0;                  // the System Mode the VIC runs in
    wire [19:0] FRAME = (vm == 2'd1 || vm == 2'd2) ? 20'd547040 : 20'd628992;
    reg        ce = 1'b1, ce_d = 1'b1;
    reg        halted_r = 1'b0;
    reg        held = 1'b0;                 // a DMA came with a pause on: CPU held until resume
    reg [19:0] shut = 20'd0;                // gclk edges left out, modulo FRAME
    reg        dma_hold = 1'b0;             // DMA request not yet taken by the C64
    reg        rv_hold = 1'b0;              // REU read data not yet taken
    wire       dma_busy;
    wire       g_dma_done, g_reu_valid;
    wire       run = !halt_req || rst || cpu_rst_in;
    reg  [19:0] res_at = 20'd628991;      // shut count at which a stop may end: whole frames
    always @(posedge clk) res_at <= FRAME - 1;
    wire       dma_in = dma_req || dma_hold;
    always @(posedge clk) begin
        ce_d     <= ce;
        dma_hold <= dma_in && !ce;
        rv_hold  <= (rv_hold || reu_rdata_valid) && !ce;
        if (!ce) shut <= shut >= FRAME - 1 ? 20'd0 : shut + 1'b1;
        if (dma_in && (!run || halted_r)) held <= 1'b1;
        if (ce) begin
            // stop with this edge, the phi2 falling one, unless a DMA needs more
            if ((!run || halted_r) && xc_phi2_n && !dma_busy && !dma_in && !turbo_on) begin
                ce       <= 1'b0;
                halted_r <= 1'b1;
            end
        end else if (dma_in) begin
            ce <= 1'b1;                     // the DMA's cycle (and the CPU's way to a read)
        end else if (run && shut == res_at) begin
            ce       <= 1'b1;               // whole frames left out: go on
            halted_r <= 1'b0;
            held     <= 1'b0;
            shut     <= 20'd0;
        end
        if (rst) begin
            ce <= 1'b1; halted_r <= 1'b0; held <= 1'b0; shut <= 20'd0;
        end
    end

    // the UCI's bus events: the edge that ends a CPU half (ce: gclk takes it)
    assign bus_addr = xc_addr;
    always @(posedge clk) begin
        io_ev <= ce && xc_phi2_n;
        d7ff_ev <= ce && xc_phi2_n && x_dbg_we;
        if (ce && xc_phi2_n && x_dbg_we) d7ff_data <= xc_din;
        if (ce && xc_phi2_n) begin
            io_ev_addr <= xc_addr;
            io_ev_data <= xc_din;
            io_ev_we   <= x_io_we;
            io_ev_io   <= x_io_sel;
        end
    end

    // T40: a new System Mode restarts the VIC's timing with the gate open; so does the app's RELOAD (K1.6)
    reg  [5:0]  trst = 6'd0;                // clocks of the restart left
    wire        kw_reload_tgl, kw_vic_rst;
    reg         kw_reload_ack = 1'b0;       // the RELOAD toggle taken
    reg         kw_hold = 1'b0;             // a restart's Kawari reset not over yet
    always @(posedge clk) begin
        if (trst != 6'd0) begin
            if (ce) trst <= trst - 6'd1;
        end else if (ce && (vm != vmode || kw_reload_tgl != kw_reload_ack)) begin
            vm   <= vmode;
            trst <= 6'd63;
            kw_reload_ack <= kw_reload_tgl;
        end
        // Kawari's reset rises with reset_req (patch trx64uk 09) and falls after its chip pass
        if (trst > 6'd55) kw_hold <= 1'b1;
        else if (trst == 6'd0 && !kw_vic_rst) kw_hold <= 1'b0;
        if (rst) begin vm <= vmode; trst <= 6'd0; kw_reload_ack <= kw_reload_tgl; kw_hold <= 1'b0; end
    end
    wire vic_trst      = trst > 6'd55;      // kawari reset_req: 8 gclk edges
    wire vic_trst_mask = trst != 6'd0 || kw_hold;   // its reset kept from the CPU and the chips

    // K1.6 Kawari's settings EEPROM: its SPI lines, the live push into its overlay registers, the chip it runs
    wire        kw_spi_c, kw_spi_d, kw_spi_s, kw_spi_q, kw_hw_tgl, kw_hw_ack;
    wire  [7:0] kw_hw_a, kw_hw_d;
    wire  [1:0] kw_chip;
    assign kw_chip_o = kw_chip;
    kw_eeprom kwe (
        .clk(clk), .spi_c(kw_spi_c), .spi_d(kw_spi_d), .spi_s(kw_spi_s), .spi_q(kw_spi_q),
        .a_tgl(kw_a_tgl), .a_addr(kw_a_addr), .a_we(kw_a_we), .a_wdata(kw_a_wdata),
        .a_rs_tgl(kw_a_rs_tgl), .a_rdata(kw_a_rdata), .wr_tgl(kw_wr_tgl),
        .chip(kw_chip), .vic_rst(kw_vic_rst), .reload_tgl(kw_reload_tgl), .reload_ack(kw_reload_ack),
        .hw_tgl(kw_hw_tgl), .hw_a(kw_hw_a), .hw_d(kw_hw_d), .hw_ack(kw_hw_ack));

    assign gate_ce = ce;
    assign halted  = halted_r;
    assign dma_done = g_dma_done && ce_d;
    assign reu_cmd_valid = g_reu_valid && ce;

    // T25.6: the Ultimate Audio sampler on the slot bus ($DF20-$DFFF), next to the UCI (or-ed above)
    wire        smp_oe, smp_irq;
    wire  [7:0] smp_dout;
    wire signed [22:0] smp_l, smp_r;
    trx_sampler smp (
        .clk(clk), .clk2x(clk2x), .rst(rst), .vmode(vm), .c64_en(smp_en),
        .bus_addr(xc_addr), .io_ev(io_ev), .io_ev_addr(io_ev_addr), .io_ev_data(io_ev_data),
        .io_ev_we(io_ev_we), .io_ev_io(io_ev_io), .oe(smp_oe), .dout(smp_dout), .irq(smp_irq),
        .a_tgl(smp_a_tgl), .a_we(smp_a_we), .a_addr(smp_a_addr), .a_wdata(smp_a_wdata),
        .a_rs_tgl(smp_a_rs_tgl), .a_rdata(smp_a_rdata),
        .f_req_tgl(smp_f_req_tgl), .f_addr(smp_f_addr), .f_done_tgl(smp_f_done_tgl), .f_data(smp_f_data),
        .smp_l(smp_l), .smp_r(smp_r));

    c64_top #(
        .C1541_EXTERNAL_ROM(0),
        .C1541(0),                          // the app's drive is outside (iec_bus.v)
        .TURBO_HOLD(TURBO_HOLD),
        .SYS_CLK_FREQUENCY(31_527_778),
        .TMDS_CLK_FREQUENCY(27_586_806)
    ) c64 (
        .clk(gclk), .rst(rst),
        .vic_reset_req(1'b0), .cpu_reset_req(cpu_rst_in), .cpu_pause_req(cpu_pause_req || held || dma_busy),
        .gate_ce(ce), .turbo_inhibit(turbo_inh),
        .tcfg_en(turbo_en), .tcfg_prefer(turbo_prefer), .tcfg_upd_tgl(turbo_upd_tgl),
        .tb_addr(tb_addr), .tb_raddr(tb_raddr), .tb_we(tb_we), .tb_wdata(tb_wdata),
        .tb_ram_lo(tb_ram_lo), .tb_ram_hi(tb_ram_hi), .tb_rom_lo(tb_rom_lo), .tb_rom_hi(tb_rom_hi), .tb_took(tb_took),
        .turbo_stat(turbo_stat), .turbo_w1(turbo_w1), .turbo_w2(turbo_w2), .turbo_pack(),
        .turbo_ld(1'b0), .turbo_ld_pack(32'd0),
        .turbo_ran_clr(turbo_ran_clr), .turbo_on(turbo_on),
        .vmode(vm), .vic_trst(vic_trst), .vic_trst_mask(vic_trst_mask),

        .mem_cmd_addr(mem_cmd_addr), .mem_cmd_we(mem_cmd_we), .mem_cmd_valid(mem_cmd_valid),
        .mem_cmd_ready(mem_cmd_ready), .mem_wdata(mem_wdata), .mem_wdata_we(mem_wdata_we),
        .mem_wdata_ready(mem_wdata_ready), .mem_rdata(mem_rdata), .mem_rdata_valid(mem_rdata_valid),

        .reu_mem_cmd_addr(reu_cmd_addr), .reu_mem_cmd_we(reu_cmd_we),
        .reu_mem_cmd_valid(g_reu_valid), .reu_mem_cmd_ready(reu_cmd_ready),
        .reu_mem_wdata(reu_wdata), .reu_mem_wdata_we(reu_wdata_we), .reu_mem_wdata_ready(1'b1),
        .reu_mem_rdata(reu_rdata), .reu_mem_rdata_valid((reu_rdata_valid || rv_hold) && ce),

        .leds(leds),
        // kawari's own 576p DVI output is not used (vic_scaler takes the
        // native pixels); this clock times the SID's sample side.
        .tmds_clk(snd_clk), .tmds_rst(snd_rst),
        .tmds_0(), .tmds_1(), .tmds_2(),

        .usb_clk(gclk), .usb_rst(1'b1),
        .usb_dp_0(usb_dp_0), .usb_dn_0(usb_dn_0), .usb_pullup_dp_0(), .usb_pullup_dn_0(),
        .usb_dp_1(usb_dp_1), .usb_dn_1(usb_dn_1), .usb_pullup_dp_1(), .usb_pullup_dn_1(),

        .flags(flags), .reu_size(reu_size),

        .iec_data_out(iec_data_o), .iec_clk_out(iec_clk_o), .iec_atn_out(iec_atn_o),
        .iec_data_in(iec_data_i), .iec_clk_in(iec_clk_i), .iec_atn_in(iec_atn_i),

        .drive_rom_en(), .drive_rom_addr(), .drive_rom_dout(32'hFFFFFFFF),
        .drive_shmem_en(), .drive_shmem_addr(), .drive_shmem_din(),
        .drive_shmem_dout(32'h0), .drive_shmem_we(),
        .block_lba(), .block_cnt(), .block_rd(), .block_wr(), .block_ack(1'b0),
        .img_id(16'h0), .img_readonly(1'b1), .img_present(1'b0), .img_mounted(1'b0),

        .overlay_pixel(24'h0), .overlay_pixel_x(), .overlay_pixel_y(), .overlay_pixel_valid(1'b0),
        .hid_key_report_out(), .hid_key_modifiers_out(), .hid_key_0_out(),

        .tape_play_toggle(1'b0), .tape_cass_sense_n(), .tape_cass_motor_n(),
        .tap_fifo_rd_data(8'h0), .tap_fifo_rd_valid(1'b0), .tap_fifo_rd_en(),
        .ps2_fifo_rd_en(), .ps2_fifo_rd_data(8'h0), .ps2_fifo_rd_valid(1'b0),

        .cart_flags(16'h0300),          // icepi's own cartridge: unused (ext_cart_en)
        .flash_enable(1'b0), .flash_magic1(16'h0), .flash_magic2(16'h0), .flash_mask(16'h0),
        .flash_id_mfr(8'h0), .flash_id_dev(8'h0), .flash_id_ofs(8'h0),
        .flash_evt_0(), .flash_evt_pulse(), .flash_ack(1'b0), .eeprom_written(),

        .kbd_overlay_pulse(), .kbd_reset_pulse(), .kbd_tape_play_pulse(),

        .vic_pix_color(pix_color), .vic_pix_x(pix_x), .vic_pix_y(pix_y), .vic_pix_h(pix_h),
        .vic_pal_w(pal_w), .vic_luma_o(luma_o), .vic_flags_o(kw_flags),
        .vic_spi_c(kw_spi_c), .vic_spi_d(kw_spi_d), .vic_spi_s(kw_spi_s), .vic_spi_q(kw_spi_q),
        .vic_hw_tgl(kw_hw_tgl), .vic_hw_a(kw_hw_a), .vic_hw_d(kw_hw_d), .vic_hw_ack(kw_hw_ack),
        .vic_chip(kw_chip), .vic_rst(kw_vic_rst),

        .ext_keys(keys), .ext_joy1(joy1), .ext_joy2(joy2), .ext_restore(restore),
        .pot_cmp(pot_cmp), .pot_dis(pot_dis), .pot_mode(pot_mode), .pot_x1(pot_x1), .pot_y1(pot_y1),
        .ext_audio_sample_en(audio_sample_en), .audio_word_0(audio_l), .audio_word_1(audio_r),
        .clk2x(clk2x), .sid_cfg_base(sid_cfg_base), .sid_cfg_mask(sid_cfg_mask),
        .sid_cfg_split(sid_cfg_split), .sid_cfg_8580(sid_cfg_8580), .sid_cfg_res(sid_cfg_res),
        .sid_cfg_digi(sid_cfg_digi), .sid_cfg_rs8(sid_cfg_rs8), .sid_cv_clk(sid_cv_clk), .sid_cv_we(sid_cv_we),
        .sid_cv_addr(sid_cv_addr), .sid_cv_wdata(sid_cv_wdata),
        .sid_lv_addr(sid_lv_addr), .sid_lv_data(sid_lv_data), .sid_mix_gains(sid_mix_gains),
        .sid_mix_gains2(sid_mix_gains2), .smp_l(smp_l), .smp_r(smp_r),
        .ext_io2_wr(), .ext_io_addr(), .ext_io_data(),
        .ext_dma_req(dma_in && ce), .ext_dma_addr(dma_addr), .ext_dma_we(dma_we),
        .ext_dma_wdata(dma_wdata), .ext_dma_done(g_dma_done), .ext_dma_rdata(dma_rdata),
        .ext_ultimax(ultimax),
        .ext_io_sel(x_io_sel), .ext_io_we(x_io_we), .ext_dbg_we(x_dbg_we), .ext_io_oe(io_oe | smp_oe), .ext_io_dout(smp_oe ? smp_dout : io_dout),
        .ext_io_irq(io_irq | smp_irq),
        .ext_cart_en(1'b1),
        .ext_cart_addr(xc_addr), .ext_cart_din(xc_din), .ext_cart_we(xc_we),
        .ext_cart_roml(xc_roml), .ext_cart_romh(xc_romh), .ext_cart_io1_cen(xc_io1),
        .ext_cart_io2_cen(xc_io2), .ext_cart_phi2_p(xc_phi2_p), .ext_cart_phi2_h(xc_phi2_h),
        .ext_cart_phi2_n(xc_phi2_n), .ext_cart_reset(xc_reset),
        .ext_cart_vic(xc_vic), .ext_cart_vaddr(xc_vaddr), .ext_cart_ba(xc_ba),
        .ext_cart_exrom(s_rom ? s_exrom : xc_exrom), .ext_cart_game(s_rom ? s_game : xc_game),
        .ext_cart_dout(port_rd ? s_dout : xc_dout),
        .ext_cart_nmi(xc_nmi || (s_irq_ext && s_nmi)), .ext_cart_irq(xc_irq || (s_irq_ext && s_irq)),
        .ext_cart_io2_we_valid(xc_io2_we_valid || s_io2_ext),
        .ext_cart_wait(xc_wait), .ext_dma_busy(dma_busy),
        .sock_en(sk_c[1:0]), .sock_base(sk_c[17:2]), .sock_mask(sk_c[33:18]), .ext_cart_sock(sk_sel), .ext_cart_sock_we(sk_we),
        // the state bus's ports of the chips (ARCH-lean-state-access §4-§5): no reader, no load (K1 D8)
        .sb_vic(), .sb_cia1(), .sb_cia2(), .sb_cia1_port(),
        .sb_cia2_port(), .sb_cpu_regs(), .sb_cpu_next(), .sb_cpu_pc(), .sb_cpu_sync(), .sb_cpu_intg(),
        .sb_cpu_rdy(), .sb_cpu_bus(),
        .sb_ld_cpu(1'b0), .sb_stg_cpu(209'd0), .sb_cur_cpu(),
        .sb_ld_cia1(1'b0), .sb_stg_cia1(363'd0), .sb_cur_cia1(),
        .sb_ld_cia2(1'b0), .sb_stg_cia2(363'd0), .sb_cur_cia2(),
        .sb_vic_access(), .sb_reu_busy(),
        .sb_cpu_port(), .sb_cart(),
        .cram_clk(clk), .cram_addr(cram_addr), .cram_we(cram_we), .cram_wdata(cram_wdata),
        .cram_rdata(cram_rdata)
    );

    cart_slot cart (
        .clk(gclk),
        .cart_type(cart_type), .desc(cart_desc), .cart_kill_tgl(cart_kill_tgl), .cart_force_tgl(cart_force_tgl),
        .cart_active(cart_active),
        .addr(xc_addr), .din(xc_din), .we(xc_we), .roml_n(xc_roml), .romh_n(xc_romh),
        .io1_n(xc_io1), .io2_n(xc_io2), .phi2_p(xc_phi2_p), .phi2_h(xc_phi2_h), .phi2_n(xc_phi2_n),
        .reset(xc_reset), .exrom(xc_exrom), .game(xc_game), .dout(xc_dout), .nmi(xc_nmi),
        .irq(xc_irq), .io2_we_valid(xc_io2_we_valid), .wait_cpu(xc_wait),
        .req_tgl(cart_req_tgl), .req_we(cart_req_we), .req_addr(cart_req_addr),
        .req_data(cart_req_data), .req_slot(cart_req_slot), .req_cached(cart_req_cached),
        .ack_tgl(cart_ack_tgl),
        .fill_clk(cart_wclk), .fill_be(cart_fill_be), .fill_addr(cart_fill_addr),
        .fill_data(cart_fill_data),
        .fl_enable(cart_fl_enable), .fl_magic1(cart_fl_magic1), .fl_magic2(cart_fl_magic2),
        .fl_mask(cart_fl_mask), .fl_id(cart_fl_id), .evt_tgl(cart_evt_tgl), .evt_word(cart_evt_word),
        .fl_ack_tgl(cart_fl_ack_tgl), .inval_tgl(cart_inval_tgl), .ee_tgl(cart_ee_tgl),
        .ee_clk(cart_ee_clk), .ee_addr(cart_ee_addr), .ee_we(cart_ee_we), .ee_wdata(cart_ee_wdata),
        .ee_rdata(cart_ee_rdata), .freeze(freeze_btn)
    );

    // the real expansion port: ROML/ROMH/IO1/IO2 reads it serves, and reads of a SID socket (T37), take its data
    assign port_rd = ((!xc_roml || !xc_romh) && s_rom) || (!xc_io1 && s_io1_rd) || (!xc_io2 && s_io2_rd) ||
                     (sk_sel != 2'b00);
    slot_port #(.EN(SLOT_EN)) slot (
        .clk(clk), .rst(rst), .ce(ce), .ce_d(ce_d), .halted(halted_r),
        .bus_int(slot_int), .bus_ext(slot_ext), .cart_int(cart_type[4:0] != 5'd0),
        .rom_wr_en(slot_wr_en), .ultimax(ultimax), .own_reset(cpu_reset_req || rst),
        .phi2_p(xc_phi2_p), .cpu_reset(xc_reset), .vic(xc_vic), .vaddr(xc_vaddr), .ba(xc_ba),
        .addr(xc_addr), .din(xc_din), .we(xc_we || sk_we),
        .roml_n(xc_roml), .romh_n(xc_romh), .io1_n(xc_io1), .io2_n(xc_io2),
        .rom_port(s_rom), .io1_rd(s_io1_rd), .io2_rd(s_io2_rd), .io2_ext(s_io2_ext),
        .irq_ext(s_irq_ext), .present(s_present), .game(s_game), .exrom(s_exrom),
        .irq(s_irq), .nmi(s_nmi), .dout(s_dout), .reset_req(s_rst_req),
        .sock_sel(sk_sel), .sock_en(sk_c[1:0]), .stereo_sel(sk_c[36:34]),
        .p_sid1(slot_sid1), .p_sid2(slot_sid2), .p_sid_a(slot_sid_a),
        .status(slot_status), .cnt0(slot_cnt0), .cnt1(slot_cnt1), .last(slot_last),
        .p_addr(slot_a), .p_ahi_t(slot_ahi_t), .p_rw(slot_rw), .p_d_o(slot_d_o), .p_d_t(slot_d_t),
        .p_d_i(slot_d_i), .p_adir(slot_adir), .p_aoen(slot_aoen), .p_ddir(slot_ddir), .p_doen(slot_doen),
        .p_roml(slot_roml), .p_romh(slot_romh), .p_io1(slot_io1), .p_io2(slot_io2),
        .p_phi2(slot_phi2), .p_dotclk(slot_dotclk), .p_ba(slot_ba), .p_rst_o(slot_rst_o),
        .p_game(slot_game), .p_exrom(slot_exrom), .p_dma(slot_dma), .p_irq(slot_irq),
        .p_nmi(slot_nmi), .p_rst_i(slot_rst_i)
    );

    c64_mem mem (
        .clk(gclk), .dbg_clk(clk), .clk2x(clk2x), .dbg_req(dbg_req),
        .tb_addr(tb_addr), .tb_raddr(tb_raddr), .tb_we(tb_we), .tb_wdata(tb_wdata),
        .tb_ram_lo(tb_ram_lo), .tb_ram_hi(tb_ram_hi), .tb_rom_lo(tb_rom_lo), .tb_rom_hi(tb_rom_hi), .tb_took(tb_took),
        .cmd_addr(mem_cmd_addr), .cmd_we(mem_cmd_we), .cmd_valid(mem_cmd_valid),
        .cmd_ready(mem_cmd_ready), .wdata(mem_wdata), .wdata_we(mem_wdata_we),
        .wdata_ready(mem_wdata_ready), .rdata(mem_rdata), .rdata_valid(mem_rdata_valid),
        .dbg_addr(dbg_addr), .dbg_rom(dbg_rom), .dbg_we(dbg_we), .dbg_wdata(dbg_wdata),
        .dbg_rdata(dbg_rdata)
    );

    // T29 (spec §12.2 D7): a stop, a held CPU or DMA, a VIC restart: the engine
    // falls back to normal speed first
    assign turbo_inh = halt_req || cpu_rst_in || halted_r || held || dma_in || trst != 6'd0 || kw_hold || rst;

    assign gate_shut = halted_r && !ce && !ce_d;

`ifdef SID_MULTI
assign sid_resid8 = 1'b1;
`else
assign sid_resid8 = 1'b0;
`endif

endmodule
