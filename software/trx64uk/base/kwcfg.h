// Kawari's settings (K1.6; docs/specs/K1-kawari-core.md §4 K1.6, D13, D14, D17, D21): the image of Kawari's settings EEPROM (cores/icepi/kw_eeprom.v,
// the TOML A block kawari_eeprom) made from the core's settings, what Kawari writes into it taken back into them, the core menu's page Kawari, the chip
// in step with System Mode, and the palette of the freeze text and the still from Kawari's palette. lib_trx64u.cc gives the handlers their names.
#ifndef TRX64U_KWCFG_H
#define TRX64U_KWCFG_H

#include <stdint.h>
#include "ops.h"

// ---- the handlers of the library's record
int kw_fx_chip(CoreCtx *c, const OpArgs &a, OpOut &o);      // "Kawari Chip"
int kw_fx_flags(CoreCtx *c, const OpArgs &a, OpOut &o);     // "Kawari Display Flags", "Kawari Display Flags 2"
int kw_fx_bank(CoreCtx *c, const OpArgs &a, OpOut &o);      // the texts that hold the four chips' banks
int kw_fx_select(CoreCtx *c, const OpArgs &a, OpOut &o);    // "Kawari Colour": which colour the page's rows show
int kw_fx_edit(CoreCtx *c, const OpArgs &a, OpOut &o);      // the page's rows: the running chip's values of that colour, its black level and burst
int kw_op_reload(CoreCtx *c, const OpArgs &a, OpOut &o);    // kawari.reload
int kw_op_factory(CoreCtx *c, const OpArgs &a, OpOut &o);   // kawari.factory
const char *kw_state_chip(CoreCtx *c);                      // kawari.chip: the chip Kawari runs
const char *kw_state_dirty(CoreCtx *c);                     // kawari.dirty: "yes" while Kawari's writes wait to go into the settings

// The init hook (c64core.cc), at the start and at every reset: the first call writes the image from the settings and restarts Kawari; a later one puts
// in a chip the settings got without it (Kawari's utility saved one: as on the board, it takes effect at the next reset).
void kw_init_hook(void);
// F8 "Restart core" (K1 D26: a cold boot): what Kawari wrote and the settings have not taken yet goes into them first, then the next init hook starts
// from the settings as at power-on (the whole image, Kawari restarted, a chip Kawari's utility saved taken now).
void kw_cold_start(void);
// The core's service poll (c64.service, every 20 ms while the machine runs): Kawari's state, and its writes into the settings once they stop.
void kw_service(void);
// u64.fx_video, before the System Mode reaches the machine: a chip of the other line format gives way to the format's default chip (K1 D17).
void kw_follow_mode(int sys);
// A palette of 16 colours, 8 bits a component (a .vpl): into the running chip's palette, stored in the settings or for this run only. 0, or 1 and why.
int kw_palette_put(const uint8_t rgb[16][3], bool store, char *msg, int msglen);
// The command interface's palette (UciHooks palette, ../uci/trxuci_api.h): what 0 reads, 1 sets all, 2 sets colour idx from rgb[0], 3 resets.
void kw_uci_palette(int what, uint8_t idx, uint8_t (*rgb)[3]);

#endif
