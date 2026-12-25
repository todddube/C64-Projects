//==============================================================================
//  C64 PROJECTS DISK MENU   by RetroDubTRVA
//
//  First file on c64-projects.d81.  LOAD"*",8 then RUN (or autostart in VICE /
//  Ultimate).  Press a number: the demo is loaded with the KERNAL and started the
//  same way RUN would.  Every demo hands the machine back with RUN/STOP (a reset
//  to READY); LOAD"*",8 and RUN brings this menu back.  The Galactic Rasterbar
//  never exits by design: use RESET.
//
//  Build with  -define AUTOLOAD  to pick entry 1 by itself (for VICE tests).
//==============================================================================
BasicUpstart2(main)

.const names = List().add("kickmegademo","stardust","spritemove","hiresplasma","plasma","spritro","galactic")
.const entries = 7

.const CHROUT = $ffd2
.const GETIN  = $ffe4
.const SETNAM = $ffbd
.const SETLFS = $ffba
.const LOAD   = $ffd5
.const STUB   = $0334                   // cassette buffer: survives every demo's load

.encoding "petscii_mixed"

main:
    lda #BLACK
    sta $d020
    sta $d021
    lda #<screenText
    ldy #>screenText
    jsr print
wait:
    #if AUTOLOAD
        ldx #200                        // ~ a few seconds, then pick 1
    !:  lda $d012
        cmp #$ff
        bne *-5
        lda $d012
        cmp #$ff
        beq *-5
        dex
        bne !-
        lda #'1'
    #else
        jsr GETIN
        beq wait
    #endif
    sec
    sbc #'1'
    cmp #entries
    bcs wait
    tax
    lda nameLen,x
    pha
    lda nameLo,x
    pha
    lda nameHi,x
    tay
    pla
    tax
    pla                                 // A = length, X/Y = name
    jsr SETNAM
    lda #1
    ldx #8
    ldy #1                              // load to the address in the file header
    jsr SETLFS
    ldx #stubEnd-stubStart-1
!:  lda stubStart,x
    sta STUB,x
    dex
    bpl !-
    lda #$93
    jsr CHROUT
    jmp STUB

// this runs from $0334: the load overwrites this program
stubStart:
    lda #0
    jsr LOAD
    bcs failed
    stx $2d
    sty $2e
    jsr $a659                           // CLR, TXTPTR to the start
    jmp $a7ae                           // run it
failed:
    jmp $a474                           // READY.
stubEnd:

print:
    sta $fb
    sty $fc
    ldy #0
!:  lda ($fb),y
    beq !+
    jsr CHROUT
    iny
    bne !-
    inc $fc
    jmp !-
!:  rts

.macro Line(txt) {
    .text txt
    .byte 13
}
screenText:
    .byte 147, 8, 14                    // clear, no charset switch, lowercase off
    .byte 158                           // yellow
    Line("  c64 projects  -  retrodubtrva")
    .byte 151
    Line("  ----------------------------------")
    .byte 13
    .byte 153
    Line("  1  kickmegademo     (11 examples)")
    Line("  2  stardust         (space scroller)")
    Line("  3  spritemove       (boing balls)")
    Line("  4  hiresplasma      (open borders)")
    Line("  5  plasma           (colour plasma)")
    Line("  6  spritro          (shooter)")
    Line("  7  galactic         (never exits)")
    .byte 13
    .byte 159
    Line("  run/stop leaves a demo (reset).")
    .text "  load"
    .byte 34
    .text "*"
    .byte 34
    .text ",8 and run: back to this menu."
    .byte 13
    .byte 13
    .byte 5
    .text "  press 1 - 7"
    .byte 0

nameLo:  .fill entries, <nm(i)
nameHi:  .fill entries, >nm(i)
nameLen: .fill entries, names.get(i).size()
.function nm(i) { .return nameBase + nameOffset(i) }
.function nameOffset(i) {
    .var o = 0
    .for (var k=0; k<i; k++) .eval o = o + names.get(k).size()
    .return o
}
nameBase:
    .for (var i=0; i<entries; i++) .text names.get(i)
