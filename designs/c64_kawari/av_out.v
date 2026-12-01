// SPDX-License-Identifier: GPL-3.0-or-later
// U23: the analogue picture on the A/V port (the 9-pin DIN of the C64U), following the VIC's own raster, in sys_clk (dot4x).
//
// Two modes, picked by C64_VIDEOFORMAT bit 2 (rgb_output; the app's "Analog Video Mode", as Gideon's firmware):
//   RGB (1):   AVID_R/G/B = R, G, B of the picture (Kawari's palette, K1 D15: kw_pal.v, as on HDMI; the layer over it), x 11/16 (white
//              175 = 0.7 V, the Sony-RGB preset of MultiCore's T259), black outside the picture; AVID_SYNCn = composite sync; AVID_FB = 1
//              (the SCART TV's RGB switch).
//   Y/C (0):   AVID_G = luma with sync (DIN 1), AVID_B = chroma (DIN 6), AVID_R = composite, luma + chroma (DIN 4); AVID_FB = 0.
//              The DIN's pins carry the C64's Y/C/CVBS, the same channels as RGB (T259 §5: the xdc names are the channels).
// Both follow the colour index every clock, so Kawari's hires modes (two colours a dot) come out at their full resolution.
// Words on [9:2] MSB first, IOB flops; AVID_CLK is the inverted sys_clk (top.v), so the DAC takes each word in the middle of its clock.
//
// The raster is the VIC's: the pixel stream (pix, px = raster_x, py = raster_line, one dot per 4 clocks), on one of three layouts:
// 63 x 312 (6569: PAL, NTSC-50), 65 x 263 (6567R8: NTSC, PAL-60) or, with a 65-cycle System Mode and Kawari running the 6567R56A (r56,
// K1.8), 64 x 262. The sync is the one vicii-kawari's comp_sync.v gives its luma (Randy Rossi, GPL-3.0:
// cores/icepi/vicii-kawari/hdl/comp_sync.v, equalization.v, serration.v, per chip): hsync dots 10 to 48 (6569, 6567R56A) / 49 (6567R8),
// and from the line after the last visible one three lines of equalising pulses, three of broad (serration) pulses, three of
// equalising pulses, their second half-line pulses from dot 262 / 270 / 266. While the machine is halted (or the VIC's clock stands
// for a DMA cycle) the raster runs on by itself from where the VIC stood, so the TV keeps its sync; the VIC's picture is black while
// halted, as on HDMI.
//
// Interlace while halted (U23, T259 D11: the menu's 576 / 480 lines in two fields): from the first frame start the raster
// reaches on its own while the machine is halted, frames alternate between field X (the sync block as above; on the even rasters,
// 6569 and 6567R56A, the frame has one more line, the blank line 300 / 13 twice) and field Y (the sync block half a line away: from
// the middle of line 301 / 14 on the even rasters, from the middle of line 13 on the 6567R8, which then skips line 23). Every field
// is 312.5 / 262.5 lines from vertical sync to vertical sync, and Y's lines lie half a field line above X's: Y shows the layer's even
// lines, X its odd ones (il_o, fo_o: the frame's, for pix_layer, which takes them at line tl 0). The first VIC dot that moves, or
// the end of the halt, ends it at once (progressive again; the TV locks anew). The PAL V switch keeps alternating over the
// repeated and the skipped line.
//
// The pixel layer (the app's menu, pix_layer.v) is laid over the VIC's picture as on HDMI: pix_layer takes this raster (hc, tl,
// v60_o), places the layer on it and gives its pixel four clocks later (ly_fg, ly_on, ly_ga); here bg + a (fg - bg) / 256 per
// channel, a = the global alpha where the layer is on. Both modes then encode the result.
//
// Colour (Y/C), K1 D16: the picture's luma and chroma are VIC-II Kawari's composite registers (`luma`, vicii_kawari.v, our patch
// trx64uk 08): per colour a luma L (0-63), a phase P (0-255 = 0-360 degrees) and an amplitude A (0-15, 0 = none), Kawari's lookup of
// the colour index one clock after it (aligned with stage 1 here); the black level B (0x80) and the burst amplitude (0x81). On the
// 0.7 V code scale of RGB (luma sync tip 0, blank 75 = 0.3 V, white 250 = 1.0 V): Y = 75 + (L - B) x 51 / 16, clamped to 0..255 (one
// Kawari step = 175 / 55 codes: Kawari's default table, black 8 to white 63, spans blank to white when B = 8); chroma = s(P') M(A) /
// 256, s = 127 sin of the colour subcarrier (an NCO in sys_clk: 4.43361875 MHz PAL, 3.579545 MHz NTSC encoding, for each System Mode's
// clock) advanced by P' = P, on PAL's odd lines 255 - P (comp_sync.v); M(A) = 0.3616 (40 + 15 (A - 1)): Kawari's sine amplitudes
// (util/Sine.java) scaled so that A = 12 gives this output's burst of before (0.3 V p-p). NTSC encoding: System Mode NTSC or NTSC-50,
// or PAL with Kawari's NTSC-50 flag (DISPLAY_FLAGS2 b0, K1.8; Kawari: a PAL chip with NTSC colour, comp_sync.v colsel). Kawari's white
// line (DISPLAY_FLAGS b7, K1.8): the first visible dot (90) of every visible line at Kawari's luma 0x3B, no chroma (comp_sync.v
// WHITE_BURST). The burst: M(burst amplitude) at Kawari's
// phases 96 / 160 (PAL, 135 / 225 degrees by line) or 128 (NTSC, 180), from dot hsync_end + 4, 18 dots (PAL, 10 cycles) or 20 dots
// (NTSC, 9 cycles), not on the nine vertical sync lines. Chroma is centred on 128. Black while halted: luma 75 (PAL) / 88 (NTSC), no
// chroma (as before D16). The pixel layer has no Kawari colours: its RGB goes the BT.601 way (stages 8-13: Y = (77 R + 150 G + 29 B)
// / 256, U = 0.493 (B - Y), V = 0.877 (R - Y), black 75 (PAL) / 88 (NTSC, 7.5 IRE setup), chroma U sin + V cos) and is laid over
// Kawari's luma and chroma with the layer's alpha (stages 13-15: Y and C each bg + a (fg - bg) / 256, the blend RGB has: both
// encodings are linear).
module av_out (
    input  wire        clk,             // sys_clk (dot4x)
    input  wire [3:0]  pix,             // the VIC's colour index
    input  wire [9:0]  px,              // raster x (dot)
    input  wire [8:0]  py,              // raster line
    input  wire [1:0]  vmode,           // System Mode (clk): 0 PAL, 1 NTSC, 2 PAL-60, 3 NTSC-50
    input  wire [7:0]  fmt,             // C64_VIDEOFORMAT (any clock, quasi-static): bit 2 RGB
    input  wire        blank,           // the machine is halted (any clock)
    input  wire [22:0] pal_w,           // Kawari's colour register writes (kw_pal.v), clk
    input  wire [27:0] luma,            // Kawari's composite registers: {B 6, burst 4, L 6, P 8, A 4} of pix one clock later (clk)
    input  wire        r56,             // K1.8: Kawari runs the 6567R56A (clk, quasi-static)
    input  wire [8:0]  kflags,          // K1.8: Kawari's display flags (vicii_kawari.v kw_flags; clk, quasi-static): b6 white line, b7 NTSC-50
    output wire [11:0] hc,              // the raster for the pixel layer: the clock of the line (dot x 4 + the dot's clock),
    output reg  [8:0]  tl = 9'd0,       //   the line from the end of the vertical sync (0 = the first after it),
    output wire        v60_o,           //   a 65-cycle System Mode (the 6567R8 raster, or with r56_o the 6567R56A's)
    output wire        r56_o,           //   the 6567R56A raster (64 x 262)
    output reg         il_o = 1'b0,     //   interlaced (halted); as of line tl 0, for the field that starts there
    output reg         fo_o = 1'b0,     //   that field shows the layer's odd lines (field X)
    input  wire [15:0] ly_fg,           // the layer's pixel (RGB565), four clocks after hc
    input  wire        ly_on,           //   inside the layer, its line in, not the key
    input  wire [8:0]  ly_ga,           //   the frame's global alpha, 0..256
    (* IOB = "TRUE" *) output reg [7:0] r_o = 8'd0,
    (* IOB = "TRUE" *) output reg [7:0] g_o = 8'd0,
    (* IOB = "TRUE" *) output reg [7:0] b_o = 8'd0,
    (* IOB = "TRUE" *) output reg       syn_n = 1'b1,
    (* IOB = "TRUE" *) output reg       fb = 1'b0
);
    // ---- crossings
    (* ASYNC_REG = "TRUE" *) reg [1:0] rgb_s = 2'b00, blank_s = 2'b00;
    always @(posedge clk) begin
        rgb_s   <= {rgb_s[0], fmt[2]};
        blank_s <= {blank_s[0], blank};
    end
    wire rgb_mode = rgb_s[1];

    // ---- the raster: 65 x 263 (6567R8 timing: NTSC, PAL-60), 64 x 262 (6567R56A, K1.8: the same System Modes with Kawari's chip) or
    //      63 x 312 (6569 timing: PAL, NTSC-50); comp_sync.v's, equalization.v's and serration.v's constants per chip
    wire       v60  = vmode == 2'd1 || vmode == 2'd2;
    wire       r56a = v60 && r56;                         // 64 x 262
    wire       odd  = v60 && !r56;                        // 263 lines (the 6567R8): the interlace skips a line instead of repeating one
    wire       ntsc = vmode == 2'd1 || vmode == 2'd3 || (vmode == 2'd0 && kflags[7]);     // colour encoding
    wire [9:0] W    = r56a ? 10'd512 : v60 ? 10'd520 : 10'd504;
    wire [8:0] L    = r56a ? 9'd262  : v60 ? 9'd263  : 9'd312;
    wire [9:0] HSE  = odd  ? 10'd49  : 10'd48;                         // hsync end (start 10)
    wire [9:0] HVE  = r56a ? 10'd502 : v60 ? 10'd510 : 10'd494;        // visible end (start 90)
    wire [8:0] VVE  = v60 ? 9'd13   : 9'd300;              // last visible line, then the blank lines up to VVS
    wire [8:0] VVS  = v60 ? 9'd23   : 9'd310;
    wire [8:0] VBS  = v60 ? 9'd14   : 9'd301;              // first of the nine vertical sync lines
    wire [9:0] EQ0  = r56a ? 10'd266 : v60 ? 10'd270 : 10'd262;        // second equalising pulse, broad pulse starts
    wire [9:0] EQ1  = r56a ? 10'd286 : v60 ? 10'd291 : 10'd282;
    wire [9:0] SE0  = r56a ? 10'd230 : v60 ? 10'd234 : 10'd227;
    wire [9:0] SE1  = r56a ? 10'd486 : v60 ? 10'd494 : 10'd479;

    // own counters: they follow the VIC whenever its raster x moves, and run on by themselves when it stands.
    // il: interlaced (from a frame start reached on its own while halted); fy: this frame is field Y; rep: line 300 was
    // repeated in this frame; pflip: the V switch's correction for the repeated / skipped line
    reg  [9:0] px_d = 10'd0, ax = 10'd0;
    reg  [8:0] ay = 9'd0;
    reg  [1:0] dc = 2'd0;
    reg        il = 1'b0, fy = 1'b0, rep = 1'b0, pflip = 1'b0;
    wire       rep_now  = il && !fy && !odd && ay == VVE && !rep;     // field X, the even rasters: line 300 / 13 once more
    wire       skip_now = il && fy && odd && ay == VVS - 9'd1;         // field Y, 6567R8 raster: past line 23
    always @(posedge clk) begin
        px_d <= px;
        if (px != px_d) begin
            ax <= px; ay <= py; dc <= 2'd0;
            il <= 1'b0; fy <= 1'b0;
        end else begin
            if (!blank_s[1]) begin il <= 1'b0; fy <= 1'b0; end
            dc <= dc + 2'd1;
            if (dc == 2'd3) begin
                if (ax >= W - 10'd1) begin
                    ax <= 10'd0;
                    if (rep_now) begin
                        rep <= 1'b1; pflip <= ~pflip;
                    end else if (skip_now) begin
                        ay <= ay + 9'd2; pflip <= ~pflip;
                    end else if (ay >= L - 9'd1) begin
                        ay  <= 9'd0;
                        rep <= 1'b0;
                        il  <= blank_s[1];
                        fy  <= il && blank_s[1] && !fy;
                    end else ay <= ay + 9'd1;
                end else ax <= ax + 10'd1;
            end
        end
        tl   <= (ay > VVS) ? ay - VVS - 9'd1 : ay + (L - VVS - 9'd1);
        il_o <= il;
        fo_o <= !fy;
    end
    assign hc    = {ax, dc};
    assign v60_o = v60;
    assign r56_o = r56a;

    // ---- stage 1: sync, picture, burst flags; the colour index. The sync block by half lines (h: the line's second half,
    //      from the second pulse on): kk counts half lines from line VBS - 1; the block is the 18 half lines from kk = 2
    //      (field Y: 3 on the even rasters, 1 on the 6567R8), equalising, broad, equalising, six each
    wire       h     = ax >= EQ0;
    wire [9:0] kk    = {ay - VBS + 9'd1, h};
    wire [9:0] kb    = (il && fy) ? (odd ? 10'd1 : 10'd3) : 10'd2;
    wire [9:0] kq    = kk - kb;
    wire       in_vs = kq < 10'd18;
    wire       eqh   = kq < 10'd6 || kq >= 10'd12;
    wire       eq    = h ? ax < EQ1 : (ax >= 10'd10 && ax < 10'd30);
    wire       se    = h ? ax < SE1 : (ax >= 10'd10 && ax < SE0);
    wire       hs    = !h && ax >= 10'd10 && ax < HSE;
    wire [9:0] BS    = HSE + 10'd4;
    wire [9:0] BE    = BS + (ntsc ? 10'd20 : 10'd18);
    reg        cs1 = 1'b0, act1 = 1'b0, bst1 = 1'b0, par1 = 1'b0, blk1 = 1'b0, wl1 = 1'b0;
    reg  [3:0] col1 = 4'd0;
    always @(posedge clk) begin
        cs1  <= in_vs ? (eqh ? eq : se) : hs;
        act1 <= ax >= 10'd90 && ax < HVE && !(ay >= VVE && ay <= VVS);
        wl1  <= kflags[6] && ax == 10'd90;                // Kawari's white line: the first visible dot (with act1)
        bst1 <= !in_vs && ax >= BS && ax < BE;
        par1 <= ay[0] ^ pflip;
        blk1 <= blank_s[1];
        col1 <= pix;
    end

    // the flags along the pipeline (index = the stage whose data they go with)
    reg [15:2] cs_p = 14'd0, act_p = 14'd0, bst_p = 14'd0, par_p = 14'd0;
    reg [10:2] wl_p = 9'd0;
    always @(posedge clk) begin
        wl_p  <= {wl_p[9:2], wl1};
        cs_p  <= {cs_p[14:2],  cs1};
        act_p <= {act_p[14:2], act1};
        bst_p <= {bst_p[14:2], bst1};
        par_p <= {par_p[14:2], par1};
    end

    // ---- stage 2: the palette (kw_pal.v: Kawari's colours, its own copy, written with the HDMI one); black while the machine is
    //      halted (as vic_scaler's blank). Stages 3, 4: the picture waits for the layer (four clocks after hc).
    wire [23:0] pal_rgb;
    kw_pal pal (.clk_w(clk), .pal_w(pal_w), .idx(col1), .rgb(pal_rgb));
    reg [23:0] bg2 = 24'd0, bg3 = 24'd0, bg4 = 24'd0;
    always @(posedge clk) begin
        bg2 <= blk1 ? 24'd0 : pal_rgb;
        bg3 <= bg2;
        bg4 <= bg3;
    end

    // ---- stages 5-7: the layer over the picture (pix_layer.v's blend): fg - bg; x a; + bg. In Y/C the layer passes alone (a = 256:
    //      c7 = fg), stages 8-12 encode it, and stages 13-15 lay it over Kawari's luma and chroma with the layer's alpha.
    wire [23:0] fg4 = {ly_fg[15:11], ly_fg[15:13], ly_fg[10:5], ly_fg[10:9], ly_fg[4:0], ly_fg[4:2]};
    reg  signed [8:0]  d5 [0:2];
    reg  [8:0]  a5 = 9'd0;
    (* use_dsp = "yes" *) reg signed [18:0] m6 [0:2];
    reg  [23:0] bg5 = 24'd0, bg6 = 24'd0, c7 = 24'd0;
    integer i;
    always @(posedge clk) begin
        for (i = 0; i < 3; i = i + 1) begin
            d5[i] <= $signed({1'b0, fg4[8*i +: 8]}) - $signed({1'b0, bg4[8*i +: 8]});
            m6[i] <= d5[i] * $signed({1'b0, a5});
            c7[8*i +: 8] <= bg6[8*i +: 8] + m6[i][15:8];
        end
        a5  <= rgb_mode ? (ly_on ? ly_ga : 9'd0) : 9'd256;
        bg5 <= bg4;
        bg6 <= bg5;
    end
    wire [7:0] r7 = c7[23:16], g7 = c7[15:8], b7 = c7[7:0];

    // ---- stage 8: Y (x 256)
    (* use_dsp = "yes" *) reg [16:0] ys8 = 17'd0;
    reg [7:0] r8 = 8'd0, g8 = 8'd0, b8 = 8'd0;
    always @(posedge clk) begin
        ys8 <= 17'd77 * r7 + 17'd150 * g7 + 17'd29 * b7;
        {r8, g8, b8} <= {r7, g7, b7};
    end

    // ---- stage 9: B - Y, R - Y
    wire [7:0] y8 = ys8[15:8];
    reg  [7:0] y9 = 8'd0, r9 = 8'd0, g9 = 8'd0, b9 = 8'd0;
    reg  signed [8:0] u9 = 9'sd0, v9 = 9'sd0;
    always @(posedge clk) begin
        y9 <= y8;
        u9 <= $signed({1'b0, b8}) - $signed({1'b0, y8});
        v9 <= $signed({1'b0, r8}) - $signed({1'b0, y8});
        {r9, g9, b9} <= {r8, g8, b8};
    end

    // ---- stage 10: scaled to the 0.7 V code scale (x 86 / 256, x 154 / 256), the luma level
    (* use_dsp = "yes" *) reg signed [16:0] up10 = 17'sd0, vp10 = 17'sd0;
    reg  [7:0] yl10 = 8'd0, r10 = 8'd0, g10 = 8'd0, b10 = 8'd0;
    wire [15:0] yn = y9 * 8'd163;
    // x 11/16 = (8x + 2x + x) / 16
    function [7:0] lvl(input [7:0] x);
        reg [11:0] t;
        begin t = {1'b0, x, 3'd0} + {3'd0, x, 1'b0} + {4'd0, x}; lvl = t[11:4]; end
    endfunction
    always @(posedge clk) begin
        up10 <= u9 * 17'sd86;
        vp10 <= v9 * 17'sd154;
        yl10 <= ntsc ? 8'd88 + yn[15:8] : 8'd75 + lvl(y9);
        r10 <= lvl(r9); g10 <= lvl(g9); b10 <= lvl(b9);
    end

    // ---- stage 11: U, V (burst, blank); PAL's V switch
    reg signed [8:0] u11 = 9'sd0, v11 = 9'sd0;
    reg [7:0] yl11 = 8'd0, r11 = 8'd0, g11 = 8'd0, b11 = 8'd0;
    always @(posedge clk) begin
        if (bst_p[10]) begin
            u11 <= ntsc ? -9'sd36 : -9'sd26;
            v11 <= ntsc ? 9'sd0 : (par_p[10] ? -9'sd26 : 9'sd26);
        end else if (act_p[10]) begin
            u11 <= up10[16:8];
            v11 <= (ntsc || !par_p[10]) ? $signed(vp10[16:8]) : -$signed(vp10[16:8]);
        end else begin
            u11 <= 9'sd0; v11 <= 9'sd0;
        end
        yl11 <= cs_p[10] ? 8'd0 : (act_p[10] ? yl10 : 8'd75);
        {r11, g11, b11} <= act_p[10] ? {r10, g10, b10} : 24'd0;
    end

    // ---- the subcarrier: a 32-bit NCO per System Mode clock (mode_ctl.v's four), sin / cos from one ROM
    reg  [31:0] ph = 32'd0;
    wire [31:0] inc = vmode == 2'd0 ? (ntsc ? 32'h1D10B615 :    // PAL + Kawari's NTSC-50 flag: 3.579545 MHz of 31.527778 MHz
                                              32'h24000D49) :   // PAL      4.43361875 MHz of 31.527778 MHz
                      vmode == 2'd1 ? 32'h1C005886 :      // NTSC     3.579545 MHz of 32.725694 MHz
                      vmode == 2'd2 ? 32'h22A4021D :      // PAL-60   4.43361875 MHz of 32.765152 MHz
                                      32'h1D0345E9;       // NTSC-50  3.579545 MHz of 31.584821 MHz
    always @(posedge clk) ph <= ph + inc;
    // LUT ROM (K1.5): three reads (sin, cos, Kawari's phase) took two RAMB18, the half tile the scaler's ring needs
    (* rom_style = "distributed" *) reg signed [7:0] sn [0:255];
    initial begin                                     // round(127 sin(2 pi i / 256))
        sn[0] = 8'sd0; sn[1] = 8'sd3; sn[2] = 8'sd6; sn[3] = 8'sd9; sn[4] = 8'sd12; sn[5] = 8'sd16; sn[6] = 8'sd19; sn[7] = 8'sd22;
        sn[8] = 8'sd25; sn[9] = 8'sd28; sn[10] = 8'sd31; sn[11] = 8'sd34; sn[12] = 8'sd37; sn[13] = 8'sd40; sn[14] = 8'sd43; sn[15] = 8'sd46;
        sn[16] = 8'sd49; sn[17] = 8'sd51; sn[18] = 8'sd54; sn[19] = 8'sd57; sn[20] = 8'sd60; sn[21] = 8'sd63; sn[22] = 8'sd65; sn[23] = 8'sd68;
        sn[24] = 8'sd71; sn[25] = 8'sd73; sn[26] = 8'sd76; sn[27] = 8'sd78; sn[28] = 8'sd81; sn[29] = 8'sd83; sn[30] = 8'sd85; sn[31] = 8'sd88;
        sn[32] = 8'sd90; sn[33] = 8'sd92; sn[34] = 8'sd94; sn[35] = 8'sd96; sn[36] = 8'sd98; sn[37] = 8'sd100; sn[38] = 8'sd102; sn[39] = 8'sd104;
        sn[40] = 8'sd106; sn[41] = 8'sd107; sn[42] = 8'sd109; sn[43] = 8'sd111; sn[44] = 8'sd112; sn[45] = 8'sd113; sn[46] = 8'sd115; sn[47] = 8'sd116;
        sn[48] = 8'sd117; sn[49] = 8'sd118; sn[50] = 8'sd120; sn[51] = 8'sd121; sn[52] = 8'sd122; sn[53] = 8'sd122; sn[54] = 8'sd123; sn[55] = 8'sd124;
        sn[56] = 8'sd125; sn[57] = 8'sd125; sn[58] = 8'sd126; sn[59] = 8'sd126; sn[60] = 8'sd126; sn[61] = 8'sd127; sn[62] = 8'sd127; sn[63] = 8'sd127;
        sn[64] = 8'sd127; sn[65] = 8'sd127; sn[66] = 8'sd127; sn[67] = 8'sd127; sn[68] = 8'sd126; sn[69] = 8'sd126; sn[70] = 8'sd126; sn[71] = 8'sd125;
        sn[72] = 8'sd125; sn[73] = 8'sd124; sn[74] = 8'sd123; sn[75] = 8'sd122; sn[76] = 8'sd122; sn[77] = 8'sd121; sn[78] = 8'sd120; sn[79] = 8'sd118;
        sn[80] = 8'sd117; sn[81] = 8'sd116; sn[82] = 8'sd115; sn[83] = 8'sd113; sn[84] = 8'sd112; sn[85] = 8'sd111; sn[86] = 8'sd109; sn[87] = 8'sd107;
        sn[88] = 8'sd106; sn[89] = 8'sd104; sn[90] = 8'sd102; sn[91] = 8'sd100; sn[92] = 8'sd98; sn[93] = 8'sd96; sn[94] = 8'sd94; sn[95] = 8'sd92;
        sn[96] = 8'sd90; sn[97] = 8'sd88; sn[98] = 8'sd85; sn[99] = 8'sd83; sn[100] = 8'sd81; sn[101] = 8'sd78; sn[102] = 8'sd76; sn[103] = 8'sd73;
        sn[104] = 8'sd71; sn[105] = 8'sd68; sn[106] = 8'sd65; sn[107] = 8'sd63; sn[108] = 8'sd60; sn[109] = 8'sd57; sn[110] = 8'sd54; sn[111] = 8'sd51;
        sn[112] = 8'sd49; sn[113] = 8'sd46; sn[114] = 8'sd43; sn[115] = 8'sd40; sn[116] = 8'sd37; sn[117] = 8'sd34; sn[118] = 8'sd31; sn[119] = 8'sd28;
        sn[120] = 8'sd25; sn[121] = 8'sd22; sn[122] = 8'sd19; sn[123] = 8'sd16; sn[124] = 8'sd12; sn[125] = 8'sd9; sn[126] = 8'sd6; sn[127] = 8'sd3;
        sn[128] = 8'sd0; sn[129] = -8'sd3; sn[130] = -8'sd6; sn[131] = -8'sd9; sn[132] = -8'sd12; sn[133] = -8'sd16; sn[134] = -8'sd19; sn[135] = -8'sd22;
        sn[136] = -8'sd25; sn[137] = -8'sd28; sn[138] = -8'sd31; sn[139] = -8'sd34; sn[140] = -8'sd37; sn[141] = -8'sd40; sn[142] = -8'sd43; sn[143] = -8'sd46;
        sn[144] = -8'sd49; sn[145] = -8'sd51; sn[146] = -8'sd54; sn[147] = -8'sd57; sn[148] = -8'sd60; sn[149] = -8'sd63; sn[150] = -8'sd65; sn[151] = -8'sd68;
        sn[152] = -8'sd71; sn[153] = -8'sd73; sn[154] = -8'sd76; sn[155] = -8'sd78; sn[156] = -8'sd81; sn[157] = -8'sd83; sn[158] = -8'sd85; sn[159] = -8'sd88;
        sn[160] = -8'sd90; sn[161] = -8'sd92; sn[162] = -8'sd94; sn[163] = -8'sd96; sn[164] = -8'sd98; sn[165] = -8'sd100; sn[166] = -8'sd102; sn[167] = -8'sd104;
        sn[168] = -8'sd106; sn[169] = -8'sd107; sn[170] = -8'sd109; sn[171] = -8'sd111; sn[172] = -8'sd112; sn[173] = -8'sd113; sn[174] = -8'sd115; sn[175] = -8'sd116;
        sn[176] = -8'sd117; sn[177] = -8'sd118; sn[178] = -8'sd120; sn[179] = -8'sd121; sn[180] = -8'sd122; sn[181] = -8'sd122; sn[182] = -8'sd123; sn[183] = -8'sd124;
        sn[184] = -8'sd125; sn[185] = -8'sd125; sn[186] = -8'sd126; sn[187] = -8'sd126; sn[188] = -8'sd126; sn[189] = -8'sd127; sn[190] = -8'sd127; sn[191] = -8'sd127;
        sn[192] = -8'sd127; sn[193] = -8'sd127; sn[194] = -8'sd127; sn[195] = -8'sd127; sn[196] = -8'sd126; sn[197] = -8'sd126; sn[198] = -8'sd126; sn[199] = -8'sd125;
        sn[200] = -8'sd125; sn[201] = -8'sd124; sn[202] = -8'sd123; sn[203] = -8'sd122; sn[204] = -8'sd122; sn[205] = -8'sd121; sn[206] = -8'sd120; sn[207] = -8'sd118;
        sn[208] = -8'sd117; sn[209] = -8'sd116; sn[210] = -8'sd115; sn[211] = -8'sd113; sn[212] = -8'sd112; sn[213] = -8'sd111; sn[214] = -8'sd109; sn[215] = -8'sd107;
        sn[216] = -8'sd106; sn[217] = -8'sd104; sn[218] = -8'sd102; sn[219] = -8'sd100; sn[220] = -8'sd98; sn[221] = -8'sd96; sn[222] = -8'sd94; sn[223] = -8'sd92;
        sn[224] = -8'sd90; sn[225] = -8'sd88; sn[226] = -8'sd85; sn[227] = -8'sd83; sn[228] = -8'sd81; sn[229] = -8'sd78; sn[230] = -8'sd76; sn[231] = -8'sd73;
        sn[232] = -8'sd71; sn[233] = -8'sd68; sn[234] = -8'sd65; sn[235] = -8'sd63; sn[236] = -8'sd60; sn[237] = -8'sd57; sn[238] = -8'sd54; sn[239] = -8'sd51;
        sn[240] = -8'sd49; sn[241] = -8'sd46; sn[242] = -8'sd43; sn[243] = -8'sd40; sn[244] = -8'sd37; sn[245] = -8'sd34; sn[246] = -8'sd31; sn[247] = -8'sd28;
        sn[248] = -8'sd25; sn[249] = -8'sd22; sn[250] = -8'sd19; sn[251] = -8'sd16; sn[252] = -8'sd12; sn[253] = -8'sd9; sn[254] = -8'sd6; sn[255] = -8'sd3;
    end
    reg signed [7:0] s11 = 8'sd0, c11 = 8'sd0;
    always @(posedge clk) begin
        s11 <= sn[ph[31:24]];
        c11 <= sn[ph[31:24] + 8'd64];
    end

    // ---- stage 12: U sin, V cos
    (* use_dsp = "yes" *) reg signed [16:0] cu12 = 17'sd0, cv12 = 17'sd0;
    reg [7:0] yl12 = 8'd0, r12 = 8'd0, g12 = 8'd0, b12 = 8'd0;
    always @(posedge clk) begin
        cu12 <= u11 * s11;
        cv12 <= v11 * c11;
        yl12 <= yl11; {r12, g12, b12} <= {r11, g11, b11};
    end

    // the layer's chroma (/ 127), stage 12
    wire signed [17:0] cs13w = cu12 + cv12;
    wire signed [10:0] ch    = cs13w[17:7];
    wire signed [10:0] chc   = ch > 11'sd127 ? 11'sd127 : (ch < -11'sd127 ? -11'sd127 : ch);

    // ---- Kawari's luma and chroma (K1 D16), beside stages 2-12: {L, P, A} and the halt wait from stage 1 to stage 10; stage 11: the
    //      luma level, the subcarrier at P' and M(A) (the burst's in the burst); stage 12: s M and its chroma (/ 256)
    reg  [18:0] kw_q [2:10];              // {halted, L, P, A}
    integer j;
    always @(posedge clk) begin
        kw_q[2] <= {blk1, luma[17:0]};
        for (j = 3; j <= 10; j = j + 1) kw_q[j] <= kw_q[j - 1];
    end
    wire        k_blk = kw_q[10][18];
    wire [5:0]  k_l   = wl_p[10] ? 6'h3B : kw_q[10][17:12];       // the white line: comp_sync.v's WHITE_BURST, phase 0, amplitude 0
    wire [7:0]  k_p   = wl_p[10] ? 8'd0  : kw_q[10][11:4];
    wire [3:0]  k_a   = wl_p[10] ? 4'd0  : kw_q[10][3:0];
    wire [5:0]  k_bl  = luma[27:22];    // quasi-static registers
    wire [3:0]  k_ba  = luma[21:18];
    function [6:0] mamp(input [3:0] a);  // round(0.36157 (40 + 15 (a - 1))), 0 for a = 0
        case (a)
        4'd0: mamp = 7'd0;   4'd1: mamp = 7'd14;  4'd2: mamp = 7'd20;  4'd3: mamp = 7'd25;
        4'd4: mamp = 7'd31;  4'd5: mamp = 7'd36;  4'd6: mamp = 7'd42;  4'd7: mamp = 7'd47;
        4'd8: mamp = 7'd52;  4'd9: mamp = 7'd58;  4'd10: mamp = 7'd63; 4'd11: mamp = 7'd69;
        4'd12: mamp = 7'd74; 4'd13: mamp = 7'd80; 4'd14: mamp = 7'd85; default: mamp = 7'd90;
        endcase
    endfunction
    wire signed [6:0]  k_d  = $signed({1'b0, k_l}) - $signed({1'b0, k_bl});
    wire signed [12:0] k_m  = k_d * 13'sd51;
    wire signed [10:0] k_y  = 11'sd75 + (k_m >>> 4);
    wire [7:0]  k_lv = k_y < 11'sd0 ? 8'd0 : (k_y > 11'sd255 ? 8'd255 : k_y[7:0]);
    wire [7:0]  k_ph = bst_p[10] ? (ntsc ? 8'd128 : (par_p[10] ? 8'd160 : 8'd96))
                                 : ((!ntsc && par_p[10]) ? 8'd255 - k_p : k_p);
    reg  [7:0]  yk11 = 8'd75, yk12 = 8'd75;
    reg  signed [7:0] sk11 = 8'sd0;
    reg  [6:0]  mk11 = 7'd0;
    (* use_dsp = "yes" *) reg signed [15:0] ck12 = 16'sd0;
    always @(posedge clk) begin
        yk11 <= cs_p[10] ? 8'd0 : (act_p[10] ? (k_blk ? (ntsc ? 8'd88 : 8'd75) : k_lv) : 8'd75);
        sk11 <= sn[ph[31:24] + k_ph];
        mk11 <= bst_p[10] ? mamp(k_ba) : ((act_p[10] && !k_blk) ? mamp(k_a) : 7'd0);
        ck12 <= sk11 * $signed({1'b0, mk11});
        yk12 <= yk11;
    end
    wire signed [7:0] ckc = ck12[15:8];  // / 256, floor

    // ---- stages 13-15 (Y/C): the layer over Kawari's luma and chroma: fg - bg; x a; + bg. Stage 16 the outputs; RGB waits beside.
    reg  [8:0]  aly [5:12];              // the layer's alpha, stage 5 to 12
    always @(posedge clk) begin
        aly[5] <= ly_on ? ly_ga : 9'd0;
        for (j = 6; j <= 12; j = j + 1) aly[j] <= aly[j - 1];
    end
    reg  signed [8:0]  dy13 = 9'sd0;
    reg  signed [9:0]  dc13 = 10'sd0;
    reg  [7:0]  yb13 = 8'd0, yb14 = 8'd0;
    reg  signed [7:0]  cb13 = 8'sd0, cb14 = 8'sd0;
    reg  [8:0]  a13 = 9'd0;
    (* use_dsp = "yes" *) reg signed [18:0] my14 = 19'sd0;
    (* use_dsp = "yes" *) reg signed [19:0] mc14 = 20'sd0;
    reg  [7:0]  yo15 = 8'd0;
    reg  signed [7:0]  co15 = 8'sd0;
    reg  [7:0]  r13 = 8'd0, g13 = 8'd0, b13 = 8'd0, r14 = 8'd0, g14 = 8'd0, b14 = 8'd0, r15 = 8'd0, g15 = 8'd0, b15 = 8'd0;
    wire signed [10:0] yo   = $signed({3'b000, yb14}) + (my14 >>> 8);
    wire signed [10:0] co   = $signed({{3{cb14[7]}}, cb14}) + (mc14 >>> 8);
    wire signed [10:0] cvbs = $signed({3'b000, yo15}) + $signed({{3{co15[7]}}, co15});
    always @(posedge clk) begin
        dy13 <= $signed({1'b0, yl12}) - $signed({1'b0, yk12});
        dc13 <= chc - ckc;
        yb13 <= yk12; cb13 <= ckc; a13 <= aly[12];
        my14 <= dy13 * $signed({1'b0, a13});
        mc14 <= dc13 * $signed({1'b0, a13});
        yb14 <= yb13; cb14 <= cb13;
        yo15 <= yo < 11'sd0 ? 8'd0 : (yo > 11'sd255 ? 8'd255 : yo[7:0]);
        co15 <= co > 11'sd127 ? 8'sd127 : (co < -11'sd127 ? -8'sd127 : co[7:0]);
        {r13, g13, b13} <= {r12, g12, b12};
        {r14, g14, b14} <= {r13, g13, b13};
        {r15, g15, b15} <= {r14, g14, b14};
        if (rgb_mode) begin
            r_o <= r15; g_o <= g15; b_o <= b15;
        end else begin
            g_o <= yo15;
            b_o <= 8'd128 + co15;
            r_o <= cvbs < 11'sd0 ? 8'd0 : (cvbs > 11'sd255 ? 8'd255 : cvbs[7:0]);
        end
        syn_n <= ~cs_p[15];
        fb    <= rgb_mode;
    end
endmodule
