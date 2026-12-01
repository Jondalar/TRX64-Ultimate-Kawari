// SPDX-License-Identifier: GPL-3.0-or-later
// U23, K1 D15/D16: av_out.v against a VIC-like raster (one dot per 4 clocks) and a model of VIC-II Kawari's colour and composite
// registers (its reset contents: colors.bin, luma_rev4.bin, black level 12, burst amplitude 12; the composite lookup one clock after
// the colour index, as Kawari's LUMA_REGS port B). Per System Mode (+vm=0..3): one frame in RGB, one in Y/C, then a halt of three
// lines, then the K1 checks. Checked: the line period and the hsync width on picture lines, the equalising and broad pulse widths on
// the vertical sync lines, RGB white 175 and black 0 with FB high (Kawari's white 63 = 255), Y/C luma from Kawari's table (75 + (L - 12)
// x 51 / 16: white 237, black 62) and sync tip 0 with FB low, the burst (chroma swing about +-37 around 128: amplitude 12) and none on
// white (amplitude 0), red's chroma swing (amplitude 13), composite = luma + chroma - 128, and the sync running on through the halt.
// The pixel layer (as pix_layer.v gives it, four clocks after hc): white over dots 440-460 of every line, shown white in RGB and Y/C
// (250, the layer's BT.601 encoding), and during the halt on the black picture (75 / 88). K1: a hires line (the colour changes every
// two clocks, Kawari's two pixels a dot) comes out at that resolution in RGB and in Y/C; a write of Kawari's colour register 1 changes
// RGB's white; Kawari's luma, amplitude and phase registers change Y/C's luma, chroma swing and chroma phase.
// K1.8: +r56 (with vm=1 or 2) runs the 6567R56A's raster, 64 x 262 (line period 512 dots, hsync 38, broad pulses 220 dots); +wl sets
// Kawari's white line (DISPLAY_FLAGS b7: line 150's dot 90 at Kawari's luma 0x3B = 224, without it the blank 75 there); +n50 (with
// vm=0) Kawari's NTSC-50 flag: NTSC colour on the PAL raster (red against the burst -67.5 degrees, black 88 while halted).
`timescale 1ns / 1ps
module tb_av_out;
    reg clk = 1'b0;
    always #16 clk = ~clk;
    integer vm;
    reg  [3:0] pix = 4'd0;
    reg  [9:0] px = 10'd0;
    reg  [8:0] py = 9'd0;
    reg  [7:0] fmt = 8'd0;
    reg        halt = 1'b0;
    reg        hires = 1'b0;            // line 150, dots 120-300: white and black every two clocks
    wire [7:0] r, g, b;
    wire       syn_n, fb;
    wire [11:0] hc;
    reg  [3:0] lay_d = 4'd0;            // the layer: on over dots 440-460, four clocks after hc

    // Kawari's registers (the model): the colour register writes (pal_w), the composite lookup of pix one clock later
    reg  [22:0] pal_w = 23'd0;
    reg  [17:0] lt [0:15];              // luma_rev4.bin: {L 6, P 8, A 4}
    initial begin
        lt[0] = 18'h08000; lt[1] = 18'h3F000; lt[2] = 18'h2A50D; lt[3] = 18'h37D0A; lt[4] = 18'h2D20C; lt[5] = 18'h33A0B;
        lt[6] = 18'h25F1B; lt[7] = 18'h3B80F; lt[8] = 18'h2D60F; lt[9] = 18'h2570B; lt[10] = 18'h3350C; lt[11] = 18'h2A000;
        lt[12] = 18'h32000; lt[13] = 18'h3BA0D; lt[14] = 18'h32F1D; lt[15] = 18'h37000;
    end
    reg  [17:0] lb = 18'h08000;
    reg        r56 = 1'b0, wl = 1'b0, n50 = 1'b0;
    wire       ntsc_e = vm == 1 || vm == 3 || (vm == 0 && n50);
    always @(posedge clk) if (!halt) lb <= lt[pix];
    wire [27:0] luma = {6'd12, 4'd12, lb};

    av_out dut (.clk(clk), .pix(pix), .px(px), .py(py), .vmode(vm[1:0]), .fmt(fmt), .blank(halt),
                .pal_w(pal_w), .luma(luma), .r56(r56), .kflags({1'b0, n50, wl, 6'd0}),
                .hc(hc), .tl(), .v60_o(), .r56_o(), .ly_fg(16'hFFFF), .ly_on(lay_d[3]), .ly_ga(9'd256),
                .r_o(r), .g_o(g), .b_o(b), .syn_n(syn_n), .fb(fb));
    always @(posedge clk) lay_d <= {lay_d[2:0], hc >= 12'd1760 && hc < 12'd1840};

    integer W, L, HSW, EQW, SEW, fails = 0;
    integer dcnt = 0;
    // the VIC: a dot every 4 clocks; white from x 120 to 300, red from 300 to 420, black elsewhere, on lines 60 to 250; with `hires`,
    // line 150's dots 120-300 change colour every two clocks (white in the dot's first half, black in its second)
    always @(posedge clk) if (!halt) begin
        dcnt <= dcnt + 1;
        if (dcnt % 4 == 3) begin
            if (px == W - 1) begin px <= 10'd0; py <= (py == L - 1) ? 9'd0 : py + 9'd1; end
            else px <= px + 10'd1;
        end
        if (hires && py == 150 && px >= 120 && px < 300) pix <= (dcnt % 4 < 2) ? 4'd1 : 4'd0;
        else pix <= (py >= 60 && py < 250) ? ((px >= 120 && px < 300) ? 4'd1 : (px >= 300 && px < 420) ? 4'd2 : 4'd0) : 4'd0;
    end

    // sync run lengths and the line period
    integer lo = 0, last_fall = 0, t = 0, n_hs = 0, n_eq = 0, n_se = 0, n_bad = 0, n_per = 0, bad_per = 0, falls = 0;
    reg syn_d = 1'b1;
    always @(posedge clk) begin
        t <= t + 1;
        syn_d <= syn_n;
        if (!syn_n) lo <= lo + 1;
        if (syn_d && !syn_n) begin
            falls <= falls + 1;
            if (lo == 0 && last_fall != 0 && py > 30 && py < 280 && t - last_fall != W * 4) bad_per <= bad_per + 1;
            if (py > 30 && py < 280) n_per <= n_per + 1;
            last_fall <= t;
        end
        if (!syn_d && syn_n) begin
            if (lo == HSW) n_hs <= n_hs + 1;
            else if (lo == EQW || lo == EQW + 4) n_eq <= n_eq + 1;   // 6567R8's second pulse is 21 dots
            else if (lo == SEW) n_se <= n_se + 1;
            else n_bad <= n_bad + 1;
            lo <= 0;
        end
    end

    // samples in the middle of an area, on line 150 (the outputs lag the raster by a few clocks only)
    // the chroma's phase on line 150 against the subcarrier (dut.ph six clocks before the output: the Kawari path's latency), for red
    // and for the burst: P' = atan2(sum c cos, sum c sin) of c = chroma - 128 = M sin(theta + P'); red's against the burst's
    integer cmin, cmax, rmin, rmax, bmin, bmax;
    reg [7:0] y_w, y_b, y_s, rgb_w, rgb_k, c_w, lay_v, h_lay, h_pic, gw, bw, wl_max;
    reg       comp_ok;
    reg [31:0] h0, h1, h2, h3, h4, h5, h6;
    real th, rs, rc, bs, bc, ph_red, ph_bst;
    task frame(input integer rgb);
        begin
            fmt = rgb ? 8'h04 : 8'h00;
            wait (py == 0 && px == 0); @(posedge clk);
            n_hs = 0; n_eq = 0; n_se = 0; n_bad = 0; bad_per = 0;
            cmin = 255; cmax = 0; rmin = 255; rmax = 0; bmin = 255; bmax = 0; comp_ok = 1;
            rs = 0; rc = 0; bs = 0; bc = 0; wl_max = 0;
            while (!(py == L - 1 && px == W - 1)) begin
                @(posedge clk);
                h6 = h5; h5 = h4; h4 = h3; h3 = h2; h2 = h1; h1 = h0; h0 = dut.ph;
                th = $itor(h6) * 6.283185307179586 / 4294967296.0;
                if (py == 150 && px >= 330 && px < 410) begin rs = rs + (b - 128.0) * $sin(th); rc = rc + (b - 128.0) * $cos(th); end
                if (py == 150 && px >= 56 && px < 68) begin bs = bs + (b - 128.0) * $sin(th); bc = bc + (b - 128.0) * $cos(th); end
                if (py == 150 && px == 200) begin y_w = g; rgb_w = r; c_w = b; gw = g; bw = b; end
                if (py == 150 && px == 100) begin y_b = g; rgb_k = r; end
                if (py == 150 && px == 20) y_s = g;
                if (py == 150 && px >= 88 && px < 100 && g > wl_max) wl_max = g;
                if (py == 150 && px == 450) lay_v = rgb ? r : g;
                if (py == 150 && px >= 330 && px < 410) begin if (b < rmin) rmin = b; if (b > rmax) rmax = b; end
                if (py == 150 && px >= 56 && px < 68) begin if (b < bmin) bmin = b; if (b > bmax) bmax = b; end
                if (!rgb && py == 150 && px >= 100 && px < 420 && r != ((g + b > 128) ? ((g + b - 128 > 255) ? 255 : g + b - 128) : 0)) comp_ok = 0;
            end
            ph_red = $atan2(rc, rs) * 57.29577951308232; ph_bst = $atan2(bc, bs) * 57.29577951308232;
            ph_red = ph_red - ph_bst;
            while (ph_red > 180.0) ph_red = ph_red - 360.0;
            while (ph_red <= -180.0) ph_red = ph_red + 360.0;
        end
    endtask

    // the outputs on line 150 over dots 160-260 (inside the hires run): the number of clocks the output follows the two-clock pattern
    // (it changes every two clocks: value now != value two clocks ago, == value four clocks ago) and the two levels seen
    integer hr_n, hr_ok, hr_hi, hr_lo;
    reg [7:0] o1, o2, o3, o4;
    task hires_line(input integer rgb);
        reg [7:0] v;
        begin
            fmt = rgb ? 8'h04 : 8'h00;
            hires = 1;
            wait (py == 150 && px == 160);
            hr_n = 0; hr_ok = 0; hr_hi = 0; hr_lo = 255;
            while (px < 260) begin
                @(posedge clk);
                v = rgb ? r : g;
                hr_n = hr_n + 1;
                if (v != o2 && v == o4) hr_ok = hr_ok + 1;
                if (v > hr_hi) hr_hi = v; if (v < hr_lo) hr_lo = v;
                o4 = o3; o3 = o2; o2 = o1; o1 = v;
            end
            hires = 0;
        end
    endtask

    integer kw_y, kw_c;
    real    ph_a, ph_b, ph_w;
    initial begin
        if (!$value$plusargs("vm=%d", vm)) vm = 0;
        r56 = $test$plusargs("r56") && (vm == 1 || vm == 2);
        wl  = $test$plusargs("wl");
        n50 = $test$plusargs("n50");
        W   = r56 ? 512 : (vm == 1 || vm == 2) ? 520 : 504;
        L   = r56 ? 262 : (vm == 1 || vm == 2) ? 263 : 312;
        HSW = ((vm == 1 || vm == 2) && !r56 ? 39 : 38) * 4;
        EQW = (20 * 4);
        SEW = (r56 ? 220 : (vm == 1 || vm == 2) ? 224 : 217) * 4;
        repeat (3) begin wait (py == 0 && px == 1); wait (py == 1); end
        // RGB
        frame(1);
        $display("vm %0d RGB: white %0d black %0d fb %0d; hsync %0d, equalising %0d, broad %0d, other %0d, period errors %0d",
                 vm, rgb_w, rgb_k, fb, n_hs, n_eq, n_se, n_bad, bad_per);
        if (rgb_w != 175 || rgb_k != 0 || fb !== 1'b1) begin $display("FAIL vm %0d RGB levels", vm); fails = fails + 1; end
        if (lay_v != 175) begin $display("FAIL vm %0d RGB layer %0d", vm, lay_v); fails = fails + 1; end
        if (n_eq != 12 || n_se != 6 || n_bad != 0 || bad_per != 0 || n_hs < L - 10) begin $display("FAIL vm %0d sync", vm); fails = fails + 1; end
        // Y/C
        frame(0);
        ph_a = ph_red;
        // red's phase 80 against the burst's 96 (PAL, line 150 even) or 128 (NTSC): -22.5 or -67.5 degrees
        ph_w = ntsc_e ? -67.5 : -22.5;
        $display("vm %0d Y/C: red's chroma phase against the burst %0.1f degrees (Kawari: %0.1f)", vm, ph_a, ph_w);
        if (ph_a - ph_w > 8.0 || ph_w - ph_a > 8.0) begin $display("FAIL vm %0d chroma phase", vm); fails = fails + 1; end
        $display("vm %0d Y/C: luma white %0d black %0d sync %0d; chroma white %0d, red %0d..%0d, burst %0d..%0d; composite %0s; fb %0d",
                 vm, y_w, y_b, y_s, c_w, rmin, rmax, bmin, bmax, comp_ok ? "ok" : "wrong", fb);
        if (y_w != 237 || y_b != 62 || y_s != 0 || fb !== 1'b0) begin $display("FAIL vm %0d luma", vm); fails = fails + 1; end
        if (lay_v != 250) begin $display("FAIL vm %0d Y/C layer %0d", vm, lay_v); fails = fails + 1; end
        $display("vm %0d Y/C: white line %0s, luma at dot 90 %0d", vm, wl ? "on" : "off", wl_max);
        if (wl_max != (wl ? 224 : 75)) begin $display("FAIL vm %0d white line", vm); fails = fails + 1; end
        if (c_w < 126 || c_w > 130 || rmax - rmin < 70 || rmax - rmin > 84 || bmax - bmin < 64 || bmax - bmin > 76 || !comp_ok) begin
            $display("FAIL vm %0d chroma", vm); fails = fails + 1;
        end
        // halt: the VIC stands for three lines; the sync goes on
        wait (py == 100 && px == 10);
        falls = 0; halt = 1;
        h_lay = 0; h_pic = 255;
        repeat (3 * W * 4) begin
            @(posedge clk);
            if (hc == 12'd1816) h_lay = g;          // dot 454: the layer (outputs 16 clocks behind hc)
            if (hc == 12'd816) h_pic = g;           // dot 204: the VIC's white area, black while halted
        end
        halt = 0;
        $display("vm %0d halt: %0d hsync edges in three lines; luma layer %0d, picture %0d", vm, falls, h_lay, h_pic);
        if (falls < 3 || falls > 4) begin $display("FAIL vm %0d halt", vm); fails = fails + 1; end
        if (h_lay != 250 || h_pic != (ntsc_e ? 88 : 75)) begin $display("FAIL vm %0d halt picture", vm); fails = fails + 1; end

        // K1 D15: a hires line, two colours a dot, in RGB (175 / 0) and in Y/C (Kawari's white 237 / black 62)
        hires_line(1);
        $display("vm %0d hires RGB: %0d of %0d clocks follow the two-clock pattern, levels %0d / %0d", vm, hr_ok, hr_n, hr_hi, hr_lo);
        if (hr_ok < hr_n - 8 || hr_hi != 175 || hr_lo != 0) begin $display("FAIL vm %0d hires RGB", vm); fails = fails + 1; end
        hires_line(0);
        $display("vm %0d hires Y/C: %0d of %0d clocks follow the two-clock pattern, luma %0d / %0d", vm, hr_ok, hr_n, hr_hi, hr_lo);
        if (hr_ok < hr_n - 8 || hr_hi != 237 || hr_lo != 62) begin $display("FAIL vm %0d hires Y/C", vm); fails = fails + 1; end
        // K1 D15: Kawari writes colour register 1 (white) = R 32, G 0, B 63: RGB shows {32, 0, 63} widened (130, 0, 255) x 11 / 16
        @(posedge clk); pal_w <= {1'b1, 4'd1, 6'd32, 6'd0, 6'd63}; @(posedge clk); pal_w <= 23'd0;
        frame(1);
        $display("vm %0d Kawari colour 1 written: RGB %0d %0d %0d", vm, rgb_w, gw, bw);
        if (rgb_w != 89 || gw != 0 || bw != 175) begin $display("FAIL vm %0d Kawari palette write", vm); fails = fails + 1; end
        // K1 D16: Kawari's luma of white 40 (75 + 28 x 51 / 16 = 164), red's amplitude 0 (no chroma), then red's phase + 64 (90 degrees:
        // the chroma's first rise moves by a quarter subcarrier period)
        lt[1] = 18'h28000; lt[2] = 18'h2A500;
        frame(0);
        kw_y = y_w; kw_c = rmax - rmin;
        lt[2] = {6'd42, 8'd144, 4'd13};
        frame(0);
        ph_b = ph_red;
        $display("vm %0d Kawari luma of white 40: %0d; red amplitude 0: swing %0d; red phase 80 -> 144: %0.1f -> %0.1f degrees",
                 vm, kw_y, kw_c, ph_a, ph_b);
        if (kw_y != 164 || kw_c > 2) begin $display("FAIL vm %0d Kawari luma / amplitude", vm); fails = fails + 1; end
        if (ph_b - ph_a - 90.0 > 8.0 || 90.0 - (ph_b - ph_a) > 8.0) begin $display("FAIL vm %0d Kawari phase", vm); fails = fails + 1; end
        if (fails == 0) $display("PASS av_out vm %0d%0s%0s%0s", vm, r56 ? " r56" : "", wl ? " wl" : "", n50 ? " n50" : "");
        else $display("FAIL av_out vm %0d", vm);
        $finish;
    end
endmodule
