// SPDX-License-Identifier: GPL-3.0-or-later
// Kawari's settings EEPROM for trx64uk (K1.6, docs/specs/K1-kawari-core.md §4 K1.6; K1 D13, D14, D17).
//
// Kawari built with HAVE_EEPROM (vicii_kawari.vh) talks to an SPI EEPROM (an M95160 on its own boards) through
// registers_eeprom.vi: at each restart a warm-up pass, a pass in reset that takes the chip model, and a pass that writes
// every byte into its overlay registers (palette, lumas, ...); a register written by the C64 with the persist flag set
// becomes one WRITE of that byte. This module answers those commands from a 1 KiB image: READ (03), WREN (06), WRITE
// (02, one byte), RDSR (05: never busy), WRDI (04); nothing else (no page write, no identification page: Kawari sends
// neither; the utility's raw access needs the SPI lock open, which the wrapper keeps closed). Kawari addresses
// {6'b0, bank 2, register 8}: 1024 bytes, bank = the chip model for registers 0x20 and up, 0 below.
//
// The app keeps the image in its settings (D13) and reaches it here (trx_io page 9, a toggle per byte access):
//   0x000-0x3FF IMAGE   RW  the image, byte n = EEPROM address n
//   0x400       STATUS  R   b0 DIRTY: Kawari wrote the image since the last clear; b1 BUSY: a RELOAD not yet taken or
//                           Kawari in its reset (its chip pass; the registers pass follows with the C64 running);
//                           b2 LIVE: a live range is being pushed (until Kawari took its last register); b5:4 CHIP:
//                           the chip model Kawari runs
//   0x401       WCOUNT  R   +1 per byte Kawari wrote (wraps)
//   0x402       LIVE_LO RW  first register of a live range
//   0x403       LIVE_HI RW  last register; the write starts the push (or widens the one running)
//   0x404       CTRL    W   b0 clear DIRTY, b1 RELOAD: restart Kawari (c64_core.v: as a System Mode switch's VIC restart)
//   0x405-0x7FF         read 0, writes ignored
// Live path (D14): registers LIVE_LO..LIVE_HI of the running chip's bank, as far as they are the image's live settings
// (0x40-0x7F but every fourth, the unused byte of a colour; 0x80, 0x81; 0xA0-0xCF), go one by one from the image into
// Kawari's overlay registers through its host write port (trx64uk 09: no C64 bus cycle; Kawari takes one per PHI2 cycle
// in its VIC half, none while it reads the image or its clock is stopped).
//
// One clock: clk, the C64's dot4x before the machine pause's gate, so the app's window answers while the machine is
// paused. Kawari's SPI lines and its hw_ack are registers of the gated clock from the same source: levels here, a
// stopped clock shows no edge. The image is LUT RAM with one port: an SPI byte first, then the app's access, then the
// live push.
module kw_eeprom (
    input  wire        clk,
    // Kawari's SPI lines (vicii_kawari.v)
    input  wire        spi_c,
    input  wire        spi_d,
    input  wire        spi_s,               // select, low
    output reg         spi_q = 1'b1,
    // the app's byte window (trx_io page 9): address and data held from the toggle until the answer toggles back
    input  wire        a_tgl,
    input  wire [10:0] a_addr,
    input  wire        a_we,
    input  wire  [7:0] a_wdata,
    output reg         a_rs_tgl = 1'b0,
    output reg   [7:0] a_rdata = 8'd0,
    output reg         wr_tgl = 1'b0,       // a toggle per byte Kawari wrote (trx_io IRQ cause b1)
    // Kawari's state (clk levels)
    input  wire  [1:0] chip,
    input  wire        vic_rst,
    // RELOAD: c64_core.v restarts Kawari once per toggle and copies it to reload_ack
    output reg         reload_tgl = 1'b0,
    input  wire        reload_ack,
    // the live push into Kawari's overlay registers (vicii_kawari.v hw_*)
    output reg         hw_tgl = 1'b0,
    output reg   [7:0] hw_a = 8'd0,
    output reg   [7:0] hw_d = 8'd0,
    input  wire        hw_ack
);
    // ---- the image ------------------------------------------------------------------------------------------------
    // The bitstream's contents: Kawari's utility's factory settings for a PAL start (tools/kw_image.py), so Kawari's
    // first read after configuration finds a 6569R3 and the utility's defaults before the app has written anything.
    (* ram_style = "distributed" *) reg [7:0] img [0:1023];
    initial $readmemh("mem/kw_image.mem", img);

    // ---- Kawari's SPI commands ------------------------------------------------------------------------------------
    reg         c_q = 1'b1, s_q = 1'b1;
    reg   [5:0] bc = 6'd0;                  // clock rises since the select fell (32: a one-byte command complete)
    reg   [7:0] ins = 8'd0;
    reg  [15:0] adr = 16'd0;
    reg   [7:0] din = 8'd0;
    reg   [7:0] sh = 8'hFF;                 // the bits still to go out
    reg         wel = 1'b0;                 // write enable latch
    wire        c_rise = !spi_s && spi_c && !c_q;
    wire        c_fall = !spi_s && !spi_c && c_q;
    wire        s_rise = spi_s && !s_q;
    wire        sp_rd  = c_fall && bc == 6'd24 && ins == 8'h03;      // a READ's byte: its first bit goes out now
    wire        sp_wr  = s_rise && bc == 6'd32 && ins == 8'h02 && wel;

    // ---- the app's byte access ------------------------------------------------------------------------------------
    (* ASYNC_REG = "TRUE" *) reg [2:0] a_s = 3'b000;
    wire        a_ev = a_s[2] != a_s[1];
    reg         a_pend = 1'b0;
    reg  [10:0] a_a = 11'd0;
    reg         a_w = 1'b0;
    reg   [7:0] a_d = 8'd0;

    // ---- the live push --------------------------------------------------------------------------------------------
    reg         lv_on = 1'b0;
    reg   [7:0] lv_cur = 8'd0, lv_hi = 8'd0;
    reg   [7:0] lv_lo_w = 8'd0, lv_hi_w = 8'd0;   // LIVE_LO, LIVE_HI as written
    function live_reg(input [7:0] r);
        live_reg = (r[7:6] == 2'b01 && r[1:0] != 2'b11) || r == 8'h80 || r == 8'h81 || (r >= 8'hA0 && r <= 8'hCF);
    endfunction

    // ---- the one port -----------------------------------------------------------------------------------------------
    wire        sp_use = sp_rd || sp_wr;
    wire        ap_go  = a_pend && !sp_use;
    wire        lv_go  = lv_on && hw_tgl == hw_ack && !sp_use && !a_pend;
    wire  [9:0] m_a    = sp_use ? adr[9:0] : ap_go ? a_a[9:0] : {chip, lv_cur};
    wire        m_we   = sp_wr || (ap_go && a_w && !a_a[10]);
    wire  [7:0] m_d    = sp_wr ? din : a_d;
    wire  [7:0] m_q    = img[m_a];
    always @(posedge clk)
        if (m_we) img[m_a] <= m_d;

    reg         dirty = 1'b0;
    reg   [7:0] wcount = 8'd0;
    wire  [7:0] status = {2'b00, chip, 1'b0, lv_on || hw_tgl != hw_ack, (reload_tgl != reload_ack) || vic_rst, dirty};
    wire  [7:0] ld = ins == 8'h05 ? {6'd0, wel, 1'b0} : m_q;   // RDSR: never busy (b0 WIP 0)

    always @(posedge clk) begin
        // the SPI side
        c_q <= spi_c;
        s_q <= spi_s;
        if (spi_s)
            bc <= 6'd0;
        else if (c_rise) begin
            if (bc != 6'd63) bc <= bc + 6'd1;
            if (bc < 6'd8)       ins <= {ins[6:0], spi_d};
            else if (bc < 6'd24) adr <= {adr[14:0], spi_d};
            else if (bc < 6'd32) din <= {din[6:0], spi_d};
        end
        if (c_fall) begin
            // Kawari takes Q at the rise after this fall: the first bit of a byte goes out at the fall after its
            // command (RDSR) or its address (READ)
            if (bc == 6'd8 || bc == 6'd24) begin
                spi_q <= ld[7];
                sh    <= {ld[6:0], 1'b1};
            end else begin
                spi_q <= sh[7];
                sh    <= {sh[6:0], 1'b1};
            end
        end
        if (s_rise) begin
            if (bc == 6'd8 && ins == 8'h06) wel <= 1'b1;
            if (bc == 6'd8 && ins == 8'h04) wel <= 1'b0;
            if (sp_wr) wel <= 1'b0;
        end
        if (sp_wr) begin
            wcount <= wcount + 8'd1;
            wr_tgl <= ~wr_tgl;
        end

        // the app's side
        a_s <= {a_s[1:0], a_tgl};
        if (a_ev) begin
            a_pend <= 1'b1;
            a_a    <= a_addr;
            a_w    <= a_we;
            a_d    <= a_wdata;
        end
        dirty <= dirty | sp_wr;
        if (ap_go) begin
            a_pend   <= 1'b0;
            a_rs_tgl <= ~a_rs_tgl;
            a_rdata  <= 8'd0;
            if (!a_a[10])
                a_rdata <= m_q;
            else if (a_a[9:0] == 10'h000)
                a_rdata <= status;
            else if (a_a[9:0] == 10'h001)
                a_rdata <= wcount;
            else if (a_a[9:0] == 10'h002)
                a_rdata <= lv_lo_w;
            else if (a_a[9:0] == 10'h003)
                a_rdata <= lv_hi_w;
            if (a_w && a_a[10])
                case (a_a[9:0])
                10'h002: lv_lo_w <= a_d;
                10'h003: begin
                    lv_hi_w <= a_d;
                    if (lv_lo_w <= a_d) begin
                        lv_on <= 1'b1;
                        if (!lv_on || lv_lo_w < lv_cur) lv_cur <= lv_lo_w;
                        if (!lv_on || a_d > lv_hi) lv_hi <= a_d;
                    end
                end
                10'h004: begin
                    if (a_d[0]) dirty <= sp_wr;
                    if (a_d[1]) reload_tgl <= ~reload_tgl;
                end
                default: ;
                endcase
        end

        // the live push: one register per Kawari take
        if (lv_go) begin
            if (live_reg(lv_cur)) begin
                hw_a   <= lv_cur;
                hw_d   <= m_q;
                hw_tgl <= ~hw_tgl;
            end
            lv_cur <= lv_cur + 8'd1;
            if (lv_cur == lv_hi) lv_on <= 1'b0;
        end
    end
endmodule
