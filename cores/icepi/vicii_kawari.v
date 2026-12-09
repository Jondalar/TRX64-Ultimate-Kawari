// ---------------------------------------------------------------------------
// Copyright 2026 Mateusz Nalewajski
//
// This program is free software: you can redistribute it and/or modify
// it under the terms of the GNU General Public License as published by
// the Free Software Foundation, either version 3 of the License, or
// (at your option) any later version.
//
// This program is distributed in the hope that it will be useful,
// but WITHOUT ANY WARRANTY; without even the implied warranty of
// MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
// GNU General Public License for more details.
//
// You should have received a copy of the GNU General Public License
// along with this program. If not, see <https://www.gnu.org/licenses/>.
//
// SPDX-License-Identifier: GPL-3.0-or-later
// ---------------------------------------------------------------------------

// ---------------------------------------------------------------------------
// This file is based on the vicii-kawari distribution
// (https://github.com/randyrossi/vicii-kawari)
// Copyright (c) 2022 Randy Rossi.
// ---------------------------------------------------------------------------

// trx64uk: Kawari main b1ee5d7 (after v1.20; K8) + m1nl 0ca04f4 + our patches
// (vicii-kawari/PORT.md). The port list towards c64_top.v is the one of the
// v1.19 wrapper, less snap_ok, plus cpu_reset, the picture for the host
// (pix_h, pal_w, luma_o; K1.5) and the settings (K1.6: the EEPROM's SPI
// lines, the host's write into the overlay registers, the chip in use, all
// unconditional: constants without HAVE_EEPROM / WITH_EXTENSIONS); the DVI,
// hsync/vsync group stays and drives constants when Kawari's DVI/RGB is not
// built.

`timescale 1ns/1ps

`include "vicii_kawari.vh"
`include "vicii-kawari/hdl/common.vh"

module vicii_kawari #(
  parameter VIDEO_CLK_FREQUENCY = 27_588_750,
  parameter AUDIO_RATE = 48_000
) (
  input clk_dot4x,
  input rst_dot4x,
  input standard_sw,   // without HAVE_EEPROM (T40): 1 = PAL 6569, 0 = NTSC 6567R8; change only with
                       // reset_req. With HAVE_EEPROM unused: the chip is the image's (K1 D17)

  input clk_dvi,       // used with WITH_DVI only
  input rst_dvi,

  // If we are generating luma/chroma, add outputs
`ifdef GEN_LUMA_CHROMA
  output luma_sink,    // luma current sink
  output [5:0] luma,   // luma out
  output [5:0] chroma, // chroma out
`endif

`ifdef WITH_EXTENSIONS
`ifdef HAVE_FLASH
  output flash_s,
`endif
`endif // WITH_EXTENSIONS
  // Kawari's settings EEPROM (HAVE_EEPROM, K1.6): clock, data to it, select
  // (low), data from it; kw_eeprom.v answers. 1 and unused without.
  output spi_c,
  output spi_d,
  output eeprom_s,
  input  spi_q,
  // the host's write into an overlay register (K1.6, our patch trx64uk 09):
  // one per change of hw_tgl, hw_a / hw_d held until hw_ack follows it
  input  hw_tgl,
  input  [7:0] hw_a,
  input  [7:0] hw_d,
  output hw_ack,
  // the chip model Kawari runs (common.vh CHIP*; bit 0 = PAL)
  output [1:0] chip,

  output reset,        // for pulling 6510 reset HIGH
  input reset_req,
  input cpu_reset,     // the 6510's reset as the C64 sees it (HIRES_RESET)
  input stall,
  output clk_phi,      // output phi clock for CPU
  output phi2_l,
  output phi2_p,
  output phi2_h,
  output phi2_n,
  output clk_dot_ext,  // dot clock
  output hsync,        // NEED_RGB only, else 0
  output vsync,
`ifdef GEN_RGB
  output [5:0] red,    // red out for analog RGB
  output [5:0] green,  // green out for analog RGB
  output [5:0] blue,   // blue out for analog RGB
`endif

  input [5:0] adi,     // address (input)
  input fw_we,         // T29: a posted register write at CPU speed (c64_turbo.v)
  input [5:0] fw_a,
  input [7:0] fw_d,
  output [11:0] ado,   // address (output)
  input [7:0] dbi,     // data bus lines (ram/rom)
  output [7:0] dbo,    // data bus lines (ram/rom)
  input [3:0] dbh,     // data bus lines (color)

  input cen,     // chip enable n (LOW=enable, HIGH=disabled)
  input we,     // write enable (LOW=read, HIGH=write)

  output irq,    // irq
  input lp,     // light pen
  output aec,    // aec
  output ba,     // ba
  output ras,    // row address strobe
  output cas,    // column address strobe
  output cas_glitch,
  input cas_glitch_disable,
  output vic_write_db,
  output vic_write_ab,
  // the pixel stream (clk_dot4x), for the host: colour index, raster x, raster
  // line, the half dot ({pix_x, pix_h} = hires_raster_x)
  output [3:0] pix_color,
  output [9:0] pix_x,
  output [8:0] pix_y,
  output pix_h,
  // the colour register writes {we, index, R6, G6, B6} (clk_dot4x), for the
  // host's palette copies (vic_scaler.v, av_out.v)
  output [22:0] pal_w,
  // the composite registers (HOST_LUMA_CHROMA): {black level 6, burst amplitude
  // 4, luma 6, phase 8, amplitude 4 of pix_color one clock later}, for av_out.v
  output [27:0] luma_o,
  // K1.8 (HOST_FLAGS): the display flags for the host's outputs: DISPLAY_FLAGS
  // b5:0 at 5:0, b7 white line at 6, DISPLAY_FLAGS2 b0 NTSC-50 at 7, b2
  // lumacode at 8 (quasi-static)
  output [8:0] flags_o,
  // K1 D18: Kawari's extensions are unlocked ("VIC2" into $D03F, until $D03F
  // bit 7; no reset locks them, D19): $D02F-$D03F are Kawari's (c64_turbo.v)
  output kw_ext_o,
  // $D000-$D02F as a read returns them, without side effects (c64_turbo.v vic_regs)
  output [383:0] sb_regs,

  // Kawari's own HDMI encoder (WITH_DVI only, else constants)
  output [9:0] tmds_0,
  output [9:0] tmds_1,
  output [9:0] tmds_2,

  output [10:0] h_count_dvi,
  output  [9:0] v_count_dvi,

  input  [23:0] overlay_pixel,
  input         overlay_pixel_valid,

  input signed [23:0] audio_sample_word_0,
  input signed [23:0] audio_sample_word_1,
  output audio_sample_en
);

`ifndef WITH_SPI
assign spi_c = 1'b1;
assign spi_d = 1'b1;
`endif
`ifndef HAVE_EEPROM
assign eeprom_s = 1'b1;
`endif
`ifndef WITH_EXTENSIONS
assign hw_ack = hw_tgl;
`endif

`ifdef NEED_RGB
wire active;
wire vic_hsync;
wire vic_vsync;
assign hsync = vic_hsync;
assign vsync = vic_vsync;
`ifndef GEN_RGB
// When we're not exporting these signals, we still need
// them defined as wires (for DVI for example).
wire [5:0] red;
wire [5:0] green;
wire [5:0] blue;
`endif
`else
assign hsync = 1'b0;
assign vsync = 1'b0;
`endif

`ifdef WITH_DVI
wire rst_dvi_i;
wire [23:0] rgb = {{red, 2'b00}, {green, 2'b00}, {blue, 2'b00}};

cdc_sync cdc_sync_0 (
  .clk_dst(clk_dvi),
  .rst_dst(rst_dvi),
  .in(reset),
  .out(rst_dvi_i)
);

wire [23:0] pixel = overlay_pixel_valid ? overlay_pixel : rgb;

hdmi #(
  .DVI_OUTPUT(1'b0),
  .IT_CONTENT(1'b1),
  .VIDEO_ID_CODE(17),
  .VIDEO_RATE(VIDEO_CLK_FREQUENCY),
  .AUDIO_RATE(AUDIO_RATE),
  .AUDIO_BIT_WIDTH(24),
  .BIT_WIDTH(10),
  .BIT_HEIGHT(10),
  .SCREEN_X_START(132),
  .SCREEN_X_END(852),
  .SCREEN_Y_START(16),
  .SCREEN_Y_END(592),
  .FRAME_WIDTH(882),
  .FRAME_HEIGHT(624),
  .VENDOR_NAME(64'h4336340000000000), // "C64" + nulls
  .PRODUCT_DESCRIPTION(128'h43363400000000000000000000000000), // "C64" + nulls
  .SOURCE_DEVICE_INFORMATION(8'h08)
) hdmi_0 (
  .clk_pixel(clk_dvi),
  .reset(rst_dvi || rst_dvi_i),

  .rgb(pixel),
  .hsync(vic_hsync),
  .vsync(vic_vsync),
  .cx(h_count_dvi),
  .cy(v_count_dvi),
  .de(active),

  .tmds_0(tmds_0),
  .tmds_1(tmds_1),
  .tmds_2(tmds_2),

  .audio_sample_word_0(audio_sample_word_0),
  .audio_sample_word_1(audio_sample_word_1),
  .audio_sample_en(audio_sample_en)
);
`else
assign tmds_0 = 10'd0;
assign tmds_1 = 10'd0;
assign tmds_2 = 10'd0;
assign h_count_dvi = 11'd0;
assign v_count_dvi = 10'd0;
assign audio_sample_en = 1'b0;
`endif

`ifdef OUTPUT_DOT_CLOCK
// NOTE: This hack will only work breadbins that use
// 8701 clock ICs and that IC MUST be removed.
// i.e. 250425 250466
// This will NOT currently work on short board motherboards
// The unit with this hack should NEVER be plugged into a
// motherboard without the clock circuit being disabled.
reg[3:0] dot_clock_shift = 4'b1100;

always @(posedge clk_dot4x) dot_clock_shift <= {dot_clock_shift[2:0], dot_clock_shift[3]};

assign clk_dot_ext = dot_clock_shift[3];
`else
assign clk_dot_ext = 1'b0;
`endif

// Instantiate the vicii with our clocks and pins.
vicii vic_inst (
  .rst(reset),
  .rst_req(reset_req || rst_dot4x),
`ifdef HIRES_RESET
  // HIRES_RESET clears the hires mode while the CPU's reset is held (registers,
  // outside the VIC's own rst). A C64 reset does not reset the VIC here
  // (c64_core.v: vic_reset_req is 0), so this is the CPU's line, not ~reset.
  .cpu_reset_i(~cpu_reset),
`endif
`ifdef HAVE_EEPROM
  // the switch that inverts the image's standard on Kawari's boards: off, the
  // chip is the image's (registers_eeprom.vi chip pass)
  .standard_sw(1'b1),
`else
  .standard_sw(standard_sw), // 1 = pal, 0 = ntsc
`endif
`ifdef WITH_EXTENSIONS
  // the SPI lock closed (no bit-banged SPI from the C64: no flash to update),
  // the extensions and the persistence open
  .spi_lock(1'b0),
  .extensions_lock(1'b0),
  .persistence_lock(1'b0),
  .hw_tgl(hw_tgl),
  .hw_a(hw_a),
  .hw_d(hw_d),
  .hw_ack(hw_ack),
`ifdef HAVE_FLASH
  .flash_s(flash_s),
`endif
`ifdef HAVE_EEPROM
  .cfg_reset(1'b1),           // the board's button that clears the magic: not pressed
  .eeprom_s(eeprom_s),
`endif
`ifdef WITH_SPI
  .spi_d(spi_d),
  .spi_q(spi_q),
  .spi_c(spi_c),
`endif
`endif // WITH_EXTENSIONS
  .clk_dot4x(clk_dot4x),
  .stall(stall),
  .clk_phi(clk_phi),
  .phi2_l(phi2_l),
  .phi2_p(phi2_p),
  .phi2_h(phi2_h),
  .phi2_n(phi2_n),
`ifdef GEN_LUMA_CHROMA
  .luma_sink(luma_sink),
  .luma(luma),
  .chroma(chroma),
  .ntsc_50(),
`endif
`ifdef NEED_RGB
  .active(active),
  .hsync(vic_hsync),
  .vsync(vic_vsync),
  .red(red),
  .green(green),
  .blue(blue),
`endif
`ifdef WITH_DVI
  .clk_dvi(clk_dvi),
  .rst_dvi(rst_dvi || rst_dvi_i),
  .h_count_dvi(h_count_dvi),
  .v_count_dvi(v_count_dvi),
`endif
  .clk_col16x(1'b0),
  .clk_col16x_4tm(1'b0),
  .adi(adi),
  .fw_we(fw_we),
  .fw_a(fw_a),
  .fw_d(fw_d),
  .ado(ado),
  .dbi({dbh, dbi}),
  .dbo(dbo),
  .ce(cen),
  .rw(~we),
  .aec(aec),
  .irq(irq),
  .lp(lp),
  .ba_d2(ba),
  .ras(ras),
  .cas(cas),
  .cas_glitch(cas_glitch),
  .cas_glitch_disable(cas_glitch_disable),
  .ls245_data_dir(),
  .ls245_addr_dir(),
  .vic_write_db(vic_write_db),
  .vic_write_ab(vic_write_ab),
  .rw_ctl(),
  .chip(chip),
  .pix_color(pix_color),
  .pix_x(pix_x),
  .pix_y(pix_y),
  .pix_h(pix_h),
  .pal_w(pal_w),
  .luma_o(luma_o),
  .flags_o(flags_o),
  .kw_ext_o(kw_ext_o),
  .sb_regs(sb_regs)
);

endmodule
// vim:ts=2 sw=2 tw=120 et
