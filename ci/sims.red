# Benches known to be red (Alex, 2026-12-03: "Nimm die benches aus der Pflicht Pfad", for the known red ones only). ci/sims.sh runs
# them as before and reports their verdict, but their failure does not fail the stage: Vivado, the .cor and the release go on, and the
# job's cache (PASS markers, records) is kept. A bench that fails and is not listed here still fails the stage. A listed bench that
# passes is reported as such: take it off this list in the commit that fixed it. ci/lint.sh (bits:c64_kawari) checks every name
# against ci/sims.txt.
#
# Format: <bench>|<why it is red, where its fix is tracked>
pixlayer|frame 4 lines 64, 82, 100 missing (underrun); TRX64-Ultimate's fix e50aee6 not taken (K1 §5)
kw_eeprom|exit 1 after 0 s: CI's iverilog refuses vicii.v's lumacode_p1/p2 used before their declaration (:1099, :1218) (K1 §5)
hdmi_timing|the bench predates K1.8's modes 12-15 ("a mode that is not in the table") (K1 §5)
avout|TIMEOUT after 2250 s (1500 s at 150 %) in runs 46944339525 and 46978737833 (K1 §5)
