#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""The operations and states trx64u's application registers, read from the running application in ue2emu (U18).

    python3 -I software/trx64uk/tools/emu_ops.py --cor <trx64uk.cor> --app <app.elf | app.bin> [--check <golden>]
        [--out <file>] [--ue2emu <path>] [--roms <dir>] [--work <dir>] [--timeout <s>] [--keep]

base/ops_trx64u.txt is the list pack_cor.sh hands cor_pack.py (--ops): every operation and binding of record 6 is checked against
it. Since MultiCore T239.3 D31 each core's app is linked with everything it uses, ours by pack_cor.sh, so the list has to come from
that app (T239.3 P2-5: our emu run and our --ops check are its proof). The SDK's link step writes no such list (app_build.py generates
appsizes.h, the driver table, libtab_table.cc and io.ld; the operations are registered at run time by the base and the libraries
linked into the app, the catalog's and ours), so it is read from the running app. This tool writes it as MultiCore's tests/ui/export.py
(8ff28ba9) does: GET /v1/ops and GET /v1/state,
paged by "next"; a line per operation, `op<TAB>name<TAB>arg:type:lo:hi:maxlen:label|label...` (int: min and max; bool: 0 and 1;
enum: 0, the number of labels less one, the labels; string, path, slot: maxlen; others 0), then a line per state, `state<TAB>name`,
each in the server's order.

The run, in a work directory made for it (--work: a new or empty directory, else a temporary one; removed at the end unless --keep):
 - The .cor's manifest (record 1) gives the core's name, id and version. The app has to be record 3 byte for byte, except the heap
   word (word 0 of the TRXHEAP: record), which cor_pack.py sets in its copy (pack_cor.sh: --heap 0). ue2emu's --firmware takes an
   ELF as it is (load address, entry, symbols; the symbols arm its fault hooks, which halt the run at vAssertCalled,
   C_exception_handler, crt0's trap handler or get_mem's panic loop) or an .app record file, but not the raw app.bin. So an ELF
   runs as a copy with record 3's heap word and an app.bin as an .app of record 3 (no symbols, no hooks): the emulator runs the
   image the bundle carries.
 - The stick: cores/<id>.cor, and the core folder's ROMs cores/<id>/roms/{basic,kernal,chars,1541-ii}.bin from the emulator's ROM
   folder (copied into the work directory), with the three JiffyDOS test ROMs beside them (K14: a bare name is read there); k11/ holds
   the test ROMs, files of a wrong size or reset vector, two long folders and three .cfg files of the ROM row checks (K14); k15/ the
   emulator's 1571 ROM, a two-sided .d71 and a REU with a GEOS 1571 RAM drive (K15). The SD
   card: an empty FAT volume, built by a first short ue2emu run with --usb-dir (ue2emu builds a volume from a directory only for a
   stick; --sd takes an image).
 - ue2emu headless at full speed, the hand-over page naming /Usb0/cores/<id>.cor: the application reads records 6, 7 and 8 from
   there. The control port (docs/specs/S08) and the forward of the guest's TCP 80 (REST) are on free ports of 127.0.0.1.
 - It waits for READY. from the C64 the application started (wait_ready: ue2emu's C64 shows READY. before the core's start) and
   prints the screen with the times of the steps; exports the list with the board's access key (KEY, made up; put_key writes it into the
   emulated flash as /Flash/trx/ui.token before the start, where the host keeps it); runs the ROM row checks (K14 step 2, k14_checks: the ten file rows (K15: the 1571's two) set by path through
   REST, a wrong file refused, "" back to the built-in ROM, a bare name read in the core's own roms folder, F3 is the row's operation)
   and the JiffyDOS checks (K11, k11_checks:
   test ROMs made from the emulator's own on the stick's k11/ and in the roms folder, the ROM set across menu Resets, the C64 reading the
   KERNAL and the drive's ROM back) and the 1571 checks (K15, k15_checks: the drive model and the .d71 refused on ue2emu's 1541-only drive,
   the 1571 ROM row, the GEOS 1571 RAM drive's two sides); a failure is exit 2; ends ue2emu
   (control `quit`, then its process group) and prints the lines of its log that show the start: the image, the hand-over, the
   core identified, the libraries loaded, the menu's refusals, the files written, a halt, the time emulated.
 - It writes the list to --out (else stdout). --check compares the list with the golden as sets of lines (blank and # lines of the
   golden left out, as descrec.py's load_ops does).
Everything but the list goes to stderr. Exit 0: done (and the list equals the golden); 1: the list differs from the golden; 2: no
list, a ROM row, a JiffyDOS or a 1571 check failed (the reason, and the end of ue2emu's log).
Defaults: --ue2emu $UE2EMU, else ~/Development/u64-emulator/target/release/ue2emu; --roms $UE2EMU_ROMS, else
~/Development/u64-emulator/firmware/1541ultimate/roms; --timeout 300, the seconds from ue2emu's start to the exported list (ue2emu
gets --max-seconds of that plus 60, so it ends by itself when this script cannot end it).
The module is also the .cor reader of ci/lane.sh (step deliver) and tools/release_trx64uk.sh: read_cor, and for the sub-apps the fw-
pre-release ships beside the .cor (U20 D22) cor_files and check_subapps.
"""
import argparse
import base64
import hashlib
import http.client
import json
import os
import re
import shlex
import shutil
import signal
import socket
import struct
import subprocess
import sys
import tempfile
import time
import traceback
import urllib.error
import urllib.parse
import urllib.request

HOME = os.path.expanduser("~")
UE2EMU = os.environ.get("UE2EMU", os.path.join(HOME, "Development", "u64-emulator", "target", "release", "ue2emu"))
ROMS = os.environ.get("UE2EMU_ROMS", os.path.join(HOME, "Development", "u64-emulator", "firmware", "1541ultimate", "roms"))
# the ROM folder's C64 and 1541 ROMs and the names the core folder holds them under (names of desc.toml's [[rom]] tables); the
# folder's own chars.bin is not the character ROM but the 2 KiB font ue2emu draws the overlay with
CORE_ROMS = (("basic.901226-01.bin", "basic.bin"), ("kernal.901227-03.bin", "kernal.bin"),
             ("characters.901225-01.bin", "chars.bin"), ("1541-ii.bin", "1541-ii.bin"))
CAPS = "25E40202"
BOARD = ["--board", "c64u", "--caps", CAPS, "--trx-io", "on"]
KEY = "trx_MadeUpKeyForTheTestsNotARealOne01234"      # the form of the board's access key (SDK 0.10.0): trx_ and 36 letters and digits
COR_MAGIC = b"TRXCOR01"
HEAP_MAGIC = b"TRXHEAP:"
WS_GUID = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"
# ue2emu's log lines that show the start (ue2emu's own first, then the application's console), without the file system's seeks
KEY_LINES = re.compile(r"^(flash|c64-roms|trx-io|handover|c64|net|control|halted|trace): |App image|: TRX update|"
                       r"\[t\+\d+ ms\] phase |\[(core|lib|app|menu|rest|TRX)\] |\binstructions, .* s emulated|% of realtime")
NOT_KEY = re.compile(r"\[core\] fast seek: ")


class Failed(Exception):
    pass


def say(*a):
    print(*a, file=sys.stderr, flush=True)


# ---- the bundle and the app ---------------------------------------------------------------------------------------------------------
def read_cor(path):
    """The manifest, the records and the bytes of a .cor ("TRXCOR01", u32 length of the rest, then u32 type, u32 length, value;
    cor_pack.py)."""
    data = open(path, "rb").read()
    if data[:8] != COR_MAGIC or len(data) < 12 or struct.unpack_from("<I", data, 8)[0] != len(data) - 12:
        raise Failed("%s: not a .cor (header %r, %d bytes)" % (path, data[:8], len(data)))
    recs, p = {}, 12
    while p < len(data):
        if p + 8 > len(data):
            raise Failed("%s: a record header is cut off at %d" % (path, p))
        t, n = struct.unpack_from("<II", data, p)
        if p + 8 + n > len(data):
            raise Failed("%s: record %d at %d is cut off" % (path, t, p))
        recs[t] = data[p + 8:p + 8 + n]
        p += 8 + n
    if 1 not in recs or 3 not in recs:
        raise Failed("%s: no manifest (record 1) or no app (record 3)" % path)
    man = json.loads(recs[1].decode("utf-8"))
    for k in ("id", "name", "version", "app_load", "app_entry"):
        if k not in man:
            raise Failed("%s: the manifest has no %s" % (path, k))
    for k in ("id", "name", "version"):
        if "," in man[k]:
            raise Failed("%s: the manifest's %s %r has a comma, which ue2emu's --handover cannot carry" % (path, k, man[k]))
    return man, recs, data


# The sub-app the fw- pre-release ships beside the .cor (U20 D22, MultiCore T261 D7) and where pack_cor.sh puts the same file into the .cor: the file
# apps/trex_crt.u2a of record 8. Base 4.0 (MultiCore T239.3 D58) has no library file: the online search is linked into the app, not a .u2a.
SUBAPPS = {"trex_crt.u2a": (8, "apps/trex_crt.u2a")}


def cor_files(rec):
    """{path: bytes} of record 8: "TRXF", u32 version 1, u32 count, then per file u32 length of the entry, u16 path length, u16 count of earlier
    versions, u32 size, 12 bytes per earlier version, the path, the bytes, zeros to a multiple of 4 (cor_pack.py pack_files)."""
    if len(rec) < 12 or rec[:4] != b"TRXF" or struct.unpack_from("<I", rec, 4)[0] != 1:
        raise Failed("record 8 is not a file set of version 1")
    p, out = 12, {}
    for _ in range(struct.unpack_from("<I", rec, 8)[0]):
        if p + 12 > len(rec):
            raise Failed("record 8: cut off")
        n, plen, nold, size = struct.unpack_from("<IHHI", rec, p)
        q = p + 12 + 12 * nold
        if n < 8 or q + plen + size > p + 4 + n or p + 4 + n > len(rec):
            raise Failed("record 8: an entry runs past its end")
        out[rec[q:q + plen].decode("ascii")] = rec[q + plen:q + plen + size]
        p += 4 + n
    if p != len(rec):
        raise Failed("record 8: %d bytes behind the last file" % (len(rec) - p))
    return out


def check_subapps(recs, files):
    """files: {name: bytes} of every name of SUBAPPS. Fails unless each is byte for byte the file the .cor carries."""
    for name, (t, where) in sorted(SUBAPPS.items()):
        if name not in files:
            raise Failed("no %s" % name)
        if t not in recs:
            raise Failed("the .cor has no record %d, which carries %s" % (t, name))
        ok = cor_files(recs[t]).get(where) == files[name]
        if not ok:
            raise Failed("%s (%d bytes) is not the %s the .cor's record %d carries" % (name, len(files[name]), where, t))


def elf_loads(data, path):
    """Entry and PT_LOAD segments (file offset, address, file size) of an ELF32 little-endian RISC-V file."""
    if len(data) < 52 or data[4] != 1 or data[5] != 1 or struct.unpack_from("<H", data, 18)[0] != 243:
        raise Failed("%s: not an ELF32 little-endian RISC-V file" % path)
    entry, phoff = struct.unpack_from("<II", data, 24)
    phentsize, phnum = struct.unpack_from("<HH", data, 42)
    segs = []
    for i in range(phnum):
        p_type, off, vaddr, _, filesz, memsz = struct.unpack_from("<6I", data, phoff + i * phentsize)
        if p_type == 1 and memsz:
            segs.append((off, vaddr, filesz))
    return entry, segs


def run_image(app, man, rec3, work):
    """The image ue2emu runs: the app with record 3's heap word, as an ELF (symbols kept) or as an .app record file."""
    data = open(app, "rb").read()
    load, entry = man["app_load"], man["app_entry"]
    elf = data[:4] == b"\x7fELF"
    if elf:
        e_entry, segs = elf_loads(data, app)
        if len(segs) != 1 or segs[0][1] != load or e_entry != entry:
            raise Failed("%s: entry 0x%x, loadable segments %s; the .cor's app loads at 0x%x and starts at 0x%x, one segment"
                         % (app, e_entry, ["0x%x+0x%x" % (v, n) for _, v, n in segs], load, entry))
        off = segs[0][0]
        image = data[off:off + segs[0][2]]
    else:
        image = data
    heap = rec3.find(HEAP_MAGIC)
    if heap >= 0 and rec3.find(HEAP_MAGIC, heap + 1) >= 0:
        raise Failed("the .cor's app holds more than one %s record" % HEAP_MAGIC.decode())
    word = heap + len(HEAP_MAGIC) if heap >= 0 else None
    same = len(image) == len(rec3) and (image == rec3 if word is None else image[:word] == rec3[:word] and image[word + 4:] == rec3[word + 4:])
    if not same:
        first = next((i for i in range(min(len(image), len(rec3))) if image[i] != rec3[i] and not (word is not None and word <= i < word + 4)),
                     min(len(image), len(rec3)))
        raise Failed("%s is not the .cor's app (record 3): %d against %d bytes, the first difference at +0x%x (0x%x)"
                     % (app, len(image), len(rec3), first, load + first))
    what = "%s (sha256 %s): %s, %d bytes at 0x%x, entry 0x%x; the .cor's record 3 " % (
        app, hashlib.sha256(data).hexdigest(), "ELF with symbols" if elf else "raw image", len(image), load, entry)
    if word is None or image[word:word + 4] == rec3[word:word + 4]:
        what += "byte for byte"
    else:
        what += "except the heap word (%s word 0: 0x%x in the app, 0x%x in the .cor), which the run takes from the .cor" % (
            HEAP_MAGIC.decode(), struct.unpack_from("<I", image, word)[0], struct.unpack_from("<I", rec3, word)[0])
    if elf:
        out = os.path.join(work, "app.elf")
        patched = data if word is None else data[:off + word] + rec3[word:word + 4] + data[off + word + 4:]
    else:
        out = os.path.join(work, "app.app")
        patched = struct.pack("<III", load, len(rec3), entry) + rec3 + b"\0" * (-len(rec3) % 4)
    with open(out, "wb") as f:
        f.write(patched)
    say("app:", what)
    say("app: ue2emu runs %s" % out)
    return out


# ---- the machine --------------------------------------------------------------------------------------------------------------------
def free_ports(n):
    socks = []
    try:
        for _ in range(n):
            s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
            s.bind(("127.0.0.1", 0))
            socks.append(s)
        return [s.getsockname()[1] for s in socks]
    finally:
        for s in socks:
            s.close()


def log_tail(path, n=40):
    try:
        with open(path, "r", encoding="utf-8", errors="replace") as f:
            return f.read().splitlines()[-n:]
    except OSError:
        return []


def stop_group(proc, wait_s):
    """Waits for ue2emu to end, then ends its process group (this script started it in a session of its own)."""
    try:
        return proc.wait(timeout=wait_s)
    except subprocess.TimeoutExpired:
        pass
    for sig, t in ((signal.SIGTERM, 10), (signal.SIGKILL, 10)):
        try:
            os.killpg(proc.pid, sig)
        except ProcessLookupError:
            pass
        try:
            return proc.wait(timeout=t)
        except subprocess.TimeoutExpired:
            continue
    return proc.poll()


def make_sd(base, work):
    """An empty FAT volume for the SD card: ue2emu builds it from a directory for a stick; the image is taken once that run ends."""
    src, mk = os.path.join(work, "sd_src"), os.path.join(work, "mk_sd")
    os.makedirs(src)
    os.makedirs(mk)
    script = os.path.join(mk, "quit.txt")
    with open(script, "w") as f:
        f.write("wait 1000\nquit\n")
    cmd = base + ["--flash", os.path.join(mk, "flash.bin"), "--usb-dir", src, "--usb-dir-work", os.path.join(mk, "usbwork"),
                  "--headless", "--speed", "max", "--script", script]
    say("ue2emu (the SD card's volume):", shlex.join(cmd))
    log = os.path.join(mk, "emu.log")
    with open(log, "w") as f:
        proc = subprocess.Popen(cmd, stdout=f, stderr=subprocess.STDOUT, cwd=mk, start_new_session=True)
    rc = stop_group(proc, 120)
    made = sorted(os.path.join(d, n) for d, _, ns in os.walk(os.path.join(mk, "usbwork")) for n in ns if n == "image-1.img")
    if not made:
        raise Failed("the SD volume run (exit %s) made no image-1.img; its log ends:\n%s" % (rc, "\n".join(log_tail(log))))
    sd = os.path.join(work, "sd.img")
    os.replace(made[0], sd)
    say("sd: %s, %d bytes (that run's exit %s)" % (sd, os.path.getsize(sd), rc))
    return sd


def put_key(work):
    """The board's flash with the access key in it: the volume make_sd's run formatted, and KEY as /Flash/trx/ui.token."""
    flash, key = os.path.join(work, "flash.bin"), os.path.join(work, "ui.token")
    shutil.copyfile(os.path.join(work, "mk_sd", "flash.bin"), flash)
    with open(key, "w") as f:
        f.write(KEY + "\n")
    r = subprocess.run([sys.executable, "-I", os.path.join(os.path.dirname(os.path.abspath(__file__)), "fatwrite.py"), "put", flash, "trx/ui.token", key,
                        "--caps", CAPS], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    if r.returncode:
        raise Failed("the access key into the emulated flash: %s" % r.stdout.strip())
    say("flash: the access key as /Flash/trx/ui.token")


class Control:
    """ue2emu's control protocol (S08): a command per line; result lines, then `ok` or `error ...`. A `--- x ---` block (screen,
    c64screen) is read whole, so a screen line that reads ok cannot end the answer."""

    def __init__(self, port, deadline, proc):
        last = None
        while True:
            if proc.poll() is not None:
                raise Failed("ue2emu ended at start (exit %s)" % proc.returncode)
            try:
                self.sock = socket.create_connection(("127.0.0.1", port), timeout=5)
                break
            except OSError as e:
                last = e
            if time.time() > deadline:
                raise Failed("the control port 127.0.0.1:%d did not open: %s" % (port, last))
            time.sleep(0.2)
        self.sock.settimeout(120)
        self.f = self.sock.makefile("rw", encoding="utf-8", errors="replace", newline="\n")

    def cmd(self, line):
        self.f.write(line + "\n")
        self.f.flush()
        out, block = [], None
        while True:
            got = self.f.readline()
            if not got:
                raise Failed("the control port closed (after %r)" % line)
            got = got.rstrip("\n")
            if block is not None:
                out.append(got)
                if got == block:
                    block = None
            elif re.fullmatch(r"--- \S+ ---", got):
                out.append(got)
                block = got
            elif got == "ok":
                return out
            elif got.startswith("error"):
                raise Failed("control %r: %s" % (line, got))
            else:
                out.append(got)

    def c64_screen(self):
        out = self.cmd("c64screen")
        return out[1:-1] if len(out) >= 2 and out[0] == "--- c64 ---" and out[-1] == "--- c64 ---" else out

    def close(self):
        try:
            self.cmd("quit")
        except (Failed, OSError):
            pass
        try:
            self.sock.close()
        except OSError:
            pass


class Log:
    """ue2emu's log as it grows: poll() gives the lines completed since the last call."""

    def __init__(self, path):
        self.path, self.pos, self.part = path, 0, b""

    def poll(self):
        try:
            with open(self.path, "rb") as f:
                f.seek(self.pos)
                data = f.read()
        except OSError:
            return []
        self.pos += len(data)
        *done, self.part = (self.part + data).split(b"\n")
        return [l.decode("utf-8", "replace").strip() for l in done]


def wait_ready(ctl, proc, log, name, t0, deadline):
    """READY. from the C64 the application started. ue2emu's C64 shows READY. before the application starts the core (measured
    on trx64uk.cor of 2026-11-24: READY. while the application still waits for its medium), so a READY. alone proves nothing. Taken
    is a READY. after three things: the base's line of the core's start (run.cc cs_step 3, "phase ROM files, then the core" or
    "phase Starting the core"); a screen without READY., sampled after that line (the application's ROM load and reset); the
    base's "[core] <name> released" (run.cc: boot_start returned running). The log is read before each screen, so a screen counts
    only for lines already written. The screen is sampled every 200 ms emulated (control `c64screen`, `wait 200`)."""
    released = "[core] %s released" % name
    seen = {}

    def mark(k, what):
        if k not in seen:
            seen[k] = (time.time() - t0, what)

    said = time.time()
    while True:
        try:
            for l in log.poll():
                if re.search(r"\] phase (ROM files, then the core|Starting the core)$", l):
                    mark("start", l)
                if released in l:
                    mark("released", l)
            screen = ctl.c64_screen()
            ready = "READY." in screen
            if ready and "start" not in seen:
                mark("ready0", "READY. on the screen before the core's start: the C64 of the power-up")
            if not ready and "start" in seen:
                mark("lost", "the screen without READY. (after the core's start)")
            if ready and "lost" in seen and "released" in seen:
                break
            if time.time() > deadline:
                raise Failed("no READY. from the core the application started, %d s after ue2emu's start (seen: %s); the screen:\n%s"
                             % (time.time() - t0, "; ".join("%.1f s %s" % v for _, v in sorted(seen.items(), key=lambda kv: kv[1][0])) or "nothing",
                                "\n".join("  |" + l for l in screen if l.strip())))
            if time.time() - said >= 30:
                say("waiting for READY: %d s" % (time.time() - t0))
                said = time.time()
            ctl.cmd("wait 200")
        except (Failed, OSError) as e:
            if proc.poll() is None:
                raise
            raise Failed("ue2emu ended before READY (exit %s; control: %s)" % (proc.returncode, e))
    mark("ready", "READY. on the screen:")
    say("READY. from the core the application started, %.1f s after ue2emu's start (wall clock):" % seen["ready"][0])
    for _, (t, what) in sorted(seen.items(), key=lambda kv: kv[1][0]):
        say("  %5.1f s  %s" % (t, what))
    for l in screen:
        if l.strip():
            say("           |" + l)


# ---- REST -----------------------------------------------------------------------------------------------------------------------------
class Rest:
    """The application's REST service on the forwarded TCP 80. No connection yet and 503 "starting" (rest.cc's start gate) are
    waited out until the deadline. Every request carries the board's access key (put_key)."""

    def __init__(self, port, deadline):
        self.base = "http://127.0.0.1:%d" % port
        self.deadline = deadline
        self.token = KEY
        self.opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))

    def _call(self, method, path):
        url = self.base + path + ((("&" if "?" in path else "?") + "t=" + self.token) if self.token else "")
        req = urllib.request.Request(url, data=b"" if method in ("POST", "PUT") else None, method=method)
        try:
            with self.opener.open(req, timeout=20) as r:
                return r.status, r.read()
        except urllib.error.HTTPError as e:
            return e.code, e.read()
        except (OSError, http.client.HTTPException) as e:
            return None, str(e).encode()

    def _until(self, method, path):
        while True:
            status, body = self._call(method, path)
            starting = status == 503 and (method == "POST" or b'"starting":true' in body)
            if (status is not None and not starting) or time.time() > self.deadline:
                return status, body
            time.sleep(0.5)

    def get(self, path):
        status, body = self._until("GET", path)
        if status != 200:
            raise Failed("GET %s: %s %s" % (path, status, body[:300].decode("utf-8", "replace")))
        return json.loads(body.decode("utf-8"))

    def post(self, path, method="POST"):
        """POST (or PUT) path (the arguments in its query); the answer as JSON, whatever the status (an operation's failure is its "code")."""
        status, body = self._until(method, path)
        try:
            return json.loads(body.decode("utf-8"))
        except ValueError:
            raise Failed("%s %s: %s %s" % (method, path, status, body[:300].decode("utf-8", "replace")))

    def paged(self, path, key):
        """All entries of a paged list: from=0, then the page's "next" until it is null; every page's count the same, all of it."""
        out, frm, counts, pages = [], 0, set(), 0
        while frm is not None:
            d = self.get("%s?from=%d" % (path, frm))
            out += d[key]
            counts.add(d["count"])
            frm = d["next"]
            pages += 1
        if len(counts) != 1 or len(out) != counts.pop():
            raise Failed("GET %s: %d entries in %d pages, counts %s" % (path, len(out), pages, sorted(counts)))
        return out, pages


def arg_text(a):
    t = a["type"]
    lo = hi = ml = 0
    labels = ""
    if t == "int":
        lo, hi = a["min"], a["max"]
    elif t == "bool":
        hi = 1
    elif t == "enum":
        hi = len(a["labels"]) - 1
        labels = "|".join(a["labels"])
    elif t in ("string", "path", "slot"):
        ml = a["maxlen"]
    return "%s:%s:%d:%d:%d:%s" % (a["name"], t, lo, hi, ml, labels)


def export(rest):
    info = rest.get("/v1/info")
    say("rest: /v1/info: core %s %s, app %s, host %r: %d ops, %d states, %d events"
        % (info.get("core"), info.get("version"), info.get("app"), info.get("host"), info.get("ops"), info.get("state"), info.get("events")))
    ops, op_pages = rest.paged("/v1/ops", "ops")
    states, st_pages = rest.paged("/v1/state", "state")
    lines = ["\t".join(["op", o["name"]] + [arg_text(a) for a in o["args"]]) for o in ops]
    lines += ["state\t%s" % s["name"] for s in states]
    say("rest: %d ops (%d page(s) of /v1/ops), %d states (%d page(s) of /v1/state)" % (len(ops), op_pages, len(states), st_pages))
    return lines, len(ops), len(states)


# ---- K11: JiffyDOS, the ROM set (docs/specs/K11-jiffydos.md S1-S4) -----------------------------------------------------------------------
# No JiffyDOS file may be in CI, so the test makes its ROMs from the emulator's own: the KERNAL 901227-03 and the 1541-II ROM with a marker in filler
# bytes (28 bytes $AA from $E4B7 in the KERNAL, 108 from $FF79 in the 1541-II ROM: never run), and the KERNAL with its reset vector zeroed (refused).
# The 1541 sums its ROM at power-on and stays off the bus when the sum is wrong (measured: DEVICE NOT PRESENT after the marker alone), so the drive
# ROM's marker is paid back in the filler after it: the byte sum and the ADC chain over the image stay the stock ROM's (k11_sum checks both).
# The C64 reads them back itself: PEEK of the KERNAL, the drive's own "M-R" over the serial bus (a BASIC program: GET# is no direct command), each
# into RAM at $033C/$0340 that machine.read_mem reads.
K11_DIR = "k11"
K11_KAT, K11_KMARK = 0xE4B7, b"K11J"
K11_DAT, K11_DMARK = 0xFF80, b"K11D"


def k11_sum(data):
    """The byte sum and an ADC chain (carry in from the byte before) over the image: equal for two images, the 1541's own sum is equal too."""
    a = c = 0
    for b in data:
        a += b + c
        c, a = a >> 8, a & 0xFF
    return sum(data), a, c


def k11_files(roms, stick, own):
    """The test ROMs on the stick (/Usb0/k11/) and the same three in the core's own roms folder `own` (K14: a bare name is read there), and on the stick a
    32 KB file for the 1581 rows (K14: the stock 1541-II ROM twice; its size and reset vector are checked, the drive is not a 1581 in this test); the stock
    bytes at the two marker places."""
    k = open(os.path.join(roms, "kernal.901227-03.bin"), "rb").read()
    d = open(os.path.join(roms, "1541-ii.bin"), "rb").read()
    ko, do = K11_KAT - 0xE000, K11_DAT - (0x10000 - len(d))
    if len(k) != 8192 or len(d) not in (16384, 32768) or k[ko:ko + 4] != b"\xaa" * 4 or d[do:do + 16] != b"\xaa" * 16:
        raise Failed("k11: the marker places are no filler in the emulator's KERNAL and 1541-II ROM")
    owe = 4 * 0xAA - sum(K11_DMARK)                                 # what the marker takes from the sum, paid back in the 12 filler bytes after it
    pay = bytearray(b"\xaa" * 12)
    for i in range(12):
        step = min(owe, 0xFF - 0xAA)
        pay[i] += step
        owe -= step
    dj = d[:do] + K11_DMARK + bytes(pay) + d[do + 16:]
    if owe or k11_sum(dj) != k11_sum(d):
        raise Failed("k11: the marked 1541 ROM does not keep the stock ROM's sum (%r, %r)" % (k11_sum(dj), k11_sum(d)))
    long_dir = os.path.join(stick, K11_DIR, K14_LONG)
    os.makedirs(long_dir)
    for name, data in (("jk.bin", k[:ko] + K11_KMARK + k[ko + 4:]), ("jkbad.bin", k[:0x1FFC] + b"\0\0" + k[0x1FFE:]),
                       ("jd1541.bin", dj)):
        for where in (os.path.join(stick, K11_DIR), own):
            with open(os.path.join(where, name), "wb") as f:
                f.write(data)
    with open(os.path.join(long_dir, "jd1541.bin"), "wb") as f:
        f.write(dj)
    with open(os.path.join(stick, K11_DIR, "r1581.bin"), "wb") as f:
        f.write((d * 2)[:32768])
    return k[ko:ko + 4], d[do:do + 4]


class Bench:
    """The application and the C64 as the checks drive them: operations through REST, BASIC lines typed, memory read, the bytes at the two marker places,
    the menu's Reset. `tag` heads every line and failure."""

    def __init__(self, rest, ctl, tag):
        self.rest, self.ctl, self.tag = rest, ctl, tag

    def op(self, op_name, want_ok=True, **a):                       # op_name: the operations' own argument "name" goes in **a
        j = self.rest.post("/v1/ops/%s?%s" % (op_name, urllib.parse.urlencode(a)))
        if bool(j.get("code", 0) == 0) != want_ok:
            raise Failed("%s: %s %s: %s (wanted %s)" % (self.tag, op_name, a, j, "success" if want_ok else "a refusal"))
        return j

    def setting(self, key):
        return self.op("settings.get", key=key).get("msg", "")

    def state(self, name):
        return self.rest.get("/v1/state/%s" % name).get("value") or ""

    def basic(self, line):
        self.ctl.cmd("type " + line)
        self.ctl.cmd("key return")
        self.ctl.cmd("wait 1500")
        screen = self.ctl.c64_screen()
        if any("ERROR" in l for l in screen):
            raise Failed("%s: %r gave an error:\n%s" % (self.tag, line, "\n".join("  |" + l for l in screen if l.strip())))

    def mem(self, addr):
        j = self.op("machine.read_mem", address=addr, length=4)
        return base64.b64decode(j.get("data", ""))

    def kernal(self):
        self.basic("fori=0to3:poke828+i,peek(%d+i):next" % K11_KAT)
        return self.mem(828)

    def drive(self):                                                # GET# is no direct command: a program of two lines
        self.basic('1open15,8,15,"m-r"+chr$(%d)+chr$(%d)+chr$(4)' % (K11_DAT & 0xFF, K11_DAT >> 8))
        self.basic("2fori=0to3:get#15,a$:poke832+i,asc(a$+chr$(0)):next:close15")
        self.basic("run")
        return self.mem(832)

    def basic_rom(self):
        self.basic("fori=0to3:poke828+i,peek(%d+i):next" % K14_BAT)
        return self.mem(828)

    def char_rom(self):
        """The character ROM lies under the I/O area: a program banks it in with the CIA's timer interrupt stopped and out again (lines 1 and 3)."""
        self.basic("new")
        self.basic("1poke56334,peek(56334)and254:poke1,peek(1)and251")
        self.basic("2fori=0to3:poke828+i,peek(%d+i):next" % K14_CAT)
        self.basic("3poke1,peek(1)or4:poke56334,peek(56334)or1")
        self.basic("run")
        return self.mem(828)

    def note(self):
        return self.state("c64.jiffy")

    def expect(self, what, got, want):
        say("%s: %-62s %s" % (self.tag, what, "ok" if got == want else "WRONG: %r, wanted %r" % (got, want)))
        if got != want:
            raise Failed("%s: %s: %r, wanted %r (the row In use: %r)" % (self.tag, what, got, want, self.note()))

    def drive_reset(self):
        """ue2emu takes a new drive ROM only at a drive reset that begins after the ROM went in (c64-bridge drive.rs `update`: the power cycle on the
        rising reset edge with `rom_pending`); the board's drive runs from the DDR window and needs none (K11 S5). One drive reset, as the drive's own task
        "Reset Drive"."""
        self.op("drive.reset", slot="iec:drive_a")
        self.ctl.cmd("wait 2000")

    def reset(self):
        """The menu's Reset (task "Reset": machine.cold_reset), then the C64's start screen: the banner's BYTES FREE and READY., none of our lines.
        Through the alias PUT /v1/machine:reboot with the token: POST /v1/ops/machine.cold_reset asks in the menu first (rest.cc D18), the alias
        takes the token as the person's consent (serve_alias, T268 D2)."""
        j = self.rest.post("/v1/machine:reboot", "PUT")
        if j.get("code", 0) != 0 or j.get("errors"):
            raise Failed("%s: PUT /v1/machine:reboot: %s" % (self.tag, j))
        for _ in range(100):
            self.ctl.cmd("wait 200")
            screen = self.ctl.c64_screen()
            if any("BYTES FREE" in l for l in screen) and "READY." in screen and not any(l.startswith(("RUN", "FORI", "1OPEN")) for l in screen):
                # the menu's Reset holds the drive in reset ("Resets when C64 resets") from before the put to the release, so ue2emu's edge never comes
                self.drive_reset()
                return
        raise Failed("%s: no start screen after the reset:\n%s" % (self.tag, "\n".join("  |" + l for l in screen if l.strip())))


# ---- K14: the ROM rows (docs/specs/K14-rom-rows-own-folder.md S3; step 1 D1, D4; step 2, TRX64-Ultimate's U45 D2, D3, D4) ----------------------------
# The emulator starts the core from its .cor (the hand-over names /Usb0/cores/<id>.cor), so the core has its own roms folder, /Usb0/cores/<id>/roms: the
# start's four ROMs and k11's three test files. A core without a .cor (no roms folder) is not started by this test. The stick's k11/ holds, beside k11's
# files: a BASIC and a character ROM with a marker (the BASIC's filler at $BF53, the last glyph rows of the character ROM), a 1541 and a 1581 ROM without
# their reset vector, jd1541.bin in a folder whose path is longer than REST settings.set takes (63) and in one below it longer than a row keeps (127), and
# three .cfg.
K14_LONG = "a-folder-whose-name-makes-the-path-longer-than-a-row"                   # k11/<this>/jd1541.bin: 73 characters
K14_LONGER = "and-a-second-folder-whose-name-takes-the-path-past-what-a-row-keeps"   # k11/<long>/<this>/jd1541.bin: 141 characters
K14_BAT, K14_BMARK = 0xBF53, b"K14B"
K14_CAT, K14_CMARK = 0xDFFC, b"K14C"
K14_CFG = {"old.cfg": "ROM for 1541 mode=jd1541.bin\nKernal ROM=jk.bin\n",       # bare names, as a .cfg from before step 2 holds them
           "std.cfg": "ROM for 1541 mode=1541.rom\nROM for 1581 mode=1581.rom\n",   # the drive rows' defaults before step 2
           "bad.cfg": "JiffyDOS Kernal=/Usb0/k11/jkbad.bin\n"}                     # a KERNAL without reset vector (k11_checks S4)


def k14_files(roms, stick):
    """The files of the ROM row checks in the stick's k11/ (after k11_files); the stock BASIC and character ROM bytes at the two marker places."""
    b = open(os.path.join(roms, "basic.901226-01.bin"), "rb").read()
    c = open(os.path.join(roms, "characters.901225-01.bin"), "rb").read()
    d = open(os.path.join(roms, "1541-ii.bin"), "rb").read()
    bo, co = K14_BAT - 0xA000, K14_CAT - 0xD000
    if len(b) != 8192 or len(c) != 4096 or b[bo:bo + 4] != b"\xaa" * 4:
        raise Failed("k14: the BASIC's marker place is no filler, or the character ROM is not 4 KB")
    k11 = os.path.join(stick, K11_DIR)
    longer = os.path.join(k11, K14_LONG, K14_LONGER)
    os.makedirs(longer)
    r = open(os.path.join(k11, "r1581.bin"), "rb").read()
    for where, data in ((os.path.join(k11, "k14b.bin"), b[:bo] + K14_BMARK + b[bo + 4:]), (os.path.join(k11, "k14c.bin"), c[:co] + K14_CMARK + c[co + 4:]),
                        (os.path.join(k11, "jd1541bad.bin"), d[:-4] + b"\0\0" + d[-2:]), (os.path.join(k11, "r1581bad.bin"), r[:-4] + b"\0\0" + r[-2:]),
                        (os.path.join(longer, "jd1541.bin"), open(os.path.join(k11, "jd1541.bin"), "rb").read())):
        with open(where, "wb") as f:
            f.write(data)
    for name, text in K14_CFG.items():
        with open(os.path.join(k11, name), "w") as f:
            f.write("[C64 Settings]\n" + text)
    return b[bo:bo + 4], c[co:co + 4]


# the ten rows (K15: the 1571's two): key, operation (F3's "Set as ..." too), a file of the wrong size; then the files of a bad reset vector; then a file each
# row takes
K14_ROWS = (("Kernal ROM", "c64.set_kernal_rom", "k14c.bin"), ("Basic ROM", "c64.set_basic_rom", "k14c.bin"), ("Char ROM", "c64.set_char_rom", "jk.bin"),
            ("ROM for 1541 mode", "drive.set_1541_rom", "jk.bin"), ("ROM for 1581 mode", "drive.set_1581_rom", "jd1541.bin"),
            ("JiffyDOS Kernal", "c64.set_jiffy_kernal", "jd1541.bin"), ("JiffyDOS 1541 ROM", "drive.set_jiffy_rom", "jk.bin"),
            ("JiffyDOS 1581 ROM", "drive.set_jiffy_rom1581", "jd1541.bin"), ("ROM for 1571 mode", "drive.set_1571_rom", "jd1541.bin"),
            ("JiffyDOS 1571 ROM", "drive.set_jiffy_rom1571", "jd1541.bin"))
K14_NOVEC = (("Kernal ROM", "jkbad.bin"), ("ROM for 1541 mode", "jd1541bad.bin"), ("ROM for 1581 mode", "r1581bad.bin"), ("JiffyDOS Kernal", "jkbad.bin"),
             ("JiffyDOS 1541 ROM", "jd1541bad.bin"), ("JiffyDOS 1581 ROM", "r1581bad.bin"), ("ROM for 1571 mode", "r1581bad.bin"),
             ("JiffyDOS 1571 ROM", "r1581bad.bin"))
K14_GOOD = (("Kernal ROM", "jk.bin"), ("Basic ROM", "k14b.bin"), ("Char ROM", "k14c.bin"), ("ROM for 1541 mode", "jd1541.bin"), ("ROM for 1581 mode", "r1581.bin"),
            ("JiffyDOS Kernal", "jk.bin"), ("JiffyDOS 1541 ROM", "jd1541.bin"), ("JiffyDOS 1581 ROM", "r1581.bin"), ("ROM for 1571 mode", "r1581.bin"),
            ("JiffyDOS 1571 ROM", "r1581.bin"))


def k14_checks(rest, ctl, stock):
    """S3 (step 2): the ten rows (K15: with the 1571's) are file rows, empty at the start; each set by path through REST settings.set (the row's operation) is kept and reads
    back as the path, a file of the wrong size or (KERNAL, drive ROM) without reset vector is refused with the row unchanged; Kernal, Basic and Char
    act at once, the 1541 at the drive's next reset (ue2emu's drive takes a ROM only then), the 1571 and 1581 rows are read back as rows only (the drive
    is neither here), the JiffyDOS rows at the next reset (k11_checks); "" (No file) clears a row and the built-in ROM runs again. D1: a bare name, through
    the operation and from a .cfg ("Load settings" keeps the text without the operation), is read in the own roms folder. D4: F3's operation is the
    row's, which keeps up to 127 characters (REST settings.set 63). stock: the stock bytes at the markers: KERNAL, drive ROM, BASIC, character ROM."""
    b = Bench(rest, ctl, "k14")
    stock_k, stock_d, stock_b, stock_c = stock
    usb = "/Usb0/%s/" % K11_DIR
    for key, _, _ in K14_ROWS:
        b.expect("D2 %s: empty at the start (a file row has no default)" % key, b.setting(key), "")
    for key, _, wrong in K14_ROWS:
        msg = b.op("settings.set", want_ok=False, key=key, value=usb + wrong).get("msg", "")
        b.expect("D3 %s: %s (wrong size) refused, the row unchanged" % (key, wrong), (b.setting(key), "bytes, not" in msg), ("", True))
    for key, bad in K14_NOVEC:
        msg = b.op("settings.set", want_ok=False, key=key, value=usb + bad).get("msg", "")
        b.expect("D3 %s: %s (no reset vector) refused, the row unchanged" % (key, bad), (b.setting(key), "reset vector" in msg), ("", True))
    for key, name in K14_GOOD:
        msg = b.op("settings.set", key=key, value=usb + name).get("msg", "")
        b.expect("D3 %s set by path: kept, the text is the path" % key, (b.setting(key), msg.startswith("%s is the %s" % (name, key))), (usb + name, True))
    b.expect("D3 Kernal ROM: its marker at once", b.kernal(), K11_KMARK)
    b.expect("D3 Basic ROM: its marker at once", b.basic_rom(), K14_BMARK)
    b.expect("D3 Char ROM: its marker at once", b.char_rom(), K14_CMARK)
    b.drive_reset()
    b.expect("D3 ROM for 1541 mode: its marker (the drive's next reset)", b.drive(), K11_DMARK)
    for key, _, _ in K14_ROWS:
        b.op("settings.set", key=key, value="")
        b.expect("D2 %s: \"\" (No file) clears the row" % key, b.setting(key), "")
    b.expect("D2 Kernal ROM empty: the built-in KERNAL at once", b.kernal(), stock_k)
    b.expect("D2 Basic ROM empty: the built-in BASIC at once", b.basic_rom(), stock_b)
    b.expect("D2 Char ROM empty: the built-in character ROM at once", b.char_rom(), stock_c)
    b.drive_reset()
    b.expect("D2 ROM for 1541 mode empty: the built-in drive ROM", b.drive(), stock_d)
    b.op("settings.set", key="Kernal ROM", value="jk.bin")
    b.expect("D1 Kernal ROM jk.bin (a bare name, the operation): kept as it is, its marker", (b.setting("Kernal ROM"), b.kernal()), ("jk.bin", K11_KMARK))
    b.op("settings.set", key="Kernal ROM", value="")
    b.op("settings.load_file", path=usb + "old.cfg")
    b.expect("D1 old.cfg (Load settings): the rows hold the bare names", (b.setting("ROM for 1541 mode"), b.setting("Kernal ROM")), ("jd1541.bin", "jk.bin"))
    b.drive_reset()
    b.expect("D1 old.cfg: ROM for 1541 mode jd1541.bin read in the roms folder", b.drive(), K11_DMARK)
    b.expect("D1 old.cfg: Kernal ROM before the reset (no operation ran)", b.kernal(), stock_k)
    b.reset()
    b.expect("D1 old.cfg: Kernal ROM jk.bin read in the roms folder at the reset", b.kernal(), K11_KMARK)
    b.op("settings.load_file", path=usb + "std.cfg")
    b.drive_reset()
    b.expect("D1 std.cfg: ROM for 1541 mode 1541.rom (the old default) is the built-in ROM", (b.setting("ROM for 1541 mode"), b.drive()), ("1541.rom", stock_d))
    b.expect("D1 std.cfg: ROM for 1581 mode holds 1581.rom (the old default)", b.setting("ROM for 1581 mode"), "1581.rom")
    for key in ("Kernal ROM", "ROM for 1541 mode", "ROM for 1581 mode"):
        b.op("settings.set", key=key, value="")
    b.expect("D1 Kernal ROM empty again: the built-in KERNAL", b.kernal(), stock_k)
    b.op("drive.set_1541_rom", want_ok=False, path=usb + "jk.bin")
    b.expect("D4 F3 Set as 1541 ROM refuses an 8 KB file, the row unchanged", b.setting("ROM for 1541 mode"), "")
    b.op("drive.set_1581_rom", want_ok=False, path=usb + "jd1541.bin")
    b.expect("D4 F3 Set as 1581 ROM refuses a 16 KB file, the row unchanged", b.setting("ROM for 1581 mode"), "")
    msg = b.op("drive.set_1581_rom", path=usb + "r1581.bin").get("msg", "")
    b.expect("D4 F3 Set as 1581 ROM: the row holds the file's path", (b.setting("ROM for 1581 mode"), msg.startswith("r1581.bin is the ROM for 1581 mode")),
             (usb + "r1581.bin", True))
    b.op("drive.set_1581_rom", path="")
    long_path, longer_path = usb + K14_LONG + "/jd1541.bin", usb + K14_LONG + "/" + K14_LONGER + "/jd1541.bin"
    msg = b.op("settings.set", want_ok=False, key="ROM for 1541 mode", value=long_path).get("msg", "")
    b.expect("D4 REST settings.set refuses a path of %d characters (63)" % len(long_path), (b.setting("ROM for 1541 mode"), "too long" in msg), ("", True))
    msg = b.op("drive.set_1541_rom", path=long_path).get("msg", "")
    b.expect("D4 F3 Set as 1541 ROM keeps a path of %d characters" % len(long_path), (b.setting("ROM for 1541 mode"), msg.startswith("jd1541.bin is the ROM for 1541 mode")),
             (long_path, True))
    msg = b.op("drive.set_1541_rom", want_ok=False, path=longer_path).get("msg", "")
    b.expect("D4 F3 refuses a path of %d characters, the row unchanged" % len(longer_path), (b.setting("ROM for 1541 mode"), "127 characters" in msg),
             (long_path, True))
    b.drive_reset()
    b.expect("D4 F3 Set as 1541 ROM: the file's marker", b.drive(), K11_DMARK)
    b.op("c64.set_kernal_rom", path=usb + "jk.bin")
    b.expect("D4 F3 Set as Kernal ROM: the row holds the path, the marker at once", (b.setting("Kernal ROM"), b.kernal()), (usb + "jk.bin", K11_KMARK))
    b.op("c64.set_kernal_rom", path="")
    b.op("drive.set_1541_rom", path="")
    b.drive_reset()
    b.expect("D4 both rows empty again: the built-in ROMs", (b.kernal(), b.drive()), (stock_k, stock_d))


# ---- K15: the 1571 (drive model, its disks, the GEOS 1571 RAM drive) ------------------------------------------------------------------------------
# ue2emu runs with --trx-io (BOARD), where its drive type register takes no write and reads 0 (ue2-core devices/drives.rs, S43): the drive library finds a
# 1541 only (d1541_drive.cc attach: neither multi_ nor can_1571), as on a gateware before K1.8. So what runs here is the app's side that needs no 1571: the
# row "Drive model" and the library's refusal on such a gateware, the 1571 ROM row, Create blank D71 and a .d71 refused with the reason, and the GEOS RAM
# drive of type $82 with its two sides apart. That the 1571 runs is the gateware bench's (designs/c64_kawari/sim/drive1571) and the board's (K15 S1-S3).
K15_DIR = "k15"
K15_SIDE = 174848                                                   # one side of a .d71 (683 blocks)
K15_SIDE1_AT = 700 * 256                                            # where a 1571 RAM drive keeps side 1 (Gideon's filetype_d64.cc loadMP3_st)
K15_BANK = 2                                                        # the RAM drive's first bank ($7DC7): REU byte 0x20000


def k15_files(roms, stick):
    """k15/: 1571.bin (the emulator's 1571 ROM), side2.d71 (two sides of different bytes) and geos1571.reu (a REU whose GEOS RAM drive A is a 1571 at bank 2:
    type $82 at $BB0E, $02 at $7DC7). Returns the .d71's bytes."""
    d = os.path.join(stick, K15_DIR)
    os.makedirs(d)
    shutil.copyfile(os.path.join(roms, "1571.bin"), os.path.join(d, "1571.bin"))
    img = bytes(i % 251 for i in range(K15_SIDE)) + bytes((i % 241) ^ 0x5A for i in range(K15_SIDE))
    with open(os.path.join(d, "side2.d71"), "wb") as f:
        f.write(img)
    reu = bytearray((K15_BANK << 16) + K15_SIDE1_AT + K15_SIDE)       # zeros over the drive's place too, so each load of it clears what was there
    reu[0x7DC7] = K15_BANK
    reu[0xBB0E] = 0x82
    with open(os.path.join(d, "geos1571.reu"), "wb") as f:
        f.write(reu)
    return img


def k15_reu(b, at, n=8):
    """n bytes of the REU at `at`, as the C64 sees them: its REU's DMA ($DF01-$DF0A, REU to C64, immediate) into $033C, then read from there."""
    b.basic("1poke57090,60:poke57091,3:poke57092,%d:poke57093,%d:poke57094,%d" % (at & 0xFF, (at >> 8) & 0xFF, at >> 16))
    b.basic("2poke57095,%d:poke57096,0:poke57098,0:poke57089,145" % n)
    b.basic("run")
    return base64.b64decode(b.op("machine.read_mem", address=828, length=n).get("data", ""))


def k15_checks(rest, ctl, stick, img):
    """S1 "Drive model" is Auto, drive A the 1541; on ue2emu's 1541-only drive 1571 is refused with the reason and the drive stays; S2 the 1571 ROM row (F3's
    operation) keeps the path; S3 Create blank D71 and a .d71 to mount, both needing a 1571, are refused with the reason; S6 the GEOS 1571 RAM drive:
    the menu sees its type, a .d71 goes in with side 1 at 700 blocks (read back through the C64's REU DMA), Save MP3 writes both sides in order (saved to
    the medium the menu saves to, cleared, loaded again, read back)."""
    b = Bench(rest, ctl, "k15")
    usb = "/Usb0/%s/" % K15_DIR
    b.expect("S1 Drive model: Auto at the start", b.setting("Drive model"), "Auto")
    b.expect("S1 Auto without a disk: drive A is the 1541", b.state("hw.drive_a"), "1541")
    b.op("settings.set", key="Drive model", value="1571")          # REST answers "<label>: <value>" (settings_ops.cc); the apply's message is its op's
    msg = b.op("drive.set_model", value=2).get("msg", "")
    b.expect("S1 Drive model 1571 on a drive without it (ue2emu): the library says so, drive A stays the 1541",
             (msg, b.state("hw.drive_a")), ("This gateware has no 1571.", "1541"))
    b.op("settings.set", key="Drive model", value="Auto")
    msg = b.op("drive.set_1571_rom", path=usb + "1571.bin").get("msg", "")
    b.expect("S2 F3 Set as 1571 ROM: the row holds the path", (b.setting("ROM for 1571 mode"), msg.startswith("1571.bin is the ROM for 1571 mode")),
             (usb + "1571.bin", True))
    msg = b.op("drive.create", want_ok=False, path=usb + "blank.d71", format="d71", name="").get("msg", "")
    b.expect("S3 Create blank D71 on a 1541-only drive: refused with the reason, no file",
             ("needs the 1571" in msg, os.path.exists(os.path.join(stick, K15_DIR, "blank.d71"))), (True, False))
    msg = b.op("drive.mount", want_ok=False, slot="iec:drive_a", path=usb + "side2.d71", mode="rw").get("msg", "")
    b.expect("S3 Mount a .d71 on a drive without the 1571: refused (the library's \"no disk image\"), drive A the 1541",
             (msg, b.state("hw.drive_a")), ("side2.d71 is no disk image (.d64, .g64 or .d81).", "1541"))
    b.op("reu.load", path=usb + "geos1571.reu")
    b.expect("S6 GEOS RAM drive A of type $82: the menu sees a 1571", b.state("reu.mp3.a"), "1571")
    msg = b.op("reu.load_mp3", path=usb + "side2.d71", drive=0).get("msg", "")
    b.expect("S6 Load into MP3 drv A: both sides", msg.startswith("Bytes loaded: %d " % (2 * K15_SIDE)), True)
    b.op("settings.set", key="RAM Expansion Unit", value="Enabled")
    at = K15_BANK << 16
    want = (img[:8], img[K15_SIDE:K15_SIDE + 8], bytes(8))
    b.expect("S6 the REU (the C64's DMA): side 0 at the drive's bank, side 1 at 700 blocks after it, nothing between",
             (k15_reu(b, at), k15_reu(b, at + K15_SIDE1_AT), k15_reu(b, at + K15_SIDE)), want)
    msg = b.op("machine.save_mp3", drive=0, name="k15mp3").get("msg", "")
    saved = re.match(r"Saved (\S+) \(", msg)
    b.expect("S6 Save MP3 drv A: a .d71 of both sides", (saved is not None and saved.group(1).endswith("/k15mp3.d71"), "(342 KB)" in msg), (True, True))
    b.op("reu.load", path=usb + "geos1571.reu")                      # the drive's place cleared, the file back in
    b.op("reu.load_mp3", path=saved.group(1), drive=0)
    b.expect("S6 the saved .d71 loaded again: side 0 and side 1 in their places (save took both sides in order)",
             (k15_reu(b, at), k15_reu(b, at + K15_SIDE1_AT), k15_reu(b, at + K15_SIDE)), want)
    b.op("settings.set", key="RAM Expansion Unit", value="Disabled")
    b.op("drive.set_1571_rom", path="")


# ---- K11: JiffyDOS, the ROM set (continued) -----------------------------------------------------------------------------------------------------
def k11_checks(rest, ctl, stock_k, stock_d):
    """S1-S4 and the moment (Alex 2026-12-16, T185 D3): a choice changes nothing until the menu's Reset (machine.cold_reset), not even when another
    row's live apply runs in between; after it the set runs. Standard runs the stock ROMs, JiffyDOS both files, a refused KERNAL leaves the stock
    one with the note, F3's operation refuses it, back to Standard (at the reset) the stock ROMs again. K14: the KERNAL file by its bare name in the
    core's own roms folder, the 1541 file by its path on the stick; F3 stores the path. Since K14 step 2 the row's operation refuses a KERNAL without
    reset vector, so it reaches the row from a .cfg ("Load settings" keeps the text without the operation), and the reset's check refuses it."""
    b = Bench(rest, ctl, "k11")
    op, kernal, drive, note, expect, reset = b.op, b.kernal, b.drive, b.note, b.expect, b.reset
    usb = "/Usb0/%s/" % K11_DIR
    expect("S1 Standard: KERNAL $%04X" % K11_KAT, kernal(), stock_k)
    expect("S1 Standard: drive ROM $%04X (M-R)" % K11_DAT, drive(), stock_d)
    op("settings.set", key="JiffyDOS Kernal", value="jk.bin")
    op("settings.set", key="JiffyDOS 1541 ROM", value=usb + "jd1541.bin")
    msg = op("settings.set", key="ROM Set", value="JiffyDOS").get("msg", "")
    expect("D3 ROM set JiffyDOS: the message names the reset", msg.endswith("(takes effect at the next reset)"), True)
    expect("D3 before the reset: KERNAL stock", kernal(), stock_k)
    op("settings.set", key="Kernal ROM", value="")                  # the operation of "Kernal ROM" (K14 step 2: it puts the machine's ROMs)
    op("drive.fx_misc", value=0)                                    # and the live apply of the drive rows
    expect("D3 another row's apply before the reset: KERNAL stock", kernal(), stock_k)
    expect("D3 before the reset: drive ROM stock (M-R)", drive(), stock_d)
    expect("D3 before the reset: the row In use", note(), "JiffyDOS at the next reset")
    reset()
    expect("S2 JiffyDOS after the reset: the KERNAL marker (by bare name)", kernal(), K11_KMARK)
    expect("S3 JiffyDOS after the reset: the 1541 file's marker (M-R)", drive(), K11_DMARK)
    expect("S3 the row In use", note(), "Kernal JiffyDOS, 1541 JiffyDOS, 1571 stock, 1581 stock")
    op("settings.set", want_ok=False, key="JiffyDOS Kernal", value=usb + "jkbad.bin")
    expect("K14 the row's operation refuses a KERNAL without reset vector", b.setting("JiffyDOS Kernal"), "jk.bin")
    op("settings.load_file", path=usb + "bad.cfg")
    expect("K14 bad.cfg (Load settings): the row holds the file", b.setting("JiffyDOS Kernal"), usb + "jkbad.bin")
    expect("D3 another KERNAL file, before the reset: the marker still", kernal(), K11_KMARK)
    expect("D3 the row In use: new files at the next reset", note().endswith("; new files at the next reset"), True)
    reset()
    expect("S4 a KERNAL without reset vector: the stock one runs", kernal(), stock_k)
    expect("S4 the row In use says so", note().split(",")[0], "Kernal stock (refused)")
    op("c64.set_jiffy_kernal", want_ok=False, path=usb + "jkbad.bin")
    say("k11: %-62s ok" % "S4 F3 Set as JiffyDOS Kernal refuses it")
    msg = op("c64.set_jiffy_kernal", path=usb + "jk.bin").get("msg", "")
    expect("K14 D4 F3 Set as JiffyDOS Kernal: the row holds the path", b.setting("JiffyDOS Kernal"), usb + "jk.bin")
    expect("K14 D4 F3 Set as JiffyDOS Kernal: nothing copied (the message)", msg, "jk.bin is the JiffyDOS Kernal (at the next reset)")
    reset()
    expect("S2 F3 Set as JiffyDOS Kernal, the reset: the marker", kernal(), K11_KMARK)
    op("settings.set", key="ROM Set", value="Standard")
    expect("D3 Standard chosen, before the reset: the marker still", kernal(), K11_KMARK)
    expect("D3 the row In use: Standard at the next reset", note().endswith("; Standard at the next reset"), True)
    reset()
    expect("S1 back to Standard after the reset: KERNAL", kernal(), stock_k)
    expect("S1 back to Standard after the reset: drive ROM (M-R)", drive(), stock_d)
    expect("S1 back to Standard: the row In use is empty", note(), "")


# ---- the run --------------------------------------------------------------------------------------------------------------------------
def run(args, work, state):
    """The run; `state` gets the log, the process and the control connection as they come, for finish() whatever happens."""
    man, recs, cor = read_cor(args.cor)
    cid, name, version = man["id"], man["name"], man["version"]
    say("cor: %s: %s (id %s, version %s), %d bytes, sha256 %s; records %s; record 6 %s, 7 %s, 8 %s"
        % (args.cor, name, cid, version, len(cor), hashlib.sha256(cor).hexdigest(), " ".join(str(t) for t in sorted(recs)),
           *("%d bytes" % len(recs[t]) if t in recs else "none" for t in (6, 7, 8))))
    say("work:", work)
    image = run_image(args.app, man, recs[3], work)

    roms = os.path.join(work, "roms")
    shutil.copytree(args.roms, roms)
    stick = os.path.join(work, "stick")
    core = os.path.join(stick, "cores", cid, "roms")
    os.makedirs(core)
    for src, dst in CORE_ROMS:
        shutil.copyfile(os.path.join(roms, src), os.path.join(core, dst))
    with open(os.path.join(stick, "cores", cid + ".cor"), "wb") as f:      # the bytes checked above, whatever the file holds by now
        f.write(cor)
    stock_k, stock_d = k11_files(roms, stick, core)
    stock_b, stock_c = k14_files(roms, stick)
    img71 = k15_files(roms, stick)

    base = [args.ue2emu, "run"] + BOARD + ["--firmware", image, "--roms", roms, "--c64-roms", roms]
    sd = make_sd(base, work)
    put_key(work)

    ctl_port, rest_port = free_ports(2)
    cmd = base + ["--flash", os.path.join(work, "flash.bin"), "--usb-dir", stick, "--usb-dir-work", os.path.join(work, "usbwork"),
                  "--sd", sd, "--headless", "--speed", "max", "--control", "127.0.0.1:%d" % ctl_port, "--net", "user",
                  "--hostfwd", "tcp:127.0.0.1:%d:80" % rest_port,
                  "--handover", "path=/Usb0/cores/%s.cor,core=%s,id=%s,version=%s" % (cid, name, cid, version),
                  "--max-seconds", str(args.timeout + 60)]
    say("ue2emu:", shlex.join(cmd))
    say("ports: control 127.0.0.1:%d, REST 127.0.0.1:%d -> 80" % (ctl_port, rest_port))
    log = os.path.join(work, "emu.log")
    state["log"] = log
    with open(log, "w") as f:
        t0 = time.time()
        state["proc"] = proc = subprocess.Popen(cmd, stdout=f, stderr=subprocess.STDOUT, cwd=work, start_new_session=True)
    deadline = t0 + args.timeout
    state["ctl"] = ctl = Control(ctl_port, deadline, proc)
    wait_ready(ctl, proc, Log(log), name, t0, deadline)
    rest = Rest(rest_port, deadline)
    state["lines"], state["ops"], state["states"] = export(rest)
    say("the list, %.1f s after ue2emu's start" % (time.time() - t0))
    k14_checks(rest, ctl, (stock_k, stock_d, stock_b, stock_c))
    say("k14: ROM row checks done, %.1f s after ue2emu's start" % (time.time() - t0))
    k11_checks(rest, ctl, stock_k, stock_d)
    say("k11: JiffyDOS checks done, %.1f s after ue2emu's start" % (time.time() - t0))
    k15_checks(rest, ctl, stick, img71)
    say("k15: 1571 checks done, %.1f s after ue2emu's start" % (time.time() - t0))


def finish(state):
    """Ends ue2emu (control quit, then its process group) and prints its log's key lines."""
    proc, ctl, log = state.get("proc"), state.get("ctl"), state.get("log")
    if ctl:
        ctl.close()
    if proc:
        say("ue2emu ended, exit %s" % stop_group(proc, 30))
    if log and os.path.exists(log):
        say("ue2emu log (%s), the start:" % log)
        for l in log_tail(log, 100000):
            if KEY_LINES.search(l) and not NOT_KEY.search(l):
                say("  " + l.rstrip())


def check(lines, golden):
    want = [l for l in open(golden, encoding="utf-8").read().splitlines() if l.strip() and not l.startswith("#")]
    have, gold = set(lines), set(want)
    missing, extra = sorted(gold - have), sorted(have - gold)
    say("check against %s (%d lines; the app's list %d lines):" % (golden, len(want), len(lines)))
    say("missing from the app: %d" % len(missing))
    for l in missing:
        say("  " + l)
    say("not in the golden: %d" % len(extra))
    for l in extra:
        say("  " + l)
    return not missing and not extra


def main():
    p = argparse.ArgumentParser(description="The operations and states trx64uk's application registers, read from it in ue2emu.")
    p.add_argument("--cor", required=True, help="the bundle, e.g. software/trx64uk/build/cor/trx64uk.cor")
    p.add_argument("--app", required=True, help="its app: build/app/app.elf (with symbols) or app.bin")
    p.add_argument("--ue2emu", default=UE2EMU, help="the emulator (default %(default)s)")
    p.add_argument("--roms", default=ROMS, help="the emulator's ROM folder, copied into the work directory (default %(default)s)")
    p.add_argument("--work", help="a new or empty directory for the run (default: a temporary one)")
    p.add_argument("--out", help="the list (default: stdout)")
    p.add_argument("--check", metavar="GOLDEN", help="compare the list with this one (e.g. software/trx64uk/base/ops_trx64u.txt)")
    p.add_argument("--timeout", type=int, default=300, help="seconds from ue2emu's start to the exported list (default %(default)s)")
    p.add_argument("--keep", action="store_true", help="keep the work directory")
    args = p.parse_args()
    for path, what in ((args.cor, "--cor"), (args.app, "--app"), (args.ue2emu, "--ue2emu")):
        if not os.path.isfile(path):
            p.error("%s: no file %s" % (what, path))
    for src, _ in CORE_ROMS:
        if not os.path.isfile(os.path.join(args.roms, src)):
            p.error("--roms: no %s in %s" % (src, args.roms))
    if args.check and not os.path.isfile(args.check):
        p.error("--check: no file %s" % args.check)
    if args.work:
        work = os.path.abspath(args.work)
        if os.path.exists(work) and (not os.path.isdir(work) or os.listdir(work)):
            p.error("--work: %s exists and is not an empty directory" % work)
        os.makedirs(work, exist_ok=True)
    else:
        work = tempfile.mkdtemp(prefix="emu_ops-")

    state, failed = {}, None
    try:
        try:
            run(args, work, state)
        except Failed as e:
            failed = str(e)
        except KeyboardInterrupt:
            failed = "interrupted"
        except Exception:                                          # a fault of this script: its traceback, and exit 2 (1 is the check's)
            traceback.print_exc()
            failed = "an exception in emu_ops.py (above)"
        finally:
            finish(state)
        if failed:
            say("FAILED:", failed)
            tail = log_tail(state["log"]) if "log" in state else []
            if tail:
                say("ue2emu log, the last %d lines:" % len(tail))
                for l in tail:
                    say("  " + l)
            return 2
        text = "\n".join(state["lines"]) + "\n"
        if args.out:
            with open(args.out, "w", encoding="utf-8") as f:
                f.write(text)
            say("wrote %s: %d ops, %d states" % (args.out, state["ops"], state["states"]))
        else:
            sys.stdout.write(text)
            sys.stdout.flush()
        return 1 if args.check and not check(state["lines"], args.check) else 0
    finally:
        if args.keep:
            say("kept:", work)
        else:
            shutil.rmtree(work, ignore_errors=True)


if __name__ == "__main__":
    sys.exit(main())
