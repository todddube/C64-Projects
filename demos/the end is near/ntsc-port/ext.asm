// NTSC extension code, assembled at $6c00 and appended to the decrunched image (RetroDubTRVA)
.pc = $6c00
// ---- probe delay, was $6609: one NOP more (65-cycle line instead of 63)
dly_ntsc:
        ldy #$06
!:      dey
        bne !-
        inx
        nop
        nop
        nop
        rts
// ---- replaces the tail of the PAL sync at $65ed. It starts CIA2 timer A (the NMI) 4 cycles earlier
// relative to CIA1 timer B (line counter), moving the nominal NMI arrival 4 cycles earlier so
// the jitter table (counter pages 0..15) has room for IRQ/NMI collisions. Timer B's start
// (the line lock) stays at the same cycle: pre-delay shortened by the same 4 cycles.
.label SHIFT = 0
.pc = $6c10
tail_ntsc:
        // pre: orig 125 cycles from $65ed to the write of STA $DD0E; JMP 3 + LDX 2 + loop + 2*BIT 6 + LDA 2 + STA 4 
        ldx #23
!:      dex
        bne !-
        lda #$11
        sta $dd0e       // timer A start (NMI)
        ldx #$02        // between: orig 20 cycles to the write of STA $DC0F, now 20+SHIFT
        stx $dc05
        .for (var i=0;i<((10+SHIFT)/2);i++) nop     // 20 cycles
        sta $dc0f       // timer B start (line lock)
        rts

// ---- runs before the sync (replaces JSR $6500 at $6a13): fills the pages a wrapped timer-B counter can
// jump to ($6E..$81, timer B now counts 130 cycles) with "JMP $002B" = run only the ZP tail and skip the colour writes
.pc = $6d00
init_ntsc:
        ldy #$6e
lp:     sty a1+2
        sty a2+2
        sty a3+2
        lda #$4c
a1:     sta $0002
        lda #$2b
a2:     sta $0003
        lda #$00
a3:     sta $0004
        iny
        cpy #$82
        bne lp
        jmp $6500
.pc = $6dff
        .byte 0
