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
.pc = $6c0c
pass:   jmp $dd0c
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
// ---- once-per-frame NMI stretch. NTSC has 263 (odd) lines, so a 2-line (130 cycle) NMI grid slides one
// line against the raster each frame (PAL: 312 lines, never slides). Once per frame, in the bottom border,
// one NMI interval is made 3 lines (195 cycles): 131 x 130 + 65 = 17095 = exactly one NTSC frame.
// The NMI handler is only ~100 of its 130 cycles long and must have read $DD0D (the dummy read of the RTI at
// $DD0C) before the next underflow, so almost nothing may be added to the normal NMI path: the ZP code ends
// in "JMP $6C0C" (high byte permanently $6C, patched into the image) and $6C0C is "JMP $DD0C". The frame IRQ
// changes the low byte of that JMP (ZP $0032) to point at act1 for exactly two NMIs, then it points back.
// CIA2 timer A ($DD04) = the NMI, CIA1 timer B ($DC06) = the jitter counter the NMI vector jumps through;
// both are changed together (B runs 20 cycles behind A and has reloaded before the NMI tail).
// ---- NTSC frame rate: the script engine and the tune run once per frame inside the line-$F8 IRQ, so NTSC (60 Hz)
// would play them 20% too fast. Every 16th frame that block is skipped (measured: timeline PAL 107.4 s, NTSC 100.9 s unskipped, 107.6 s with k=16).
// Patched in at $67FD (LDA $0390, right after the $D011 write), so the video setup of every frame still runs.
.pc = $6c70
skip6:  dec cnt
        bne go
        lda #16
        sta cnt
        jmp $6991               // -> irq_hook: still ends the IRQ the normal way
go:     lda $0390
        jmp $6800
cnt:    .byte 16
.pc = $6c40
irq_hook:                       // replaces "LDA #$FF / STA $676F" at $6991 (end of the line-$F8 IRQ)
        lda #$ff
        sta $676f
        lda #<act1              // ONE byte store: an NMI may hit anywhere, old and new target are both valid
        sta $32
        lda #$00
        jmp $6998
act1:   ldx #$c2                // NMI k: the next interval is 195 cycles
        stx $dd04
        stx $dc06
        ldx #<act2
        stx $32
        jmp $dd0c
act2:   ldx #$81                // NMI k+1 (the long interval is running): back to 130
        stx $dd04
        stx $dc06
        ldx #$0c
        stx $32
        jmp $dd0c
.pc = $6d40
// ---- runs before the sync (replaces JSR $6500 at $6a13). PAL machine: put the original bytes back (table
// pal_tab, written by patch.py) and go on; NTSC: fill the pages a late NMI's counter can reach ($6E..$81)
// with "JMP $002B" (run only the ZP tail, skip the colour writes), then go on.
init_ntsc:
        ldx #0
        ldy #0
dl:     lda $d011               // PAL has lines 256..311: $d011 bit 7 set with $d012 >= $10. NTSC ends at 262.
        bpl dn
        lda $d012
        cmp #$10
        bcs pal
dn:     inx
        bne dl
        iny
        cpy #$20
        bne dl
        jmp ntsc
pal:    ldx #0
pl:     lda pal_tab,x
        beq pdone
        sta ps+1
        lda pal_tab+1,x
        sta ps+2
        lda pal_tab+2,x
        tay
        inx
        inx
        inx
pc:     lda pal_tab,x
ps:     sta.abs $0000
        inc ps+1
        bne pn
        inc ps+2
pn:     inx
        dey
        bne pc
        jmp pl
pdone:  jmp $6500
ntsc:   ldy #$6e
lp:     sty a1+2
        sty a2+2
        sty a3+2
        lda #$4c
a1:     sta.abs $0002
        lda #$2b
a2:     sta.abs $0003
        lda #$00
a3:     sta.abs $0004
        iny
        cpy #$82
        bne lp
        jmp $6500
.pc = $6e00
pal_tab:
        .import source "pal_tab.asm"
.pc = $6eff
        .byte 0
