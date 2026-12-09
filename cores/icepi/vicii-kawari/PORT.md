# vicii-kawari for trx64uk: upstream main b1ee5d7 (after v1.20) + m1nl + our patches (PORT)

Prepared and applied 2026-11-29 on tag v1.20 (K1.4: U25 A and B in one step, K1 D11). Moved onto upstream's `main` b1ee5d7 on
2026-12-09 (K8, `docs/specs/K8-kawari-upstream-sync.md`): the same 29 patches, rebased one by one; how each one met upstream's new
code: "K8: the rebase onto b1ee5d7" below.

## Sources

| part | where | commit |
|---|---|---|
| Kawari upstream | github.com/randyrossi/vicii-kawari, `main` | `b1ee5d705e8d9233fdaa4455e3b01d90f7f19b0d` (2026-12-09; 22 commits after tag `v1.20` = `64bd988805ce88d613290dba9cdf7939ca95882f`; Randy Rossi: still 1.20, before its final release) |
| m1nl's icepi-zero changes | github.com/m1nl/vicii-kawari `main` | `dbdc3d9..0ca04f4` (18 commits; nothing newer on 2026-12-09) |
| our edits | TRX64-Ultimate-Kawari `cores/icepi/vicii-kawari/hdl` | on m1nl `ca8c43dc` (`vicii.v`, `sprites.v`, `registers_scaled.v`) |
| Arlet Ottens' 6502 (inside upstream `cpu6502.v`) | github.com/Arlet/verilog-6502 | `e930327` (cpu.v, ALU.v; checked 2026-11-29) |

Result: `hdl/` here (the files the build reads: `designs/c64_kawari/build.tcl`); the series as `git format-patch` on b1ee5d7 in
`patches-b1ee5d7/` (0001-0018 m1nl's, 0019-0029 ours). `git am` of the 29 files on b1ee5d7 gives `hdl/` byte for byte. The series on
v1.20 (`patches-v1.20/`) is in git history before K8.

## Upstream after v1.20 (`v1.20..b1ee5d7`, the commits that touch `hdl/`)

| commit | what | here |
|---|---|---|
| 999b124 | test mode defines renamed (HIRES_TEST_*) | SIMULATOR_BOARD only (`colorreg.v`, `videoram.v`, `registers_common.vi`) |
| f2fabf5 | #36: CAP_LO's luma bit tests CONFIGURABLE_LUMAS; CAP bit 5 reserved | taken; the same fix as our patch 28's `common.vh` part. That block now also defines GEN_LUMA_CHROMA for CONFIGURABLE_LUMAS: patch 28 keeps it off with HOST_LUMA_CHROMA (below) |
| 014f9d2 | CAP_LO in the order of the CAP_*_BIT defines | taken; the same order as our patch 28's |
| d9414f2 | port 1 and port 2's VAL read and write share one case (`is_port_2`) | taken; m1nl 09's positional arguments on the merged calls |
| a699a28 | DVI scaler line buffer: even/odd halves instead of {cur, prev} | taken; SCALED_BUILD only (not built here); m1nl 11 and 18 reapplied on it |
| e4bd4f2 | enhanced sprites: 3 bitplanes from video RAM, registers $E0-$EF, CAP_HI bit 1 | built: common.vh defines ENHANCED_SPRITES for HIRES_MODES + WITH_64K, both in our config |
| 3f8381b | #45: a CPU write to a colour/luma register through a port moves the port's pointer | taken (patch 27 keeps it to the CPU's writes). Before, `*_aw` rose on the tick the auto-increment block cleared it, so the pointer never moved (v1.20 and our build up to K8) |
| 2c4d455, 136d08e | #49: "V" restarts the unlock sequence | taken |
| 407ea64 | a lone "2" after a deactivate no longer unlocks again | taken |

The other commits change tools, tests, documentation and the Efinix boards (`boards/`, `disks/`, `doc/`, `simulator/`,
`hdl/efinix_trion/`), not built here.

## K8: the rebase onto b1ee5d7

`git rebase --onto b1ee5d7 v1.20` of the 29 patches. Clean: 01-04, 06-08, 10, 12-17, 20, 22, 24, 25, 29 (03 and 22 with moved context
only). Resolved or changed:

| # | conflict | resolution |
|---|---|---|
| 05 | `handle_persist(rst_req)` beside upstream's new enhanced sprite strobes at the top of the register block | both: the strobes, then `handle_persist(rst_req)` |
| 09 | the named `read_ram`/`write_ram` arguments of port 1 and port 2 (now one case, d9414f2) | positional arguments as m1nl, with upstream's `is_port_2` muxes; the separate VIDEO_MEM_2_VAL cases stay gone |
| 11 | the scaler's `linebuf_color` (gone in a699a28) | m1nl's pipeline on upstream's halves: `lb_even`/`lb_odd` select on `active_buf_dvi[1]`, the sums from the registered products. SCALED_BUILD only, not built here |
| 18 | the same place | m1nl's SCALER_USE_MUL branch around the sums. SCALED_BUILD only |
| 19 | the end of the in-block sprite delay (`endif // SIMULATOR_BOARD`) after upstream's enhanced sprite delay registers | both: upstream's registers, then `endif // SPRITE_DELAY_BLOCK`. Upstream put the same registers into the separate block, which SPRITE_DELAY_BLOCK selects |
| 21 | `wa`/`wd` beside upstream's `is_port_2` | both. `is_port_2` stays on `addr_latched`: the extension registers' writes ($2F-$3F) stay on the bus path (only the standard registers take the posted write) |
| 23 | (no conflict) | two more of its kind added: vicii.v hands `lumacode_p1/p2` to `vic_registers` before their declaration (v1.20's LumaCode block), sprites.v's enhanced sprite line RAM reads `active_sprite2` before `active_sprite1-6` are declared (e4bd4f2); the declarations move up. iverilog refused both (the bench `kw_eeprom`) |
| 26 | `ifdef GEN_LUMA_CHROMA` before the blanking registers' write, after upstream's new $E0-$EF write case | upstream's case, then `ifdef LUMA_CHROMA_REGS` |
| 27 | the `*_aw <= 1` that patch 27 kept to CPU writes (`*_wr_cpu`) in the read-modify-write; 3f8381b moved it into `write_ram` | upstream's place with `if (from_cpu)`; `color_regs_wr_cpu`/`luma_regs_wr_cpu` go (they only fed that condition) |
| 28 | CAP_LO's order (upstream now has the same) | upstream's list. `common.vh`: upstream's CONFIGURABLE_LUMAS block (f2fabf5) with GEN_LUMA_CHROMA kept off under HOST_LUMA_CHROMA (our A/V port encodes from the composite registers; Kawari's own encoder is not built); our `elsif CONFIGURABLE_LUMAS` branch is gone (the first branch now tests it) |

## Patch series (resolutions on v1.20, K1.4 on)

| # | commit | what | resolution |
|---|---|---|---|
| 01 | m1nl 703eb58 | phi2_l/p/h/n enables; sync module without EFINIX | Conflicts in `vicii.v` port list and sync select: kept v1.20 (WITH_DVI selects `hires_dvi_sync` and sets HAVE_SYNC_MODULE, else `hires_vga_sync`; without WITH_DVI the registers get `.clk_dvi(clk_dot4x)`, their `clk_dvi` is unconditional in v1.20). v1.20 already unbinds the sync module from EFINIX; m1nl's inversion (HAVE_SYNC_MODULE defines WITH_DVI) would force DVI on. Carried: phi2 outputs, `rst` in allow_bad_lines and the raster IRQ. |
| 02 | m1nl c7782cc | DVI raster sync | clean (DVI only) |
| 03 | m1nl 31de3ee | phi2 generator; cas_glitch | m1nl edited `addressgen_spartan.v`, deleted by v1.20 (f13c243); ported into `addressgen.v` (ex `addressgen_efinix.v`): v1.20's `ras_registers` kept, m1nl's `cas_glitch`/`cas_glitch_disable` added, `CAS_GLITCH` -> v1.20's `D4X_CAS_GLITCH_P`. |
| 04 | m1nl fe90eb3 | DVI hsync/vsync; raster reset | `raster.v`, `vicii.v`, `hires_dvi_sync_scaled.v` clean. v1.20's `registers_scaled.v` is a wrapper of `registers_common.vi`: m1nl's hunk goes into its SCALED_BUILD region. Same rule for every later `registers_scaled.v` hunk (SCALED_BUILD region if scaler, common code otherwise). |
| 05 | m1nl e90e028 | reset refactor, `rst_req`, chip combinational | `registers_no_eeprom.*`, `vicii.v` clean; `registers_common.vi`: `input rst_req`, `handle_persist(rst_req)`. m1nl's two files disagree (`registers.v`: `rst || rst_req`, `registers_scaled.v`: `rst_req`). Taken `rst_req`: the variant m1nl builds and we run; with the new `registers_no_eeprom.vi` `rst` is high while the counter runs, so `rst || rst_req` would hold the counter at 0 forever. |
| 06 | m1nl d1b42e6 | no ram_style attributes | clean; `rgb_RAM` hunk into SCALED_BUILD. COLOR_REGS (16x24) loses v1.20's WITH_64K "distributed"/"block" attribute; Vivado chooses. |
| 07 | m1nl 98aaa10 | rename h/v_count_dvi | clean |
| 08 | m1nl 0cd9c56 | DVI reset | `registers_common.vi`: `input rst_dvi` (unconditional, as m1nl), scaler read reset. `vicii.v`: kept both; WITH_DVI connects `rst_dvi`, the else branch `.rst_dvi(rst)` beside `.clk_dvi(clk_dot4x)`, so the port is never open. |
| 09 | m1nl 5fd6c16 | `stall`; hires_raster_x always | clean but one: `vicii.v` keeps `ifdef HIRES_MODES` around `hires_vga_sync`'s `.hires_raster_x` (that port is conditional in `hires_vga_sync.v`; m1nl builds only the DVI one). Register hunks into `registers_common.vi`: `rgb_RAM` width, the 5 `read_ram`/`write_ram` calls from named to positional arguments (order checked against `registers_ram.vi`; v1.20 has the same 5 calls), SCALED reorder. |
| 10 | m1nl 80f61c5 | DVI without extensions | `registers_common.vi`: end of the declarations' WITH_EXTENSIONS block moved up (as m1nl), NEED_RGB `last_*` resets active, `parameter data_width`. No effect with WITH_EXTENSIONS. |
| 11 | m1nl ab87f05 | DVI scaler pipeline | applies to the SCALED_BUILD region unchanged |
| 12 | m1nl 9d85b93 | RAS_CAS_CUSTOM | `ifndef RAS_CAS_CUSTOM` around `addressgen.v`'s defines; conflict at `D4X_MUX_ROW_P`: v1.20's `1` (5152fbb) kept inside the guard. `addressgen_spartan.v` stays deleted. The config now supplies v1.20's names. |
| 13 | m1nl 0b8c798 | config.vh outside common.vh | clean; `rev_3`, `rev_4L` tops deleted upstream, dropped |
| 14 | m1nl de9d2a1 | phi2_h at [1] | clean (undone by 15) |
| 15 | m1nl c4b26f1 | phi2_h at [9] | clean |
| 16 | m1nl ca8c43d | RAS_CAS_IGNORE_NEGEDGE | v1.20's `cas`/`ras` OR three sources (dot4x pos, dot4x neg, clk_col16x); under RAS_CAS_IGNORE_NEGEDGE only the dot4x rising-edge registers (m1nl's), else v1.20's OR. `ras_registers` is the dot4x register in both, as m1nl's `.ras(ras)`. |
| 17 | m1nl 10162c3 | `char_buf` LUTRAM (`bus_access.v`) | clean. Not in our ca8c43dc copy. The write becomes non-blocking; the reads are in the other case arm, no same-tick read-after-write. |
| 18 | m1nl 0ca04f4 | scaler multipliers | clean (SCALED_BUILD + SCALER_USE_MUL only) |
| 19 | trx64uk 01 | `SPRITE_DELAY_BLOCK` | v1.20 keeps only the Efinix sprite delay (inside the main block) and the old Xilinx one under SIMULATOR_BOARD (32dde13, "xilinx agrees with verilog"). Our define selects the separate block (same code as the SIMULATOR_BOARD block, which `diff` shows identical to the in-block copy); `common.vh` sets it for SIMULATOR_BOARD. |
| 20 | trx64uk 02 | `pix_color/pix_x/pix_y` | ours, carried |
| 21 | trx64uk 03 | posted register write `fw_*` | ours, carried. The standard write case leaves the bus `~rw` branch for a block after the r/w block, condition `fw_we || (aec && !ce && addr_latch_done && !rw && phase[DATA_DAV])` (the bus path's own conditions). v1.20's case body equals ca8c43dc's (diffed) but for `dbi`/`addr_latched` -> `wd`/`wa`. Moving it later changes no priority: no other writer of those registers sits between the old and the new place. |
| 22 | trx64uk 04 | `sb_regs` | ours, carried (see "our edits"). $D019/$D01A take v1.20's WITH_RAM read form. |
| 23 | trx64uk 05 | `hires_sprite_active` declared before use | upstream reads it in the `pixel_color3` mux before declaring it (HIRES_MODES only); iverilog refuses. Declaration moved up. |
| 24 | trx64uk 06 | the half dot `pix_h` | ours (K1 D15): `pix_h = hires_raster_x[0]`, so `{pix_x, pix_h}` = `hires_raster_x` (raster.v counts it on `dot_rising[0]` and `[2]`, `raster_x` on `[0]`, both 0 at the line start; from the second line after `rst` on), the address upstream's scan buffer writes `pixel_color3` at (`hires_vga_sync.v`). |
| 25 | trx64uk 07 | COLOR_REGS distributed, its writes out | ours (K1 D15): `pal_w` = `{color_regs_wr_a, color_regs_addr_a, color_regs_data_in_a[23:6]}`, the port-A write (whole entry: the one-channel read-modify-write); `colorreg.v` `ram_style "distributed"` (patch 06 dropped the attribute and Vivado took a RAMB36; port B reads address 0 without NEED_RGB). |
| 26 | trx64uk 08 | HOST_LUMA_CHROMA | ours (K1 D16): `common.vh` defines LUMA_CHROMA_REGS for GEN_LUMA_CHROMA or HOST_LUMA_CHROMA; the black level (0x80) and burst amplitude (0x81) registers, their resets (12, 12) and CAP_LO's composite bit follow it; `luma_b` = LUMA_REGS port B (pixel_color3's luma, phase, amplitude one clock later), `luma_o` = `{blanking_level, burst_amplitude, luma_b}`. White line, NTSC-50, lumacode stay GEN_LUMA_CHROMA's. |
| 27 | trx64uk 09 | HAVE_EEPROM on `rst_req`, the host's write port | ours (K1.6). m1nl 05 hands `handle_persist` `rst_req` where v1.20 handed `rst`, which only the sequence lifts: with a request of a few clocks the chip pass never ran and `rst` never fell. A request now (re)starts the read (rst up, warm-up pass, chip pass in reset, rst down, registers pass), a write in progress is dropped; the passes test `rst`. The registers pass's `write_ram` takes positional arguments (named ones are not Verilog-2005; yosys refuses). `chip` starts as the 6569R3. `hw_tgl/hw_a/hw_d/hw_ack`: the host's write into the overlay registers (`write_ram`, from_cpu 0, no persist), one per toggle, in the VIC half at phase 8, not while the EEPROM read runs. The colour/luma read-modify-write sets `*_aw` (the port pointer's auto-increment) only for a CPU write (`*_wr_cpu`); upstream also incremented after the registers pass's writes. |
| 28 | trx64uk 10 | CAP_LO's bit order, the host's display flags, lumacode | ours (K1.8, D23). `registers_ram.vi`: CAP_LO in the order of `common.vh`'s CAP_*_BIT (bit 0 RGB ... bit 7 HIRES), the masks Kawari's utility tests (`disks/util/include/kawari.h` CAP_RGB_BIT 1 ...); upstream's list puts RGB at bit 7 and HIRES at bit 0. `common.vh`: HAS_CONFIG_LUMA_CAP with CONFIGURABLE_LUMAS and the composite registers (upstream tests CONFIGURABLE_LUMA, which no build defines), HAS_RGB_CAP / HAS_DVI_CAP with HOST_RGB / HOST_DVI. HOST_FLAGS: `host_flags`, DISPLAY_FLAGS b5:0 and b7 and DISPLAY_FLAGS2 b0 and b2 as registers (written, read back, persisted bit for bit, restored by the chip pass and the registers pass), out on `flags_o`; without NEED_RGB / GEN_LUMA_CHROMA upstream persisted 0 for every DISPLAY_FLAGS bit (and swaps b4/b5 in the persisted byte). LUMACODE with HOST_FLAGS: `lumacode` / `lumacode_ff` for the luma lookup's symbols. |
| 29 | trx64uk 11 | the extensions' unlock out | ours (K1 D18, 2026-12-02): `vicii.v` output `kw_ext_o` = `extra_regs_activated` (0 without WITH_EXTENSIONS), for c64_turbo.v: the turbo registers answer only while Kawari is locked, and in turbo Kawari's $2F-$3F are bus cycles while it is unlocked. |

Parity check: the set of changed lines `v1.20..HEAD` in `registers_common.vi` equals m1nl's `dbdc3d9..0ca04f4` in `registers_scaled.v` (sorted line sets, whitespace aside); `vicii.v` and `addressgen.v` differ only in the resolutions above.

## Our edits on ca8c43dc, classified

| file | hunk | class | |
|---|---|---|---|
| vicii.v | ports `fw_we/fw_a/fw_d`, pass-through to registers | b | T29 turbo posted writes (c64_turbo.v `fw_*`) |
| vicii.v | ports + assigns `pix_color/pix_x/pix_y` | b | the host's picture (vic_scaler.v, av_out.v, pix_layer.v; udp_stream.v until K1 D20); since K1.5 also `pix_h`, `pal_w`, `luma_o` (patches 24-26) |
| vicii.v, registers | `sb_regs` port, vector | **b, not a** | not only the state bus: c64_top.v:1573-1574 feeds it to c64_turbo.v (`vic_regs`, `vic_d011`, `vic_d012`); the turbo CPU's VIC reads come from it (c64_turbo.v:353, 378, 395-396). D8 keeps the turbo. |
| vicii.v | `snap_ok` port and assign, `sprite_quiet` wire | a | dropped (snapshots go, D8) |
| sprites.v | `sprite_quiet` port and block | a | dropped |
| registers | `wa`/`wd`, write case moved | b | the posted write |

No other edits (no timing fixes) exist in our copy.

## Config (`vicii_kawari.vh`) and wrapper (`vicii_kawari.v`)

Config: WITH_EXTENSIONS, WITH_RAM, WITH_64K, CONFIGURABLE_RGB, CONFIGURABLE_LUMAS, HIRES_MODES, HIRES_RESET, WITH_MATH, WITH_BLITTER,
WITH_CPU_COPROC, HOST_LUMA_CHROMA (ours, patch 26: the A/V port's encoder, av_out.v), HAVE_EEPROM (K1.6: the settings EEPROM, emulated
outside Kawari by `cores/icepi/kw_eeprom.v`), HOST_RGB, HOST_DVI, HOST_FLAGS, LUMACODE (ours, patch 28, K1.8); the enhanced multicolor mode
has no switch (HIRES_MODES + WITH_EXTENSIONS, `pixel_sequencer.v`), nor have the enhanced sprites (K8, e4bd4f2: ENHANCED_SPRITES
from HIRES_MODES + WITH_64K, `common.vh`). Not: WITH_DVI, GEN_LUMA_CHROMA, HAVE_FLASH, WITH_SPI, NEED_RGB,
HAVE_SYNC_MODULE, PAL_27MHZ/NTSC_26MHZ (DVI timings only). Version 1.20 (upstream's
build.sh), variant MAIN/LG. Timing: RAS_CAS_CUSTOM, RAS_CAS_IGNORE_NEGEDGE, our values in v1.20's names, `D4X_MUX_ROW_P 1` (was
`MUX_ROW 2`; 5152fbb taken whole). Our arbiter latches the row on the first clock with RAS low (c64_bus_arbiter.v:285-289, RAS falls at
[3]) and the U26 latch while RAS is high (:256-257): both see the row from [1] as from [2].

Wrapper port changes against today's: `snap_ok` removed; `cpu_reset` (input, the 6510's reset as c64_top.v:1672 makes it) added for
HIRES_RESET (a C64 reset does not reset the VIC: c64_core.v:358 `vic_reset_req(1'b0)`, so `~reset` as before never fires);
`hsync`/`vsync` unconditional (0 without NEED_RGB); `tmds_*`, `h/v_count_dvi`, `audio_sample_en` unconditional (0 without WITH_DVI);
`overlay_pixel*`, `audio_sample_word_*`, `clk_dvi`, `rst_dvi` unused without WITH_DVI. Inside: `clk_col16x_4tm` (new in v1.20) tied 0.
K1.5 (2026-11-30): outputs `pix_h`, `pal_w`, `luma_o` (patches 24-26) through c64_top.v (`vic_pix_h`, `vic_pal_w`, `vic_luma_o`) and
c64_core.v to top.v: vic_scaler.v and av_out.v (`kw_pal.v` copies of COLOR_REGS), av_out.v's Y/C (`luma_o`).
K1.6 (2026-11-30): outputs `spi_c`, `spi_d`, `eeprom_s`, `chip`, `hw_ack`, inputs `spi_q`, `hw_tgl`, `hw_a`, `hw_d`, all unconditional
(constants without HAVE_EEPROM / WITH_SPI / WITH_EXTENSIONS), through c64_top.v (`vic_spi_*`, `vic_hw_*`, `vic_chip`, `vic_rst`) to
c64_core.v's `kw_eeprom.v`. With HAVE_EEPROM `standard_sw` is tied 1 inside (the chip is the image's, K1 D17); `cfg_reset` tied 1 (inactive);
locks: `spi_lock` 0 (closed: no raw SPI from the C64, the utility's EEPROM editor does not work), `extensions_lock` 0, `persistence_lock` 0
(saves open).
K1.8 (2026-12-01): output `flags_o` (patch 28) through c64_top.v (`vic_flags_o`) and c64_core.v (`kw_flags`, with `kw_chip_o`) to top.v:
HDMI's raster lines (vic_scaler.v `scan`), av_out.v's white line and NTSC-50; the chip selects the 6567R56A's raster in top.v.
K1 D18 (2026-12-02): output `kw_ext_o` (patch 29) through c64_top.v (`vic_kw_ext`) to c64_turbo.v (`kw_ext`).

## Open points

1. Closed by K1 D18 (built 2026-12-02, patch 29): in turbo, while Kawari is unlocked, every access to $2F-$3F (every mirror in
   $D000-$D3FF) is a bus cycle (c64_turbo.v `c_kx`); while it is locked a write to $3F is one, so the unlock reaches Kawari in turbo.
   Before, reads there returned $FF (`vi < 48`) and posted writes reached nothing (trx64uk 03 covers the standard registers only).
2. Closed by K1 D18 (built 2026-12-02): the turbo registers ($D030, $D031, $D0BC with the mirrors of its 6-bit decode, $D07A/$D07B)
   answer a read only while Kawari is locked and their own switch is on (c64_turbo.v `treg`, `tr_oe`), and take a write only while
   Kawari is locked. Before, they answered every read at normal speed, switch off too ($FF), and hid Kawari's math result bytes
   ($D030/$D031) and VIDEO_MEM_2_LO ($D03C, Kawari demo 1's ball.prg: its colour rotation's `inc $D03C` read $FF).
3. `stall` x 5152fbb: stall freezes `phi_phase_start` (not `dot_rising`) and is raised on [0] only; v1.20 puts cycle_type, vc/rc,
   sprite_mc++ and refc-- on [0] (char_buf_counter++ was there already). On trx64uk `vic_stall` cannot rise: c64_mem.v answers each
   read the next clock (`cmd_ready = 1`, `rdata_valid <= cmd_valid && !cmd_we`), so `mem_rdata_valid_combined` is never 0.
4. Closed by patch 28 (K1.8): CAP_LO's config-luma bit follows CONFIGURABLE_LUMAS with the composite registers, and CAP_LO's bits are
   in the order the utility tests. Upstream has both since f2fabf5 and 014f9d2 (K8).
5. `extra_regs_activated` is cleared by neither the VIC's nor the CPU's reset (only by $D03F bit 7 or a new bitstream).
6. Not measured: the full set without NEED_RGB (U25's 5,044 LUT had NEED_RGB and Kawari's VGA line buffers, ~405 LUT); the legacy
   picture against v1.19 (U25 A4).
7. Since trx64uk 09 (K1.6) the registers pass and the host's writes do not move the CPU's port 1/2 pointer after a colour or luma
   write; upstream's pass does when that port's auto-increment is on (the flags survive a VIC restart; since 3f8381b `write_ram` sets
   `*_aw` for every caller). Here the pointer stays where the program left it. Since K8 a CPU write moves it (upstream #45; before,
   it never moved: `*_aw` rose on the tick the auto-increment block cleared it).
8. `extra_regs_activation_ctr` has no initial value and no reset (upstream): the FPGA gives it 0; a simulator needs it set
   (`sim/kw_eeprom/tb_kw_eeprom.v` does).

## Checks run (local)

- iverilog 13 `-g2012`, top `vicii` and top `vicii_kawari`, full config: elaborates (after trx64uk 05).
- yosys 0.70 `read_verilog -sv; hierarchy -check; proc; check`: no errors, no implicit nets; the only driver warnings are sprites.v's
  shared `integer n` loop variable (upstream, also in the old Xilinx block).
- verilator 5.052 `--lint-only -Wall`: no errors; no WIDTH/MULTIDRIVEN/UNDRIVEN on the touched files.
- iverilog smoke run, 2 PAL frames: raster 0-503 x 0-311, one RAS fall per half cycle, a posted `fw` write to $D020 shows in `sb_regs`.
- K1.5 (patches 24-26): iverilog elaborates top `vicii_kawari`; yosys `hierarchy -check; proc` on `vicii_kawari` and on `c64_core`
  (build.tcl's sources): no errors, no implicit nets; `patch -p1` of 0024-0026 on the tree before reproduces `hdl/` byte for byte.
- K1.6 (patch 27): yosys `hierarchy -check; proc` on `c64_core` and `top` (build.tcl's sources): no errors, no new implicit nets (the
  51 of the reDIP SID's generate blocks as before); `patch -p1` of 0027 on the tree before reproduces `hdl/` byte for byte;
  `designs/c64_kawari/sim/kw_eeprom` (iverilog) runs Kawari with HAVE_EEPROM against `kw_eeprom.v`: both reads, a persist write,
  the host's writes.
- K1 D18 (patch 29): `ci/lint.sh bits:c64_kawari` ok; yosys parse of c64_core (build.tcl's sources): no new implicit nets;
  `patch -p1` of 0029 on the tree before reproduces `hdl/vicii.v`; `designs/c64_kawari/sim/turbo/run.py kawari regs` PASS, the control
  (c64_turbo.v before D18) FAILED 7.
- K8 (2026-12-09, the rebase onto b1ee5d7): `git am` of `patches-b1ee5d7/` on b1ee5d7 reproduces `hdl/`; `ci/lint.sh` ok; yosys
  `hierarchy -check -top vicii_kawari; proc; check` (build.tcl's Kawari files and the wrapper): no errors, no implicit nets, the same
  driver warnings as before K8 (sprites.v's shared `integer n`), one more memory taken as registers (`sprite_pix_cnt`, e4bd4f2);
  verilator 5.052 `--lint-only -Wall`: no errors, no WIDTH/MULTIDRIVEN/UNDRIVEN, against the tree before K8 7 more BLKSEQ and 5 more
  PROCASSINIT (upstream's new code); `designs/c64_kawari/sim/kw_eeprom` PASS (it elaborates again after patch 23's two additions) with
  the new check that a CPU write through port 1 moves the pointer (#45).
