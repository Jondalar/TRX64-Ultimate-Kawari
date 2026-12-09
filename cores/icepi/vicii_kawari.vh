`ifndef config_vh_
`define config_vh_

// trx64uk: VIC-II Kawari main b1ee5d7 (after v1.20; K8) + m1nl 0ca04f4 + our patches
// (cores/icepi/vicii-kawari/PORT.md), with every extension of the
// template (K1 D10, U25 D2) and its settings EEPROM (K1.6). The picture
// leaves Kawari as the 4-bit index pix_color with its raster position
// {pix_x, pix_h} (the half dot: hires_raster_x), the colour register writes
// (pal_w) and the composite registers (luma_o); the host draws it (K1 D15,
// D16). Kawari's own DVI/RGB/composite outputs are not built.

// Upstream builds set these from boards/*/build.sh (MAJ=1, MIN=20 for
// v1.20); the Kawari utility reads them (EXT_REG_VERSION_MAJOR/MINOR).
`define VERSION_MAJOR 8'd1
`define VERSION_MINOR 8'd20

// Branch (EXT_REG_VARIANT_NAME1-4)
`define VARIANT_NAME1   8'h4D  // M
`define VARIANT_NAME2   8'h41  // A
`define VARIANT_NAME3   8'h49  // I
`define VARIANT_NAME4   8'h4E  // N

// Board (EXT_REG_VARIANT_NAME5-12). The old "+DVS" (DVI, scaled) is gone
// with WITH_DVI.
`define VARIANT_SUFFIX_1 8'h4C // L
`define VARIANT_SUFFIX_2 8'h47 // G
`define VARIANT_SUFFIX_3 8'h0
`define VARIANT_SUFFIX_4 8'h0
`define VARIANT_SUFFIX_5 8'h0
`define VARIANT_SUFFIX_6 8'h0
`define VARIANT_SUFFIX_7 8'h0
`define VARIANT_SUFFIX_8 8'h0

// ---- extensions (the full set) ---------------------------------------------
`define WITH_EXTENSIONS 1
`define WITH_RAM 1
`define WITH_64K 1
`define CONFIGURABLE_RGB 1
`define CONFIGURABLE_LUMAS 1
`define HIRES_MODES 1
// wrapper: cpu_reset_i comes from the C64's CPU reset (vicii_kawari.v)
`define HIRES_RESET 1
`define WITH_MATH 1
`define WITH_BLITTER 1
// needs WITH_EXTENSIONS, WITH_RAM and WITH_64K (common.vh CPU_COPROC_ENABLED)
`define WITH_CPU_COPROC 1
// The A/V port (designs/c64_kawari/av_out.v) encodes luma/chroma from Kawari's
// composite registers (K1 D16; our patch trx64uk 08). Needs CONFIGURABLE_LUMAS.
`define HOST_LUMA_CHROMA 1
// K1.8 (our patch trx64uk 10): Kawari's picture also leaves on the host's
// analogue RGB (the A/V port) and HDMI: CAP_LO reports RGB and DVI as with
// GEN_RGB / WITH_DVI, so Kawari's utility offers their display flags.
`define HOST_RGB 1
`define HOST_DVI 1
// The display flags (DISPLAY_FLAGS, DISPLAY_FLAGS2) as registers for the host:
// written, read back, persisted and restored as upstream's own, out on
// flags_o (vicii.v) to the A/V port and HDMI (top.v).
`define HOST_FLAGS 1
// LumaCode (DISPLAY_FLAGS2 b2): the luma lookup takes the code's symbols,
// two a dot, and av_out.v puts them on the A/V port's luma.
`define LUMACODE 1
// The enhanced legacy multicolor mode (5d096ec) has no switch of its own:
// HIRES_MODES + WITH_EXTENSIONS (pixel_sequencer.v, extended_palettes).
// Nor have the enhanced sprites (e4bd4f2, K8): common.vh defines
// ENHANCED_SPRITES for HIRES_MODES + WITH_64K (sprites.v, hires_addressgen.v,
// registers $E0-$EF).

// Kawari's settings EEPROM (K1.6, K1 D13): Kawari reads and writes it over SPI
// as on its own boards; kw_eeprom.v answers from the image the app keeps in its
// settings. Implies WITH_SPI and the persist capability (common.vh); the
// wrapper ties the switch input standard_sw to 1 (the chip is the image's).
`define HAVE_EEPROM 1

// Not built: WITH_DVI, GEN_LUMA_CHROMA, HAVE_FLASH, NEED_RGB, GEN_RGB,
// TEST_PATTERN, OUTPUT_DOT_CLOCK.
// PAL_27MHZ / NTSC_26MHZ select DVI timings only (hires_dvi_sync*.v): not set.

// ---- sprite delay pipeline -------------------------------------------------
// The separate process block (sprites.v), as Vivado built it before v1.20.
`define SPRITE_DELAY_BLOCK 1

// ---- RAS/CAS/address timing (addressgen.v, RAS_CAS_CUSTOM) -----------------
// Indices into phi_phase_start (16 dot4x ticks per PHI half).
`define RAS_CAS_CUSTOM 1

// cas/ras from the dot4x rising-edge registers only: the *_N and *_C16X
// values below have no consumer.
`define RAS_CAS_IGNORE_NEGEDGE 1

`define PAL_D4X_RAS_RISE_P 15
`define PAL_D4X_CAS_RISE_P 15
`define PAL_D4X_RAS_FALL_P 3
`define PAL_D4X_MUX_COL_P 4
`define PAL_D4X_CAS_FALL_P 5
`define PAL_D4X_CAS_RISE_N 0
`define PAL_D4X_CAS_FALL_N 0
`define PAL_C16X_RAS_RISE_N 0
`define PAL_C16X_RAS_FALL_N 0
`define PAL_C16X_CAS_RISE_P 0
`define PAL_C16X_CAS_FALL_P 0

`define NTSC_D4X_RAS_RISE_P 15
`define NTSC_D4X_CAS_RISE_P 15
`define NTSC_D4X_RAS_FALL_P 3
`define NTSC_D4X_MUX_COL_P 4
`define NTSC_D4X_CAS_FALL_P 5
`define NTSC_D4X_CAS_RISE_N 0
`define NTSC_D4X_CAS_FALL_N 0
`define NTSC_C16X_RAS_RISE_N 0
`define NTSC_C16X_RAS_FALL_N 0
`define NTSC_C16X_CAS_RISE_P 0
`define NTSC_C16X_CAS_FALL_P 0

// The post-CAS address glitch phase; c64_top.v ties cas_glitch_disable high.
`define D4X_CAS_GLITCH_P 9

// The row address goes out at [1]: v1.20 (5152fbb) updates cycle_type
// (cycles.v), vc/rc (matrix.v), sprite_mc (sprites.v) and the refresh
// counter (addressgen.v) at [0]. Was 2 (MUX_ROW) before v1.20.
`define D4X_MUX_ROW_P 1

`endif // config_vh_
