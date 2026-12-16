// The trx64u base library (U18 D5): its entry, its record, its core hooks and what its files share (trx64u_lib.h). The record is one list of operations and
// one of state values (LibRecord takes one of each): those of trx64u_ops.cc, of u64cfg.cc and of c64core.cc (the C64 descriptor's code), which registered
// themselves as three contributors ("trx64u", "u64cfg", "c64") in the core application, and those of kwcfg.cc (Kawari's settings, K1.6). A library has no
// contributor name of its own to give: the loader registers everything under the library's name, "trx64u".
#include "trx64u_lib.h"
#include "libfmt.h"
#include "core_hooks.h"
#include "trx64u_ops.h"
#include "u64cfg.h"
#include "kwcfg.h"
#include "c64core.h"
#include "libslot.h"
#include "libslots.h"
#include <string.h>

const LibApi *g_api;

void lib_logf(const char *fmt, ...)
{
    char line[200];
    va_list ap;
    va_start(ap, fmt);
    vsnprintf(line, sizeof(line), fmt, ap);
    va_end(ap);
    size_t n = strlen(line);
    if (n && line[n - 1] == '\n') {
        line[n - 1] = 0;
    }
    if (g_api->sys) {
        g_api->sys->log(line);
    }
}

// api->sys->sleep_ms rounds a short wait down to one tick (TRX64U-MultiCore 3b8e2955 coreapp/src/libboard.cc BoardLibHost::delay_ms: below 5 ms it is
// vTaskDelay(1)), and the SID chips' handshakes need their milliseconds: the wait goes on until the clock has moved past ms.
void wait_ms(uint32_t ms)
{
    uint32_t t0 = g_api->sys->ms();
    g_api->sys->sleep_ms(ms);
    while (g_api->sys->ms() - t0 <= ms) {
        g_api->sys->sleep_ms(1);
    }
}

uint8_t *xfer_alloc(uint32_t *cap)
{
    static const uint32_t sizes[2] = { 0x10000, 0x1000 };
    for (int i = 0; i < 2; i++) {
        uint8_t *p = (uint8_t *)g_api->mem->malloc(sizes[i]);
        if (p) {
            *cap = sizes[i];
            return p;
        }
    }
    *cap = 0;
    return 0;
}

int op_call(const char *name, const OpIn *in, int nin, char *msg, int msglen)
{
    OpResult r;
    r.msg[0] = 0;
    int rc = g_api->ops->call(name, in, nin, &r);
    if (msg && msglen > 0) {
        snprintf(msg, msglen, "%s", r.msg);
    }
    return rc;
}

// ---- the exports of the shared libraries -----------------------------------------------------------------------------------------------------------
// The slots of the app's link (libslot.h, libslots.h; base 4.0, MultiCore T239.3 D31, D58): the TOML B's [[library]] trx64u needs the libraries that
// export them, so each slot is there when this file compiles, and its table function answers null on a core without the table. Every export at major 1.
static const unsigned g_x[X_N] = { LIBSLOT_c64cart, LIBSLOT_cbm1541, LIBSLOT_uci, LIBSLOT_tempdisk, LIBSLOT_cbmprg };
static_assert(LIBSLOT_c64cart_MAJOR == 1 && LIBSLOT_cbm1541_MAJOR == 1 && LIBSLOT_uci_MAJOR == 1 && LIBSLOT_tempdisk_MAJOR == 1 &&
                  LIBSLOT_cbmprg_MAJOR == 1,
              "x_table reads every export at major 1");

const void *x_table(int which, uint32_t off)
{
    if (which < 0 || which >= X_N) {
        return 0;
    }
    uint32_t size = 0;
    const char *t = (const char *)lib_slot(g_x[which], &size);
    if (!t || size < off + sizeof(void *)) {
        return 0;
    }
    return *(void *const *)(t + off) ? t : 0;
}

// ---- the core hooks (core_hooks.h, the export "corehooks") ----------------------------------------------------------------------------------------
// start: the command interface with this machine's side (uci.start, which does nothing when the bitstream lacks it).
static int hook_start(char *msg, int msglen)
{
    const UciApi *u = X_GET(X_UCI, UciApi, start);
    if (u) {
        u->start(trx64u_uci_hooks());
    }
    (void)msg;
    (void)msglen;
    return 0;
}

// init, release, cold_start, media_flush, media_pending and the mount slots: the C64 descriptor's (c64core.cc, from MultiCore's c64.cc, whose
// descriptor had no warm_reset and no cold_start; cold_start is trx64uk's, K1 D26: F8 "Restart core" a cold boot, Kawari restarted from the settings
// and drive A reset). warm_reset stays null (a warm reset is a cold one). menu_closed and menu_video are null (core_hooks.h allows it: the base resumes the machine itself, and menu_video
// served only the Timewarp page, which trx64uk does not have, K1 D7). base_setting_changed is null: the core follows none of the base's settings. It names no "kbd_joystick" cap, so the base
// has no "Joystick Input" for it, and the bitstream has no paddle swap register (designs/c64_kawari/ultimate_sys.vhd decodes no 0x1A in the C64 I/O page).
static const CoreHooks core_hooks = { sizeof(CoreHooks), c64_hook_init, c64_hook_release, 0, c64_hook_cold_start, c64_hook_media_flush,
                                      c64_hook_media_pending, hook_start,
                                      0, 0, c64_hook_slot_spec, c64_hook_slot_mount, c64_hook_slot_eject, 0 };

// The library's named exports (LibRecord::export_list); the TOML B's `exports` of [[library]] trx64u lists the same names and majors, and the base
// refuses the start when trx64u_register does not return each of them.
static const LibExportDecl exports[] = {
    { "corehooks", 1, &core_hooks, sizeof(core_hooks) },
};

// ---- the record -----------------------------------------------------------------------------------------------------------------------------------
static const ArgSpec value_arg[] = { ARG_INT("value", -2000, 2000) };
static const ArgSpec name_arg[] = { ARG_STRING("name", 63) };
static const ArgSpec file_name_arg[] = { ARG_PATH("name") };
static const ArgSpec path_arg[] = { ARG_PATH("path") };
static const ArgSpec save_mp3_args[] = { ARG_INT("drive", 0, 3), ARG_STRING("name", 63) };
static const ArgSpec load_mp3_args[] = { ARG_PATH("path"), ARG_INT("drive", 0, 3) };
static const ArgSpec run_disk_args[] = { ARG_SLOT("slot"), ARG_PATH("path") };
static const ArgSpec dma_prg_args[] = { ARG_PATH("path"), ARG_INT("mode", 0, 2) };
static const ArgSpec dma_mount_args[] = { ARG_PATH("path"), ARG_INT("run", 0, 1) };
static const ArgSpec dma_reu_args[] = { ARG_INT("offset", 0, 0xFFFFFF), ARG_BLOB("data") };
static const ArgSpec rom_arg[] = { ARG_BLOB("data") };
static const ArgSpec freeze_arg[] = { ARG_INT("value", 0, 1) };
static const ArgSpec load_args[] = { ARG_PATH("path"), ARG_INT("start", 0, 0xFFFF) };
static const ArgSpec t64_args[] = { ARG_PATH("path"), ARG_INT("index", 0, 255) };
static const ArgSpec rom_set_args[] = { ARG_PATH("path"), ARG_INT("which", 0, 2) };
static const ArgSpec text_arg[] = { ARG_STRING("text", 63) };
static const ArgSpec dma_write_args[] = { ARG_INT("address", 0, 0xFFFF), ARG_BLOB("data") };
static const ArgSpec mem_read_args[] = { ARG_INT("address", 0, 0xFFFF), ARG_INT("length", 1, OP_DATA_MAX) };
static const ArgSpec mem_write_args[] = { ARG_INT("address", 0, 0xFFFF), ARG_STRING("data", 254) };
static const char *const kw_chip_labels[] = { "running", "6567R8", "6569R3", "6567R56A", "6569R1" };
static const ArgSpec kw_factory_args[] = { ARG_ENUM("chip", kw_chip_labels, 5) };

static const LibOpDecl ops[] = {
    // trx64u_ops.cc
    { "dma.prg", dma_prg_args, 2, op_dma_prg },
    { "dma.mount", dma_mount_args, 2, op_dma_mount },
    { "dma.crt", path_arg, 1, op_dma_crt },
    { "dma.reu", dma_reu_args, 2, op_dma_reu },
    { "dma.power_off", 0, 0, op_dma_power_off },
    { "ui.fx", value_arg, 1, fx_ui },
    { "c64.fx_io", value_arg, 1, fx_io },
    { "c64.fx_roms", value_arg, 1, fx_roms },
    { "u64.fx_power", value_arg, 1, fx_power },
    { "drive.fx_misc", value_arg, 1, fx_drive_misc },
    { "reu.load", path_arg, 1, op_reu_load },
    { "reu.preload", path_arg, 1, op_reu_preload },
    { "drive.insert_blank", 0, 0, op_insert_blank },
    { "drive.swap", 0, 0, op_swap },
    { "machine.after_roms", 0, 0, op_after_roms },
    { "drive.set_rom_store", path_arg, 1, op_set_rom_store },
    { "drive.set_rom_store1581", path_arg, 1, op_set_rom_store1581 },
    { "c64.set_jiffy_kernal", path_arg, 1, op_set_jiffy_kernal },      // K11
    { "drive.set_jiffy_rom", path_arg, 1, op_set_jiffy_rom },
    { "drive.set_jiffy_rom1581", path_arg, 1, op_set_jiffy_rom1581 },
    { "c64.fx_romset", value_arg, 1, fx_romset },
    { "c64.fx_jiffy_file", value_arg, 1, fx_jiffy_file },
    { "drive.unlink", 0, 0, op_unlink },
    { "c64.load_kernal", path_arg, 1, op_load_kernal },
    { "drive.run_disk", run_disk_args, 2, op_run_disk },
    { "machine.save_mp3", save_mp3_args, 2, op_save_mp3 },
    { "reu.load_mp3", load_mp3_args, 2, op_load_mp3 },
    { "machine.pause_toggle", 0, 0, op_pause_toggle },
    { "machine.clear_reboot", 0, 0, op_clear_reboot },
    { "machine.save_ram", name_arg, 1, op_save_ram },
    { "machine.save_reu", name_arg, 1, op_save_reu },
    { "machine.save_cart", name_arg, 1, op_save_cart },
    // u64cfg.cc
    { "u64.fx_video", value_arg, 1, fx_video },
    { "u64.fx_audio", value_arg, 1, fx_audio },
    { "u64.fx_sid", value_arg, 1, fx_sid },
    { "u64.fx_fsid", value_arg, 1, fx_fsid },
    { "u64.fx_chip", value_arg, 1, fx_chip },
    { "u64.arm_read1", 0, 0, fx_arm_read1 },
    { "u64.arm_read2", 0, 0, fx_arm_read2 },
    { "u64.fx_fsid_q10", value_arg, 1, fx_fsid_q10 },
    { "u64.fx_fsid_q11", value_arg, 1, fx_fsid_q11 },
    { "u64.fx_fsid_q20", value_arg, 1, fx_fsid_q20 },
    { "u64.fx_fsid_q21", value_arg, 1, fx_fsid_q21 },
    { "u64.fx_misc", value_arg, 1, fx_misc },
    { "u64.apply_palette", file_name_arg, 1, op_palette_apply },
    { "u64.set_palette", file_name_arg, 1, op_palette_default },
    { "u64.power_off", 0, 0, op_power_off },
    { "u64.power_cycle", 0, 0, op_power_cycle },
    { "machine.power_off", 0, 0, op_power_off },                // U24 T3: the base's machine:poweroff names it
    // kwcfg.cc: Kawari's settings (K1.6), the applies of menu.toml's Kawari keys and the page's two actions
    { "kawari.fx_chip", value_arg, 1, kw_fx_chip },
    { "kawari.fx_flags", value_arg, 1, kw_fx_flags },
    { "kawari.fx_bank", value_arg, 1, kw_fx_bank },
    { "kawari.fx_select", value_arg, 1, kw_fx_select },
    { "kawari.fx_edit", value_arg, 1, kw_fx_edit },
    { "kawari.reload", 0, 0, kw_op_reload },
    { "kawari.factory", kw_factory_args, 1, kw_op_factory },
    // c64core.cc: what desc.toml names (put_op, service_op, type_op, run_op), the program and cartridge runs of the menu, the base's "Run with App" (MultiCore
    // PRG_APP_OP), the Library's T64 list (menuvlist.cc), the DMA service (dmasvc.cc) and the machine's memory (MultiCore memops.h)
    { "machine.read_mem", mem_read_args, 2, c64_mem_read },
    { "machine.write_mem", mem_write_args, 2, c64_mem_write },
    { "c64.put_basic", rom_arg, 1, c64_put_basic },
    { "c64.put_kernal", rom_arg, 1, c64_put_kernal },
    { "c64.put_char", rom_arg, 1, c64_put_char },
    { "c64.set_freeze_mode", freeze_arg, 1, c64_freeze_mode },
    { "prg.run", path_arg, 1, c64_run },
    { "files.run_with_app", path_arg, 1, c64_run_with_app },
    { "prg.load", load_args, 2, c64_load },
    { "c64.run_crt", path_arg, 1, c64_run_crt },
    { "crt.run", path_arg, 1, c64_run_crt },                    // U24 T3: the base's runners:run_crt names the generic name
    { "prg.load_reset", path_arg, 1, c64_load_reset },          // U24 T3: the base's runners:load_prg
    { "c64.dma_prg", path_arg, 1, c64_dma },
    { "dma.write", dma_write_args, 2, c64_dma_write },
    { "dma.kernal", rom_arg, 1, c64_put_kernal },
    { "c64.run_t64", t64_args, 2, c64_run_t64 },
    { "c64.dma_t64", t64_args, 2, c64_dma_t64 },
    { "c64.set_rom", rom_set_args, 2, c64_set_rom },
    { "c64.remove_cart", 0, 0, c64_remove_cart },
    { "c64.service", 0, 0, c64_service },
    { "c64.type_script", text_arg, 1, c64_type },
};

static const LibStateDecl states[] = {
    // trx64u_ops.cc
    { "reu.mp3.a", state_mp3_a },
    { "reu.mp3.b", state_mp3_b },
    { "reu.mp3.c", state_mp3_c },
    { "reu.mp3.d", state_mp3_d },
    { "reu.nomp3.a", state_nomp3_a },
    { "reu.nomp3.b", state_nomp3_b },
    { "reu.nomp3.c", state_nomp3_c },
    { "reu.nomp3.d", state_nomp3_d },
    { "reu.on", state_reu_on },
    { "c64.port_taken", state_port_taken },
    { "c64.cartridge", state_cartridge },
    { "c64.cartridge_path", state_cartridge_path },
    { "c64.roms_kernal", state_roms_kernal },
    { "c64.roms_basic", state_roms_basic },
    { "c64.roms_char", state_roms_char },
    { "drive.roms_1541", state_roms_1541 },
    { "drive.roms_1581", state_roms_1581 },
    { "c64.roms_jiffy", state_roms_jiffy_kernal },                     // K11
    { "drive.roms_jiffy1541", state_roms_jiffy1541 },
    { "drive.roms_jiffy1581", state_roms_jiffy1581 },
    { "c64.jiffy", state_jiffy },
    { "c64.jiffy_std", state_jiffy_std },
    { "machine.pause_label", state_pause_label },
    { "machine.state", state_machine },
    { "machine.suggest.ram", state_suggest_ram },
    { "machine.suggest.reu", state_suggest_reu },
    { "machine.suggest.cart", state_suggest_cart },
    // u64cfg.cc
    { "u64.sid1_type", state_sid1 },
    { "u64.sid2_type", state_sid2 },
    { "u64.s1_swin", state_s1_swin },
    { "u64.s2_swin", state_s2_swin },
    { "u64.s1_arm", state_s1_arm },
    { "u64.s2_arm", state_s2_arm },
    { "u64.s1_pd", state_s1_pd },
    { "u64.s2_pd", state_s2_pd },
    { "u64.s1_kick", state_s1_kick },
    { "u64.s2_kick", state_s2_kick },
    { "u64.s1_noarm", state_s1_noarm },
    { "u64.s2_noarm", state_s2_noarm },
    { "u64.s1_armver", state_s1_armver },
    { "u64.s2_armver", state_s2_armver },
    { "u64.fsid1_uid", state_fsid1_uid },
    { "u64.fsid2_uid", state_fsid2_uid },
    { "u64.fsid1_rev", state_fsid1_rev },
    { "u64.fsid2_rev", state_fsid2_rev },
    { "u64.fsid1_none", state_fsid1_none },
    { "u64.fsid2_none", state_fsid2_none },
    { "u64.fsid1_new", state_fsid1_new },
    { "u64.fsid2_new", state_fsid2_new },
    { "u64.sid_map0", state_sid_map0 },
    { "u64.sid_map1", state_sid_map1 },
    { "u64.sid_map2", state_sid_map2 },
    { "u64.sid_map3", state_sid_map3 },
    // kwcfg.cc
    { "kawari.chip", kw_state_chip },
    { "kawari.dirty", kw_state_dirty },
    // c64core.cc
    { "c64.program", c64_prg_name },
    { "c64.pending", c64_prg_pending },
    { "c64.program_path", c64_prg_path },
};

// The library's entry: the TOML B's [[library]] trx64u names it (`register`), and the base calls it at the start, after the libraries it needs (base 4.0,
// MultiCore T239.3 D58: the library is linked into the app). The groups every handler uses (sys, mem, ops, fs) have to be there; the other groups and the
// exports are read at each use. The core hooks are the export "corehooks", major 1.
extern "C" int trx64u_register(const LibApi *api, LibRecord *out)
{
    if (api->abi_major != U2A_ABI_MAJOR || !api->sys || !api->mem || !api->ops || !api->fs) {
        return 1;
    }
    g_api = api;
    out->ops = ops;
    out->nops = (int)(sizeof(ops) / sizeof(ops[0]));
    out->states = states;
    out->nstates = (int)(sizeof(states) / sizeof(states[0]));
    out->export_list = exports;
    out->nexport_list = (int)(sizeof(exports) / sizeof(exports[0]));
    return 0;
}
