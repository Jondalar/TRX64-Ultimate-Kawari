// Kawari's settings (K1.6; docs/specs/K1-kawari-core.md §4 K1.6; K1 D13, D14, D17, D21). Kawari (built with HAVE_EEPROM) reads its settings from an
// EEPROM at each restart and writes a register into it when a program sets the register with the persist flag (its utility's "save"). The EEPROM is a
// 1 KiB image in the gateware (cores/icepi/kw_eeprom.v), reached through the TOML A block kawari_eeprom: the image, STATUS (DIRTY, BUSY, LIVE, CHIP),
// WCOUNT, LIVE_LO/LIVE_HI (the live path: a range of the running chip's registers goes from the image into Kawari, no C64 bus cycle) and CTRL (clear
// DIRTY, RELOAD: Kawari restarts and reads the image; the C64 stands meanwhile and keeps its state). What this file does with it:
//   - the settings hold the image (D13): "Kawari Chip", "Kawari Display Flags" and "... 2", and per chip model six texts of hex numbers, the bank of
//     that chip (empty: the factory settings of Kawari's utility, kw_factory.h). The core starts with the image written from them and Kawari restarted
//     (kw_init_hook), and so does F8 "Restart core", a cold boot (D26: kw_cold_start); what Kawari writes into the image comes back into them once its
//     writes stop (kw_service, kw_sync).
//   - the core menu's page Kawari (D14, menu.toml): the chip, the colour the rows show, and its red, green, blue, luma, phase and amplitude, then the
//     black level and the burst amplitude, all of the running chip. A row the person changes goes into the settings, the image and at once into Kawari
//     (the live path); the rows themselves are stored too, as the values they show (rows_show), so that every run of all settings (the start, Load
//     settings, Discard) finds them in step and nothing but a change of the person is taken as an edit.
//   - the chip's bit 0 is the line format (D17): a chip of the other format than System Mode moves System Mode to the mode with the same colour encoding
//     (PAL <-> PAL-60, NTSC <-> NTSC-50); a System Mode of the other format gives the chip the format's default (6569R3, 6567R8). CTRL+P / CTRL+N at power
//     on choose System Mode for this start only, and the chip follows for this start only. The 6567R56A's 64 x 262 needs nothing here: the host takes
//     its raster from the chip Kawari runs (K1.8: top.v r56_sys, the scaler's, HDMI's and the A/V port's third raster).
//   - the display flags (D14, K1.8): Kawari keeps them in its registers and the host's outputs follow them (raster lines on HDMI, the white line,
//     NTSC-50 and lumacode on the A/V port); a change of the keys reaches the image and restarts Kawari, which reads them again.
//   - the freeze text's and the still's palette is the running chip's palette (D21; u64cfg_show_palette): 6 bits to 8 as c << 2 | c >> 4.
// Every handler runs with the core lock (an operation, a hook, the service poll).
#include "kwcfg.h"
#include "trx64u_lib.h"
#include "u64cfg.h"
#include "kw_factory.h"
#include <string.h>

// ---- the image: byte n = EEPROM address n = {bank 2, register 8}; the bank is the chip model for registers 0x20 and up, 0 below (kw_eeprom.v) ----
enum { NCHIP = 4, IMG = 1024, BANK = 256 };
enum { R_FLAGS = 0x04, R_FLAGS2 = 0x06, R_CHIP = 0x1F, R_RGB = 0x40, R_BLACK = 0x80, R_BURST = 0x81, R_LUMA = 0xA0, R_PHASE = 0xB0, R_AMP = 0xC0, R_END = 0xD0 };
static const char *const chip_names[NCHIP] = { "6567R8", "6569R3", "6567R56A", "6569R1" };   // Kawari's chip models 0-3 (common.vh CHIP*): bit 0 = PAL

#define KEY_SYS "System Mode"
#define KEY_CHIP "Kawari Chip"
#define KEY_FLAGS "Kawari Display Flags"
#define KEY_FLAGS2 "Kawari Display Flags 2"
#define KEY_SEL "Kawari Colour"
enum { QUIET_MS = 500 };                       // Kawari writes a byte each 4.2 ms (registers_eeprom.vi: a pass of 256 per write); its writes have stopped after this

static bool chip_pal(int c) { return (c & 1) != 0; }
static bool mode_50(int sys) { return sys == 0 || sys == 3; }        // System Mode (menu.toml sysmodes): 0 PAL, 1 NTSC, 2 PAL-60, 3 NTSC-50
static int chip_for_mode(int sys) { return mode_50(sys) ? 1 : 0; }   // the format's default chip: 6569R3, 6567R8

// The settings of one chip model (its bank): what Kawari's utility shows and saves for it.
struct Bank {
    uint8_t rgb[16][3];                         // 0-63
    uint8_t luma[16];                           // 0-63
    uint8_t phase[16];                          // 0-255
    uint8_t amp[16];                            // 0-15
    uint8_t black, burst;                       // 0-63, 0-15
};

// The setting a register of a bank holds, and its mask (its values are 0 .. mask); null: the register is none of the 98 (the fourth byte of a colour,
// the co-processor's, the hires cursor's and the extended palettes' registers keep kw_factory.h's bytes: Kawari's reset values; Kawari never writes them
// into its EEPROM: registers_ram.vi's write_ram calls persist_eeprom for none of them, K1.8). The same set as the live path's (kw_eeprom.v live_reg).
static uint8_t *reg_field(Bank &k, int r, uint8_t *mask)
{
    if (r >= R_RGB && r < R_BLACK && (r & 3) != 3) {
        *mask = 63;
        return &k.rgb[(r - R_RGB) >> 2][r & 3];
    }
    if (r == R_BLACK || r == R_BURST) {
        *mask = r == R_BLACK ? 63 : 15;
        return r == R_BLACK ? &k.black : &k.burst;
    }
    if (r >= R_LUMA && r < R_END) {
        *mask = r < R_PHASE ? 63 : r < R_AMP ? 255 : 15;
        return r < R_PHASE ? &k.luma[r - R_LUMA] : r < R_AMP ? &k.phase[r - R_PHASE] : &k.amp[r - R_AMP];
    }
    return 0;
}

static void bank_get(const uint8_t *b, Bank &k)
{
    for (int r = R_RGB; r < R_END; r++) {
        uint8_t m;
        uint8_t *f = reg_field(k, r, &m);
        if (f) {
            *f = b[r] & m;
        }
    }
}

static void bank_put(uint8_t *b, const Bank &k)
{
    Bank &w = const_cast<Bank &>(k);
    for (int r = R_RGB; r < R_END; r++) {
        uint8_t m;
        const uint8_t *f = reg_field(w, r, &m);
        if (f) {
            b[r] = *f;
        }
    }
}

static void factory(int c, Bank &k)
{
    bank_get(kw_factory_image + BANK * c, k);
}

// ---- the texts: per chip six keys "Kawari <chip> <part>", each a row of hex numbers separated by blanks -------------------------------------------
// The base holds at most 340 settings and a .cfg of 16 KB (its settings.h SETTINGS_MAX, settings.cc), so 392 bytes of four banks are no keys of a byte
// each; a text that settings.set writes takes up to 63 characters. Colours "RRGGBB" (6 bits each) eight to a key, lumas and phases two digits each,
// amplitudes one, "Levels" the black level (two) and the burst amplitude (one). The empty text: the factory settings.
enum { P_COL0, P_COL8, P_LUMA, P_PHASE, P_AMP, P_LEVELS, NPART };
static const char *const part_names[NPART] = { "Colours 0-7", "Colours 8-15", "Lumas", "Phases", "Amplitudes", "Levels" };
enum { TEXT_MAX = 64, FIELDS_MAX = 24 };

struct Field {
    uint8_t *v;
    uint8_t digits, max;
};

// The fields of part p of bank k in the order of its text; *per: the fields of one word.
static int part_fields(Bank &k, int p, Field *f, int *per)
{
    int n = 0;
    *per = 1;
    switch (p) {
    case P_COL0:
    case P_COL8:
        *per = 3;
        for (int i = 0; i < 8; i++) {
            for (int j = 0; j < 3; j++) {
                f[n++] = { &k.rgb[(p == P_COL8 ? 8 : 0) + i][j], 2, 63 };
            }
        }
        break;
    case P_LUMA:
    case P_PHASE:
    case P_AMP:
        for (int i = 0; i < 16; i++) {
            f[n++] = p == P_LUMA ? Field{ &k.luma[i], 2, 63 } : p == P_PHASE ? Field{ &k.phase[i], 2, 255 } : Field{ &k.amp[i], 1, 15 };
        }
        break;
    default:
        f[n++] = { &k.black, 2, 63 };
        f[n++] = { &k.burst, 1, 15 };
        break;
    }
    return n;
}

static void part_text(const Bank &k, int p, char *t, int n)
{
    Field f[FIELDS_MAX];
    int per;
    int nf = part_fields(const_cast<Bank &>(k), p, f, &per);
    int w = 0;
    t[0] = 0;
    for (int i = 0; i < nf && w < n; i++) {
        if (i && i % per == 0) {
            w += snprintf(t + w, n - w, " ");
        }
        if (w < n) {
            w += snprintf(t + w, n - w, f[i].digits == 1 ? "%X" : "%02X", *f[i].v);
        }
    }
}

static int hexval(char ch)
{
    return ch >= '0' && ch <= '9' ? ch - '0' : ch >= 'a' && ch <= 'f' ? ch - 'a' + 10 : ch >= 'A' && ch <= 'F' ? ch - 'A' + 10 : -1;
}

// Part p of bank k from a text: false (k unchanged) for a word of another length, a digit that is no hex digit, a value above the field's, too few or
// too many words.
static bool part_parse(Bank &k, int p, const char *t)
{
    Bank tmp = k;
    Field f[FIELDS_MAX];
    int per;
    int nf = part_fields(tmp, p, f, &per);
    const char *s = t;
    for (int i = 0; i < nf;) {
        while (*s == ' ' || *s == '\t') {
            s++;
        }
        for (int j = 0; j < per; j++, i++) {
            unsigned v = 0;
            for (int d = 0; d < f[i].digits; d++, s++) {
                int h = hexval(*s);
                if (h < 0) {
                    return false;
                }
                v = v * 16 + (unsigned)h;
            }
            if (v > f[i].max) {
                return false;
            }
            *f[i].v = (uint8_t)v;
        }
        if (*s && *s != ' ' && *s != '\t') {
            return false;
        }
    }
    while (*s == ' ' || *s == '\t') {
        s++;
    }
    if (*s) {
        return false;
    }
    k = tmp;
    return true;
}

static bool part_same(const Bank &a, const Bank &b, int p)
{
    char x[TEXT_MAX], y[TEXT_MAX];
    part_text(a, p, x, sizeof(x));
    part_text(b, p, y, sizeof(y));
    return !strcmp(x, y);
}

static void part_key(int c, int p, char *k, int n)
{
    snprintf(k, n, "Kawari %s %s", chip_names[c], part_names[p]);
}

// ---- the state -------------------------------------------------------------------------------------------------------------------------------------
static Bank g_cfg[NCHIP];                       // the banks as the settings hold them
static uint8_t g_flags, g_flags2;               // DISPLAY_FLAGS, DISPLAY_FLAGS2 as the settings hold them
static int g_chip = 1;                          // the chip of the image (byte 0x1F) as this file put it: the one Kawari runs once BUSY is over
static uint8_t g_img[IMG];                      // the image as this file knows it: its own writes and what kw_sync read of Kawari's
static bool g_ready;                            // kw_start ran: the image is the settings'
static uint32_t g_gen;                          // the settings' generation the state above belongs to
static bool g_storing;                          // this file writes a setting: its apply operation has nothing to do
static int g_sel;                               // the colour the page's rows show
static uint8_t g_status;                        // STATUS at the last pass of the service poll
static bool g_status_ok;
static bool g_wait_reload;                      // a RELOAD whose end the poll has not seen yet
static bool g_dirty_seen;                       // DIRTY: Kawari's writes are being counted out
static uint8_t g_wcount;
static uint32_t g_quiet_ms;
static uint8_t g_bad[NCHIP];                    // the parts whose text did not read, told once each
static int g_mode = -1;                         // the System Mode the chip was last put in step with (kw_follow_mode acts on a new one only: u64.fx_video
                                                // is the operation of other rows too, and a chip stored for the next reset must stay)

enum { E_RED, E_GREEN, E_BLUE, E_LUMA, E_PHASE, E_AMP, E_BLACK, E_BURST, E_N };
static const char *const row_keys[E_N] = { "Kawari Red", "Kawari Green", "Kawari Blue", "Kawari Luma", "Kawari Phase", "Kawari Amplitude",
                                           "Kawari Black Level", "Kawari Burst Amplitude" };
static int g_shown[E_N];                        // what each row of the page shows (and holds)

// The register of a bank that row e of colour sel is.
static int row_reg(int sel, int e)
{
    switch (e) {
    case E_RED:
    case E_GREEN:
    case E_BLUE:
        return R_RGB + 4 * sel + (e - E_RED);
    case E_LUMA:
        return R_LUMA + sel;
    case E_PHASE:
        return R_PHASE + sel;
    case E_AMP:
        return R_AMP + sel;
    case E_BLACK:
        return R_BLACK;
    default:
        return R_BURST;
    }
}

static int clampi(int v, int lo, int hi) { return v < lo ? lo : v > hi ? hi : v; }
static int chip_setting(void) { return clampi(setting_ix(KEY_CHIP, 1), 0, NCHIP - 1); }
static const char *mode_name(int sys)
{
    const char *n = setting_label(KEY_SYS, sys);
    return n ? n : "?";
}

// ---- the settings into this file's state, and back -----------------------------------------------------------------------------------------------
static void read_banks(Bank cfg[NCHIP])
{
    for (int c = 0; c < NCHIP; c++) {
        factory(c, cfg[c]);
        for (int p = 0; p < NPART; p++) {
            char key[48];
            part_key(c, p, key, sizeof(key));
            const char *t = setting_text(key);
            if (*t && !part_parse(cfg[c], p, t)) {
                if (!(g_bad[c] & (1 << p))) {
                    g_bad[c] |= (uint8_t)(1 << p);
                    lib_logf("[kawari] \"%s\" does not read (%s); the factory settings are used", key, t);
                }
            } else {
                g_bad[c] &= (uint8_t) ~(1 << p);
            }
        }
    }
}

static void read_flags(void)
{
    g_flags = (uint8_t)setting_ix(KEY_FLAGS, kw_factory_image[R_FLAGS]);
    g_flags2 = (uint8_t)setting_ix(KEY_FLAGS2, kw_factory_image[R_FLAGS2]);
}

// The texts of chip c's bank that differ from what the settings hold, through settings.set (the .cfg at once with Auto Save Config). A part equal to the
// factory's is the empty text.
static void store_bank(int c)
{
    Bank f;
    factory(c, f);
    for (int p = 0; p < NPART; p++) {
        char key[48], t[TEXT_MAX];
        part_key(c, p, key, sizeof(key));
        if (part_same(g_cfg[c], f, p)) {
            t[0] = 0;
        } else {
            part_text(g_cfg[c], p, t, sizeof(t));
        }
        if (!strcmp(setting_text(key), t)) {
            continue;
        }
        OpIn in[2] = { in_str("key", key), in_str("value", t) };
        char msg[OP_MSG_MAX];
        g_storing = true;
        int rc = op_call("settings.set", in, 2, msg, sizeof(msg));
        g_storing = false;
        if (rc != OPE_OK) {
            lib_logf("[kawari] \"%s\" not stored: %s", key, msg);
        }
    }
}

// ---- the image ---------------------------------------------------------------------------------------------------------------------------------
static bool img_byte(int a, uint8_t v)
{
    if (g_img[a] == v) {
        return false;
    }
    HW_WR_I(kawari_eeprom_image, a, v);
    g_img[a] = v;
    return true;
}

// The live path: registers lo .. hi of the running chip's bank go from the image into Kawari (kw_eeprom.v: the settings among them, one per PHI2 cycle,
// after the machine pause when it stands).
static void push(int lo, int hi)
{
    HW_WR(kawari_eeprom_live_lo, (uint8_t)lo);
    HW_WR(kawari_eeprom_live_hi, (uint8_t)hi);
}

// Kawari restarts and reads the image (c64_core.v: as at a new System Mode; the C64 stands while Kawari is in reset and keeps its state).
static void reload(bool clear_dirty)
{
    HW_WR(kawari_eeprom_ctrl, DRV_kawari_eeprom_ctrl_reload_MASK | (clear_dirty ? DRV_kawari_eeprom_ctrl_dirty_clr_MASK : 0));
    g_wait_reload = true;
}

// Every byte of the image from the settings' state.
static void img_all(void)
{
    uint8_t m[IMG];
    memcpy(m, kw_factory_image, IMG);
    m[R_FLAGS] = g_flags;
    m[R_FLAGS2] = g_flags2;
    m[R_CHIP] = (uint8_t)g_chip;
    for (int c = 0; c < NCHIP; c++) {
        bank_put(m + BANK * c, g_cfg[c]);
    }
    for (int a = 0; a < IMG; a++) {
        HW_WR_I(kawari_eeprom_image, a, m[a]);
    }
    memcpy(g_img, m, IMG);
}

// Chip c's bank as the settings hold it; the registers of the running chip's that changed go into Kawari at once.
static void img_bank(int c)
{
    uint8_t b[BANK];
    memcpy(b, g_img + BANK * c, BANK);
    bank_put(b, g_cfg[c]);
    int lo = BANK, hi = -1;
    for (int r = R_RGB; r < R_END; r++) {
        if (img_byte(BANK * c + r, b[r])) {
            lo = r < lo ? r : lo;
            hi = r;
        }
    }
    if (c == g_chip && hi >= 0) {
        push(lo, hi);
    }
}

// ---- what the person sees ------------------------------------------------------------------------------------------------------------------------
// D21: the freeze text's and the still's colours are the running chip's palette as the image holds it (a palette set for this run only included).
static void show_palette(void)
{
    uint8_t rgb[16][3];
    const uint8_t *b = g_img + BANK * g_chip + R_RGB;
    for (int i = 0; i < 16; i++) {
        for (int j = 0; j < 3; j++) {
            uint8_t v = b[4 * i + j] & 63;
            rgb[i][j] = (uint8_t)(v << 2 | v >> 4);
        }
    }
    u64cfg_show_palette(rgb);
}

// The page's rows: the running chip's values of the colour "Kawari Colour" names, stored where they differ (settings.set: no apply).
static void rows_show(void)
{
    g_sel = clampi(setting_ix(KEY_SEL, 0), 0, 15);
    for (int e = 0; e < E_N; e++) {
        uint8_t m;
        int v = *reg_field(g_cfg[g_chip], row_reg(g_sel, e), &m);
        if (setting_ix(row_keys[e], -1) != v) {
            setting_set(row_keys[e], v);
        }
        g_shown[e] = v;
    }
}

// ---- the chip (D17) ------------------------------------------------------------------------------------------------------------------------------
// Chip c into the image, Kawari restarted with it; the rows and the palette are c's.
static void chip_image(int c)
{
    g_chip = c;
    img_byte(R_CHIP, (uint8_t)c);
    reload(false);
    lib_logf("[kawari] chip %s", chip_names[c]);
    rows_show();
    show_palette();
}

// Chip c with System Mode in step: the chip into the image first (a new mode restarts Kawari, which reads it then), then a mode of the other line format
// moves to the one with the same colour encoding, stored and applied (u64.fx_video).
static void chip_take(int c)
{
    int sys = setting_ix(KEY_SYS, 0);
    if (c != g_chip) {
        chip_image(c);
    }
    if (chip_pal(c) != mode_50(sys)) {
        g_mode = sys ^ 2;
        setting_set(KEY_SYS, sys ^ 2);
        lib_logf("[kawari] chip %s: System Mode %s", chip_names[c], mode_name(sys ^ 2));
        setting_apply(KEY_SYS);
    }
}

// ---- the start, and the settings changed under this file -------------------------------------------------------------------------------------------
static void kw_resync(void);

// The image from the settings, every byte, and Kawari restarted with it. The chip and System Mode in step: a chip the .cfg holds wins (what Kawari's
// utility saved takes effect now, as on the board at the next power-on), System Mode moving to the mode of the same colour encoding; a chip that is the
// default gives way to System Mode, and so does every chip when CTRL+P / CTRL+N chose the mode (then for this start only).
static void kw_start(void)
{
    if (!g_api->io || !settings_ready()) {
        return;
    }
    g_gen = settings_generation();
    read_banks(g_cfg);
    read_flags();
    int c = chip_setting(), sys = setting_ix(KEY_SYS, 0);
    bool move_sys = false;
    if (chip_pal(c) != mode_50(sys)) {
        if (u64cfg_power_on_mode() == sys) {
            c = chip_for_mode(sys);
            setting_override(KEY_CHIP, c);
        } else if (setting_layer(KEY_CHIP) != 2) {
            c = chip_for_mode(sys);
            setting_set(KEY_CHIP, c);
        } else {
            move_sys = true;
        }
    }
    g_chip = c;
    g_mode = move_sys ? sys ^ 2 : sys;
    img_all();
    reload(true);
    g_ready = true;
    lib_logf("[kawari] the image is the settings' (chip %s); Kawari reads it", chip_names[c]);
    rows_show();
    show_palette();
    if (move_sys) {
        setting_set(KEY_SYS, sys ^ 2);
        lib_logf("[kawari] chip %s: System Mode %s", chip_names[c], mode_name(sys ^ 2));
        setting_apply(KEY_SYS);
    }
}

// Ready for a handler: started, and the state of the settings' present generation (a new settings object or another config loaded: kw_resync).
static bool kw_ready(void)
{
    if (!g_ready) {
        kw_start();
    }
    if (!g_ready) {
        return false;
    }
    if (settings_generation() != g_gen) {
        kw_resync();
    }
    return true;
}

static void kw_resync(void)
{
    g_gen = settings_generation();
    read_banks(g_cfg);
    read_flags();
    bool fl = img_byte(R_FLAGS, g_flags);
    fl = img_byte(R_FLAGS2, g_flags2) || fl;
    for (int c = 0; c < NCHIP; c++) {
        img_bank(c);
    }
    int c = chip_setting();
    if (c != g_chip) {
        chip_take(c);                               // Kawari restarts with the chip and reads the flags too
    } else {
        if (fl) {
            reload(false);                          // the display flags have no live path (kw_fx_flags)
        }
        rows_show();
        show_palette();
    }
}

// ---- what Kawari wrote, into the settings ---------------------------------------------------------------------------------------------------------
// The bytes of the image that differ from what this file put there are Kawari's writes (its utility's save, into any chip's bank: its EEPROM_BANK
// register chooses): into the settings. A chip Kawari wrote is stored and goes back out of the image, so that a restart before the next reset does not
// take it (as on the board, Kawari's chip changes at the next start: kw_init_hook).
static void kw_sync(void)
{
    HW_WR(kawari_eeprom_ctrl, DRV_kawari_eeprom_ctrl_dirty_clr_MASK);    // first: a write after this sets DIRTY again
    g_dirty_seen = false;
    int n = 0;
    uint8_t v = (uint8_t)HW_RD_I(kawari_eeprom_image, R_FLAGS);
    if (v != g_img[R_FLAGS]) {
        g_img[R_FLAGS] = g_flags = v;
        setting_set(KEY_FLAGS, v);
        n++;
    }
    v = (uint8_t)HW_RD_I(kawari_eeprom_image, R_FLAGS2);
    if (v != g_img[R_FLAGS2]) {
        g_img[R_FLAGS2] = g_flags2 = v;
        setting_set(KEY_FLAGS2, v);
        n++;
    }
    v = (uint8_t)HW_RD_I(kawari_eeprom_image, R_CHIP);
    if (v != g_img[R_CHIP]) {
        setting_set(KEY_CHIP, v & 3);
        HW_WR_I(kawari_eeprom_image, R_CHIP, (uint8_t)g_chip);
        lib_logf("[kawari] Kawari saved the chip %s: the next reset takes it", chip_names[v & 3]);
        n++;
    }
    bool run = false;
    for (int c = 0; c < NCHIP; c++) {
        bool changed = false;
        for (int r = R_RGB; r < R_END; r++) {
            uint8_t m;
            uint8_t *f = reg_field(g_cfg[c], r, &m);
            if (!f) {
                continue;
            }
            int a = BANK * c + r;
            v = (uint8_t)HW_RD_I(kawari_eeprom_image, a);
            if (v != g_img[a]) {
                g_img[a] = v;
                *f = v & m;
                changed = true;
                n++;
            }
        }
        if (changed) {
            store_bank(c);
            run = run || c == g_chip;
        }
    }
    if (run) {
        rows_show();
        show_palette();
    }
    lib_logf("[kawari] %d byte(s) Kawari wrote are in the settings", n);
}

// ---- the hooks ---------------------------------------------------------------------------------------------------------------------------------------
void kw_init_hook(void)
{
    if (!kw_ready()) {
        return;
    }
    int c = chip_setting();
    if (c != g_chip) {
        chip_take(c);
    }
}

// K1 D26: a cold boot. Kawari's writes still waiting for their quiet time go into the settings now (its EEPROM keeps them at once), then kw_ready
// starts again (kw_start: the image from the settings, Kawari restarted with DIRTY cleared). The restart moves Kawari's raster under the running
// HDMI frame: vic_scaler.v aligns the frame again.
void kw_cold_start(void)
{
    if (g_api->io && g_ready && (HW_RD(kawari_eeprom_status) & DRV_kawari_eeprom_status_dirty_MASK)) {
        kw_sync();
    }
    g_ready = false;
    lib_logf("[kawari] Restart core: Kawari starts again from the settings");
}

void kw_service(void)
{
    if (!g_api->io || !kw_ready()) {
        return;
    }
    uint8_t st = (uint8_t)HW_RD(kawari_eeprom_status);
    g_status = st;
    g_status_ok = true;
    if (g_wait_reload && !(st & DRV_kawari_eeprom_status_busy_MASK)) {
        g_wait_reload = false;
        int run = (st & DRV_kawari_eeprom_status_chip_MASK) >> DRV_kawari_eeprom_status_chip_SHIFT;
        if (run != g_chip) {
            lib_logf("[kawari] Kawari runs the %s, the image holds the %s", chip_names[run], chip_names[g_chip]);
        }
    }
    if (!(st & DRV_kawari_eeprom_status_dirty_MASK)) {
        g_dirty_seen = false;
        return;
    }
    uint8_t wc = (uint8_t)HW_RD(kawari_eeprom_wcount);
    uint32_t now = now_ms();
    if (!g_dirty_seen || wc != g_wcount) {
        g_dirty_seen = true;
        g_wcount = wc;
        g_quiet_ms = now;
        return;
    }
    if (now - g_quiet_ms >= QUIET_MS) {
        kw_sync();
    }
}

void kw_follow_mode(int sys)
{
    if (!kw_ready() || sys == g_mode) {
        return;
    }
    g_mode = sys;
    int c = chip_setting();
    if (chip_pal(c) != mode_50(sys)) {
        c = chip_for_mode(sys);
        if (u64cfg_power_on_mode() == sys) {
            setting_override(KEY_CHIP, c);
        } else {
            setting_set(KEY_CHIP, c);
        }
        lib_logf("[kawari] System Mode %s: chip %s", mode_name(sys), chip_names[c]);
    }
    if (c != g_chip) {
        chip_image(c);
    }
}

// ---- the operations ----------------------------------------------------------------------------------------------------------------------------------
int kw_fx_chip(CoreCtx *, const OpArgs &, OpOut &)
{
    if (kw_ready()) {
        int c = chip_setting();
        if (c != g_chip) {
            chip_take(c);
        }
    }
    return OPE_OK;
}

// The flags go into the image; Kawari reads them at its next restart (registers_eeprom.vi takes DISPLAY_FLAGS in its chip pass).
// The display flags of the settings (a loaded config, Discard): into the image, and Kawari restarted to read them (no live path for bank 0's registers:
// kw_eeprom.v pushes the running chip's bank only). Equal flags (the start: kw_start wrote them) change nothing.
int kw_fx_flags(CoreCtx *, const OpArgs &, OpOut &)
{
    if (kw_ready() && !g_storing) {
        read_flags();
        bool a = img_byte(R_FLAGS, g_flags);
        bool b = img_byte(R_FLAGS2, g_flags2);
        if (a || b) {
            reload(false);
            lib_logf("[kawari] display flags %02X %02X: Kawari reads them", g_flags, g_flags2);
        }
    }
    return OPE_OK;
}

// A text of a bank changed (settings.set, a loaded config, Discard): the banks again from the settings.
int kw_fx_bank(CoreCtx *, const OpArgs &, OpOut &)
{
    if (!kw_ready() || g_storing) {
        return OPE_OK;
    }
    Bank cfg[NCHIP];
    read_banks(cfg);
    bool run = false;
    for (int c = 0; c < NCHIP; c++) {
        if (memcmp(&cfg[c], &g_cfg[c], sizeof(Bank))) {
            g_cfg[c] = cfg[c];
            img_bank(c);
            run = run || c == g_chip;
        }
    }
    if (run) {
        rows_show();
        show_palette();
    }
    return OPE_OK;
}

int kw_fx_select(CoreCtx *, const OpArgs &, OpOut &)
{
    if (kw_ready() && clampi(setting_ix(KEY_SEL, 0), 0, 15) != g_sel) {
        rows_show();
    }
    return OPE_OK;
}

// A row of the page that no longer shows what rows_show put there: the person changed it (or REST's settings.set). Into the running chip's bank, the
// image, Kawari (live) and the settings' text.
int kw_fx_edit(CoreCtx *, const OpArgs &, OpOut &)
{
    if (!kw_ready()) {
        return OPE_OK;
    }
    if (clampi(setting_ix(KEY_SEL, 0), 0, 15) != g_sel) {
        rows_show();
        return OPE_OK;
    }
    int lo = BANK, hi = -1;
    bool any = false, colour = false;
    for (int e = 0; e < E_N; e++) {
        int v = setting_ix(row_keys[e], g_shown[e]);
        if (v == g_shown[e]) {
            continue;
        }
        int r = row_reg(g_sel, e);
        uint8_t m;
        uint8_t *f = reg_field(g_cfg[g_chip], r, &m);
        *f = (uint8_t)(v & m);
        g_shown[e] = v;
        any = true;
        if (img_byte(BANK * g_chip + r, *f)) {
            lo = r < lo ? r : lo;
            hi = r > hi ? r : hi;
        }
        colour = colour || e <= E_BLUE;
    }
    if (hi >= 0) {
        push(lo, hi);
    }
    if (any) {
        store_bank(g_chip);
    }
    if (colour) {
        show_palette();
    }
    return OPE_OK;
}

// kawari.reload: the image again from the settings (what Kawari wrote and the poll has not taken yet first), Kawari restarted with it; a palette set
// for this run only is gone.
int kw_op_reload(CoreCtx *, const OpArgs &, OpOut &o)
{
    if (!kw_ready()) {
        snprintf(o.msg, o.msglen, "Kawari's settings are not there yet");
        return OPE_FAILED;
    }
    if (HW_RD(kawari_eeprom_status) & DRV_kawari_eeprom_status_dirty_MASK) {
        kw_sync();
    }
    read_banks(g_cfg);
    read_flags();
    img_all();
    int c = chip_setting();
    if (c != g_chip) {
        chip_take(c);
    } else {
        reload(false);
        rows_show();
        show_palette();
    }
    snprintf(o.msg, o.msglen, "Kawari reads its settings again (%s)", chip_names[g_chip]);
    return OPE_OK;
}

// kawari.factory: a chip's bank (0: the running chip's, 1-4: 6567R8, 6569R3, 6567R56A, 6569R1) back to the factory settings of Kawari's utility.
int kw_op_factory(CoreCtx *, const OpArgs &a, OpOut &o)
{
    if (!kw_ready()) {
        snprintf(o.msg, o.msglen, "Kawari's settings are not there yet");
        return OPE_FAILED;
    }
    int c = a.i(0) == 0 ? g_chip : a.i(0) - 1;
    factory(c, g_cfg[c]);
    img_bank(c);
    store_bank(c);
    if (c == g_chip) {
        rows_show();
        show_palette();
    }
    snprintf(o.msg, o.msglen, "The %s has the factory settings", chip_names[c]);
    return OPE_OK;
}

const char *kw_state_chip(CoreCtx *)
{
    if (g_status_ok) {
        return chip_names[(g_status & DRV_kawari_eeprom_status_chip_MASK) >> DRV_kawari_eeprom_status_chip_SHIFT];
    }
    return g_ready ? chip_names[g_chip] : 0;
}

const char *kw_state_dirty(CoreCtx *)
{
    return g_status_ok && (g_status & DRV_kawari_eeprom_status_dirty_MASK) ? "yes" : 0;
}

// ---- palettes from elsewhere ----------------------------------------------------------------------------------------------------------------------
// The running chip's colours from 8 bits a component (their top 6) into the image and Kawari (live), for this run.
static void colours_live(int from, int n, const uint8_t (*rgb)[3])
{
    int lo = BANK, hi = -1;
    for (int i = 0; i < n; i++) {
        for (int j = 0; j < 3; j++) {
            int r = R_RGB + 4 * (from + i) + j;
            if (img_byte(BANK * g_chip + r, (uint8_t)(rgb[i][j] >> 2))) {
                lo = r < lo ? r : lo;
                hi = r > hi ? r : hi;
            }
        }
    }
    if (hi >= 0) {
        push(lo, hi);
    }
    show_palette();
}

int kw_palette_put(const uint8_t rgb[16][3], bool store, char *msg, int msglen)
{
    if (!kw_ready()) {
        snprintf(msg, msglen, "Kawari's settings are not there yet");
        return 1;
    }
    if (!store) {
        colours_live(0, 16, rgb);
        snprintf(msg, msglen, "The %s shows the palette until the next start", chip_names[g_chip]);
        return 0;
    }
    for (int i = 0; i < 16; i++) {
        for (int j = 0; j < 3; j++) {
            g_cfg[g_chip].rgb[i][j] = (uint8_t)(rgb[i][j] >> 2);
        }
    }
    img_bank(g_chip);
    store_bank(g_chip);
    rows_show();
    show_palette();
    snprintf(msg, msglen, "The palette is the %s's in Kawari's settings", chip_names[g_chip]);
    return 0;
}

// CONTROL 0x51-0x54 of the command interface (control_target.cc:158-199; U64Config get_palette_rgb, set_palette_rgb, set_palette_color, reset_palette,
// u64_config.cc:3099-3170), on Kawari's running palette (D21): what 0 reads it, 1 sets all, 2 sets colour idx from rgb[0] (idx below 16: trxuci_api.h
// leaves the bound to the callee), 3 back to the colours of the settings. A palette set here is for this run, not stored, as the firmware's was not.
void kw_uci_palette(int what, uint8_t idx, uint8_t (*rgb)[3])
{
    if (!kw_ready()) {
        if (what == 0) {
            Bank k;
            factory(1, k);
            for (int i = 0; i < 16; i++) {
                for (int j = 0; j < 3; j++) {
                    rgb[i][j] = (uint8_t)(k.rgb[i][j] << 2 | k.rgb[i][j] >> 4);
                }
            }
        }
        return;
    }
    if (what == 0) {
        const uint8_t *b = g_img + BANK * g_chip + R_RGB;
        for (int i = 0; i < 16; i++) {
            for (int j = 0; j < 3; j++) {
                uint8_t v = b[4 * i + j] & 63;
                rgb[i][j] = (uint8_t)(v << 2 | v >> 4);
            }
        }
    } else if (what == 1) {
        colours_live(0, 16, rgb);
    } else if (what == 2) {
        if (idx < 16) {
            colours_live(idx, 1, rgb);
        }
    } else {
        img_bank(g_chip);
        show_palette();
    }
}
