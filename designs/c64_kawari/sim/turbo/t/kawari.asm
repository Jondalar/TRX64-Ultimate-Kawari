; SPDX-License-Identifier: GPL-3.0-or-later
; K1 D18: Kawari's extension registers against the turbo registers. $C0F0 bit 0: unlock Kawari first ("VIC2" into $D03F),
; bit 1: lock it at the end ($D03F bit 7). Results at $C100 (unlocked: the values in brackets), $C0FF = 1 when done.
;   $C100 $D03C after a write of $5A (port 2's address, low: $5A)        $C101 $D03C after INC $D03C ($5B; ball.prg's pattern)
;   $C102-$C104 $D030-$D032: the math unit's product $1234 x $0056 = $00061D78 ($06, $1D, $78)
;   $C105 video RAM $0100 written through port 1 ($A5), read through port 2 ($A5)
;   $C106 register overlay: colour 15's red written through port 1 ($2A), read through port 2 after INC $D03C ($2A)
;   $C107 $D07C, a mirror of $D03C ($7C)
;   $C108 $D03C, $C109 $D031 at the end (after the lock when bit 1 is set)
*=$C000
        sei
        lda $C0F0
        and #1
        beq nounl
        lda #$56                ; "VIC2"
        sta $D03F
        lda #$49
        sta $D03F
        lda #$43
        sta $D03F
        lda #$32
        sta $D03F
nounl   lda #$00                ; flags: no auto increment, no overlay, no persist
        sta $D03F
        lda #$5A
        sta $D03C
        lda $D03C
        sta $C100
        inc $D03C
        lda $D03C
        sta $C101
        lda #$12                ; operand 1 = $1234
        sta $D02F
        lda #$34
        sta $D030
        lda #$00                ; operand 2 = $0056
        sta $D031
        lda #$56
        sta $D032
        lda #$00                ; U_MULT
        sta $D033
        lda $D030
        sta $C102
        lda $D031
        sta $C103
        lda $D032
        sta $C104
        lda #$00                ; port 1 -> $0100
        sta $D039
        lda #$01
        sta $D03A
        lda #$A5
        sta $D03B
        lda #$00                ; port 2 -> $0100
        sta $D03C
        lda #$01
        sta $D03D
        lda $D03E
        sta $C105
        lda #$20                ; the register overlay
        sta $D03F
        lda #$7C                ; colour 15, red
        sta $D039
        lda #$2A
        sta $D03B
        lda #$7B
        sta $D03C
        inc $D03C
        lda $D03E
        sta $C106
        lda $D07C
        sta $C107
        lda #$00
        sta $D03F
        lda $C0F0
        and #2
        beq nolock
        lda #$80                ; lock
        sta $D03F
nolock  lda $D03C
        sta $C108
        lda $D031
        sta $C109
        lda #1
        sta $C0FF
        cli
        rts
