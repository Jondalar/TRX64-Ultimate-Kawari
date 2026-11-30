// SPDX-License-Identifier: GPL-3.0-or-later
// K1 D15: a copy of VIC-II Kawari's colour registers (COLOR_REGS, 16 x 18 bit RGB, 6 bits a channel), for a picture the host draws
// from Kawari's colour indices (vic_scaler.v on HDMI, av_out.v's RGB on the A/V port). Kawari writes its own register file on port A;
// the same write (pal_w = {we, index, R6, G6, B6}, vicii_kawari.v, our patch trx64uk 07) writes this copy in clk_w, the same clock edge
// (Kawari runs on gclk, sys_clk through the machine pause's BUFGCE). The reset contents are Kawari's (colors.bin's entries, written
// out below; tb_scaler.v compares them with the file), so both hold the same palette from power-up on: Kawari's COLOR_REGS is a RAM
// that no reset clears, and nothing else writes it.
// The read is asynchronous (distributed RAM), registered by the caller in its own clock, as pal_ram.v's: a write and a read in two
// clocks can show one pixel with the old and the new entry mixed; a palette change is quasi-static.
// Each channel widens to 8 bits by repeating its top bits (63 -> 255, 0 -> 0).
module kw_pal (
    input  wire        clk_w,
    input  wire [22:0] pal_w,           // {we, index[3:0], R6, G6, B6}
    input  wire [3:0]  idx,
    output wire [23:0] rgb
);
    (* ram_style = "distributed" *) reg [17:0] pal [0:15];
    initial begin                       // cores/icepi/vicii-kawari/hdl/colors.bin, bits 23:6 of each entry
        pal[0]  = 18'h00000; pal[1]  = 18'h3FFFF; pal[2]  = 18'h2B28A; pal[3]  = 18'h18DB3;
        pal[4]  = 18'h2C3ED; pal[5]  = 18'h12C52; pal[6]  = 18'h0D3B1; pal[7]  = 18'h39ED3;
        pal[8]  = 18'h2D587; pal[9]  = 18'h1A382; pal[10] = 18'h3A75B; pal[11] = 18'h134D3;
        pal[12] = 18'h21861; pal[13] = 18'h29FA7; pal[14] = 18'h1C7F9; pal[15] = 18'h2DB6D;
    end
    always @(posedge clk_w)
        if (pal_w[22]) pal[pal_w[21:18]] <= pal_w[17:0];
    wire [17:0] e = pal[idx];
    assign rgb = {e[17:12], e[17:16], e[11:6], e[11:10], e[5:0], e[5:4]};
endmodule
