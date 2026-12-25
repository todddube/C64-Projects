//==============================================================================
//  The eleven scenes. Each has
//    xxInit   main thread, behind the title card: builds screen, charset, tables
//    xxCol    main thread, just before the curtain opens: colour RAM rows 0-20
//    frame    (fvec) IRQ A, every frame while visible: keep it short
//    main     (mvec) main thread, over and over while visible: the heavy work
//    kernel   (kvec) IRQ, the scene's own raster work over rows 0-20
//  Scenes other than the two bitmaps live in VIC bank 3: screen S3 ($cc00), work area
//  WORK ($e000-$fff9), all of it built at run time.
//==============================================================================
* = $9010 "Scenes 1-6"

// scene 1's copy of the bar kernel: erases as it goes. First, so it stays in one page.
.label cpEnd  = sv+7
copperBars: BarGroups(true, false)
    cpx cpEnd
    bcs !+
    jmp copperBars.l0
!:  lda #BLACK
    sta $d021
    sta $d020
    jmp kernelOut


//--- shared helpers (main thread) ---------------------------------------------
clearS3:
    ClearScreen(S3, 0)
    rts

// A -> colour RAM rows 0-20
fillCol:
    ldx #0
!:  sta $d800,x
    sta $d900,x
    sta $da00,x
    inx
    bne !-
    ldx #CELLS-768-1
!:  sta $db00,x
    dex
    bpl !-
    rts

// msrc -> 21 row colours
rowCols:
    lda #<$d800
    sta mdst
    lda #>$d800
    sta mdst+1
    lda #0
    sta mt
!:  ldy mt
    lda (msrc),y
    ldy #39
!i: sta (mdst),y
    dey
    bpl !i-
    lda mdst
    clc
    adc #40
    sta mdst
    bcc !+
    inc mdst+1
!:  inc mt
    lda mt
    cmp #PIC_ROWS
    bne !--
    rts

nextRnd:                               // 16 bit Galois LFSR, A = random byte
    lda rnd+1
    lsr
    sta rnd+1
    ror rnd
    bcc !+
    lda rnd+1
    eor #$b4
    sta rnd+1
!:  lda rnd
    eor rnd+1
    rts

waitTick:                              // main thread: once per frame, no more
    lda mclk
!:  cmp frame
    beq !-
    lda frame
    sta mclk
    rts

// sine tables, built in the work area: dest[i] = center + amp*sin(i), one page each
.const SIN1 = WORK+$1400
.const SIN2 = WORK+$1500
.const SIN3 = WORK+$1600
.const SIN4 = WORK+$1700
.macro MkSine(amp, center, dest) {
    lda #amp
    ldx #center
    ldy #>dest
    jsr mkSine
}
mkSine:
    sta mt2                            // amplitude
    stx mt3                            // centre
    sty mdst+1
    lda #0
    sta mdst
    ldx #0
sinLoop:
    lda sinQ,x                         // A = amplitude * quarter sine / 256
    sta mt
    lda #0
    ldy #8
!:  lsr mt
    bcc !z+
    clc
    adc mt2
!z: ror
    dey
    bne !-
    adc #0                             // rounded
sinPut:
    sta mt4
    clc                                // four quarters at once
    adc mt3
    pha
    txa
    tay
    pla
    sta (mdst),y                       // i
    pha
    txa
    eor #$ff
    sec
    adc #$80
    tay
    pla
    sta (mdst),y                       // 128-i
    lda mt3
    sec
    sbc mt4
    pha
    txa
    eor #$80
    tay
    pla
    sta (mdst),y                       // 128+i
    pha
    txa
    eor #$ff
    clc
    adc #1
    tay
    pla
    sta (mdst),y                       // 256-i
    inx
    cpx #64
    bcc sinLoop
    bne !+
    lda mt2                            // the peaks
    jmp sinPut
!:  rts

// the dithered 4 colour charset (49 levels) and its two ramps
.const RAMP  = WORK+$1000              // 512 bytes: level 0-48-0, period 128
.const HUE   = WORK+$1200              // 512 bytes: screen RAM colour pairs, period 128
ditherSet:
    ldx #0
!:  .for (var i = 0; i < 2; i++) {     // two pages of characters
        lda ditherChars + i*$c0,x
        sta WORK + i*$c0,x
    }
    inx
    cpx #$c8
    bne !-
makeRamps:
    ldx #127
!:  lda rampSrc,x
    .for (var i = 0; i < 4; i++) sta RAMP + i*128,x
    lda hueSrc,x
    .for (var i = 0; i < 4; i++) sta HUE + i*128,x
    dex
    bpl !-
    rts

// one table lookup per screen cell: dest[i] = ramp[tab[i] + phase], phase in mt
.macro Cells(tab, ramp, dest) {
    lda mt
    .for (var k = 0; k < 4; k++) sta look + k*9 + 4
    ldx #CELLS/4-1
look:
    .for (var k = 0; k < 4; k++) {
        ldy tab + k*CELLS/4,x
        lda ramp,y
        sta dest + k*CELLS/4,x
    }
    dex
    cpx #$ff
    bne look
}

// the row engine: S3[r][c] = T[r][ COLV[c + ofs r] ], unrolled over the 21 rows
rowEngine:
    ldx #39
reLoop:
    .for (var r = 0; r < PIC_ROWS; r++) {
        ldy COLV,x
        lda RAMP,y
        sta S3 + r*40,x
    }
    dex
    bmi !+
    jmp reLoop
!:  rts

// scene kernels start here: X = first line this kernel can still reach
.macro KernelStart(first) {
    ldx $d012
    inx
    cpx #first
    bcs !+
    ldx #first
!:
}

// a kernel ends here: hand over to IRQ R, same interrupt
kernelOut:
    jmp irqRb

//==============================================================================
// 1  MUSIC IRQ: copper bars on a turning ring. The kernel erases each line's colour
//    right after using it, so a frame only has to draw the bars.
//==============================================================================
cpInit:
    lda #<CHARSET
    sta msrc
    lda #>CHARSET
    sta msrc+1
    lda #<WORK
    sta mdst
    lda #>WORK
    sta mdst+1
    ldx #8
    jsr copyPages
    ClearScreen(S3, $20)
    Print2x2(strCp1, S3, 5, 7)
    Print2x2(strCp2, S3, 9, 9)
    Print2x2(strCp3, S3, 13, 8)
    ldx #0
    txa
!:  sta LINEBUF,x
    inx
    bne !-
    MkSine(14, 128, SIN1)              // the ring's bobbing centre
    MkSine(54, 0, SIN2)                // its radius
    mov #$c0 : vd016                   // 38 columns: the last 8 pixels are border too
    mov16 #irqCopper : kvec
    mov16 #cpFrame : fvec
    rts
cpCol:
    lda #WHITE
    jmp fillCol

.label cpPh   = sv
.label cpKick = sv+1
.label cpGate = sv+2
.label cpBob  = sv+3
.label cpN    = sv+4
.label cpAng  = sv+5
.label cpMid  = sv+6

cpFrame:
    ldx #0                             // a gate that opens kicks the ring
    lda sidz+4
    lsr
    bcc !+
    ldx #1
!:  lda sidz+11
    lsr
    bcc !+
    inx
    inx
!:  lda sidz+18
    lsr
    txa
    bcc !+
    ora #4
!:  tax
    eor #$ff
    ora cpGate
    eor #$ff                           // new & ~old
    stx cpGate
    beq !+
    lda #15
    sta cpKick
!:  lda cpKick
    beq !+
    dec cpKick
!:  lsr
    lsr
    sec
    adc cpPh                           // 1 to 4 steps a frame
    sta cpPh
    inc cpBob
    ldx cpBob
    lda SIN1,x
    sta cpMid
    lda #$80                           // the far half first, in the dim colours
    jsr cpPass
    lda #$00
cpPass:
    sta cpSide+1
    lda #6
    sta cpN
    lda cpPh
    sta cpAng
cpBar:
    lda cpAng
    clc
    adc #64
    eor cpSide+1
    bmi cpSkip                         // this one belongs to the other pass
    ldx cpAng
    lda SIN2,x
    clc
    adc cpMid
    tax
    clc
    adc #13+9                          // the last row stays black
    cmp kend
    bcs cpSkip                         // under the curtain: the kernel would not erase it
    ldy cpN
    lda barOfs,y
cpSide:
    ora #0
    tay
    .for (var i = 0; i < 13; i++) {
        lda copper+i,y
        sta LINEBUF+i,x
    }
cpSkip:
    lda cpAng
    clc
    adc #37                            // 256/7
    sta cpAng
    dec cpN
    bpl cpBar
    rts

irqCopper:                             // whole rows of bars, all but the last one
    irqIn
    lda kend
    sec
    sbc #7                             // seam - 10: X there after the last full group
    sta cpEnd
    RowStart()
    lda rows
    cmp #2
    bcs !+
    jmp kernelOut
!:  jmp copperBars.l7
//==============================================================================
// 2  SCRIPTING: a tunnel. tunTab holds angle and depth of every cell, folded into one
//    byte by the assembler; the 6502 adds the time and looks the shade up.
//==============================================================================
tunInit:
    jsr ditherSet
    jsr clearS3
    lda #$d8
    sta vd016
    lda #BLUE
    sta $d022
    lda #LIGHT_BLUE
    sta $d023
    mov16 #tunMain : mvec
    rts
tunCol:
    lda #8+WHITE
    jmp fillCol
tunMain:
    lda frame
    sec
    sbc mclk                           // frames since the last picture
    asl
    clc
    adc sv
    sta sv
    lda frame
    sta mclk
    sec
    sbc sv+1
    cmp #250                           // ~4 s: the other tunnel
    bcc !+
    lda frame
    sta sv+1
    lda sv+2
    eor #1
    sta sv+2
!:  lda sv
    sta mt
    lda sv+2
    bne !+
    Cells(tunTab, RAMP, S3)
    rts
!:  lda #0
    sec
    sbc sv
    sta mt
    Cells(rosTab, RAMP, S3)
    rts

//==============================================================================
// 3  FUNCTIONS: 5 rows of 8 sprites. The main thread works out 25 register values per
//    row (x, y, x msb, colours); one IRQ per row writes them.
//==============================================================================
.const MUX_STEP = 33
.const MUX_LINE = 44
.label mxRow  = sv                     // IRQ: row being shown
.label mxOfs  = sv+1                   // IRQ: its offset in MUXBUF
.label mxShow = sv+2                   // buffer on screen: 0 or 125
.label mxDone = sv+3                   // main -> IRQ: the other one is finished
.label mxA    = sv+4
.label mxB    = sv+5
.label mxC    = sv+6
.label mxR    = sv+7
.label mxN    = sv+8
.label mxSway = sv+9
.label mxY    = sv+10
.label mxCol  = sv+11
.label mxAng  = sv+12
muxInit:
    jsr clearS3
    ldx #63
!:  lda ballShape,x
    sta WORK+$1000,x
    dex
    bpl !-
    ldx #31
!:  lda starChars,x
    sta WORK,x
    dex
    bpl !-
    lda #toSpritePtrOf(WORK+$1000)
    ldx #7
!:  sta S3+$3f8,x
    dex
    bpl !-
    lda #60                            // random stars in rows 0-20
    sta mt
star:
    jsr nextRnd
    sta msrc
    jsr nextRnd
    and #3
    clc
    adc #>S3
    sta msrc+1
    cmp #(>S3)+3
    bcc !+
    lda msrc                           // the last page only has 72 cells of ours
    cmp #CELLS-768
    bcs star
!:  jsr nextRnd
    and #3
    ldy #0
    sta (msrc),y
    dec mt
    bne star
    lda #$ff
    sta $d01c
    sta $d01b                          // balls behind the stars' own pixels: depth
    lda #WHITE
    sta $d025
    lda #BLACK
    sta $d026
    MkSine(110, 136, SIN1)             // ball x
    MkSine(3, 0, SIN2)                 // ball y
    MkSine(36, 36, SIN3)               // the rows' sway
    lda #125
    sta mxShow
    jsr muxMain                        // buffer 0
    lda #0
    sta mxShow
    sta mxDone
    jsr muxMain                        // buffer 1
    lda #MUX_LINE
    sta kline
    mov16 #irqMux : kvec
    mov16 #muxFrame : fvec
    mov16 #muxMain : mvec
    rts
muxCol:
    ldx #0
!:  jsr nextRnd
    and #3
    tay
    lda starCols,y
    sta $d800,x
    sta $d900,x
    sta $da00,x
    inx
    bne !-
    ldx #71
!:  jsr nextRnd
    and #3
    tay
    lda starCols,y
    sta $db00,x
    dex
    bpl !-
    rts

muxFrame:                              // before the first row: take the finished buffer
    lda mxDone
    beq !+
    lda mxShow
    eor #125
    sta mxShow
    lda #0
    sta mxDone
!:  lda mxShow
    sta mxOfs
    lda #0
    sta mxRow
    ldx #>irqMux                       // row 0 needs its room above the bars too
    lda seam_line
    cmp #MUX_LINE+39
    bcs !+
    ldx #0
!:  stx kvec+1
    rts

muxMain:
    lda mxDone                         // both buffers in use: wait for the flip
    beq !+
    rts
!:  inc mxA                            // the ring turns 1.5 steps a frame
    lda mxA
    lsr
    bcc !+
    inc mxB
!:  lda mxA
    clc
    adc mxB
    sta mxN                            // angle of ball 0, row 0
    inc mxC
    lda mxShow
    eor #125
    tax                                // X = write offset
    lda #0
    sta mxR
muxRowLoop:
    lda mxR                            // row's own swing: a slow wave down the rows
    asl
    asl
    asl
    asl
    sta mt
    asl
    adc mt
    adc mxC
    tay
    lda SIN3,y
    sta mxSway
    ldy mxR
    lda muxRowY,y
    sta mxY
    txa
    clc
    adc #17
    sta mxCol                          // where this row's colours go
    lda #8
    sta mt2
muxBall:                               // near balls get the low sprite numbers: in front.
    ldy mt2                            // The colour goes by depth, so nobody sees which
    lda mxN                            // ball is which when the order changes.
    and #31
    clc
    adc ballOrder-1,y
    sta mxAng
    tay
    tya
    clc
    adc #64
    tay
    lda SIN2,y                         // cosine: near balls hang lower
    clc
    adc mxY
    sta MUXBUF+1,x
    ldy mxAng
    lda SIN1,y
    clc
    adc mxSway
    sta MUXBUF,x
    ror mt3                            // carry = x bit 8; ball 0 ends up in bit 0
    tya
    lsr
    lsr
    lsr
    lsr
    tay
    lda ballCol,y                      // colour by depth
    ldy mxCol
    sta MUXBUF,y
    inc mxCol
    inx
    inx
    dec mt2
    bne muxBall
    lda mt3
    sta MUXBUF,x                       // the msb register, 17th
    txa
    clc
    adc #9
    tax
    lda mxN                            // next row: twisted a bit further
    clc
    adc #11
    sta mxN
    inc mxR
    lda mxR
    cmp #5
    beq !+
    jmp muxRowLoop
!:  lda #1
    sta mxDone
    rts

irqMux:
    irqIn
    ldx mxOfs
    .for (var i = 0; i < 17; i++) {
        lda MUXBUF+i,x
        sta $d000+i
    }
    .for (var i = 0; i < 8; i++) {
        lda MUXBUF+17+i,x
        sta $d027+i
    }
    lda #$ff
    sta $d015
    txa
    clc
    adc #25
    sta mxOfs
    inc mxRow
    ldx mxRow
    cpx #5
    beq !+
    lda muxLines,x
    sta tline
    clc
    adc #38                            // where its lowest ball ends
    cmp seam_line                      // rows that would reach the bars are left out
    bcs !+
    mov16 #irqMux : nvec
    jmp armNext
!:  jmp seamNext

//==============================================================================
// 4  CONVERTING GRAPHICS: the GIF's letters, one LED per pixel, 16 LEDs tall.
//    Two screens: the next step is copied, shifted by one, while the other one shows.
//==============================================================================
.const G2 = WORK+$800                  // second screen
.const G_ROW = 2
.label giSx   = sv
.label giReady= sv+1
.label giCol  = sv+2                   // pixel column in the letter, 0-15
.label giPos  = sv+3                   // letter in the text
.label giBack = sv+4                   // 0: S3 is the back screen
.label giHue  = sv+5
giInit:
    lda giCopy+2                       // left copying S3 -> G2 last time? then G2 is the back
    cmp #>(G2+G_ROW*40+1)
    beq !+                             // as assembled: the next flip makes it S3 -> G2
    lda #1
    sta giBack
    lda #toD018(G2, WORK)              // so the first picture is built in S3: show G2
    sta vd018
!:
    ldx #15
!:  lda ledChars,x
    sta WORK,x
    dex
    bpl !-
    ClearScreen(S3, 0)
    ClearScreen(G2, 0)
    mov16 #giFrame : fvec
    mov16 #giMain : mvec
    lda #$c0
    sta vd016
    rts
giCol2:
    lda #DARK_GREY
    jsr fillCol
    jmp giHues
giFrame:
    lda giSx
    sec
    sbc #3
    bcs giOk
    ldx giReady
    bne !+
    lda #0                             // the next screen is not finished: wait
    beq giOk
!:  adc #8                             // carry clear
    ldx #0
    stx giReady
    ldx giBack
    ldy giD018,x
    sty vd018
    sty $d018                          // now, not next frame: the main thread is about to
giOk:                                  // draw on the screen that was visible until here
    sta giSx
    ora #$c0
    sta vd016
    sta $d016
    rts
giD018: .byte toD018(S3, WORK), toD018(G2, WORK)
giMain:
    lda giReady
    beq !+
    rts
!:  ldx giPos                          // the next pixel column of the letter -> COLV
    lda giText,x
    cmp #$ff
    bne !+
    ldx #0
    stx giPos
    lda giText
!:  sta mt
    lda #0
    asl mt
    rol
    asl mt
    rol
    asl mt                             // code*8
    rol
    ldx giCol
    cpx #8
    bcc !+
    clc
    adc #4                             // right half: +$400
    clc
!:  adc #>CHARSET
    sta msrc+1
    sta mdst+1
    lda mt
    sta msrc
    sta mdst
    inc mdst+1                         // lower half: +$200
    inc mdst+1
    txa
    and #7
    tax
    lda bitMask,x
    sta mt
    ldy #7
!:  lda (msrc),y
    and mt
    beq !z+
    lda #1
!z: sta COLV,y
    lda (mdst),y
    and mt
    beq !z+
    lda #1
!z: sta COLV+8,y
    dey
    bpl !-
    inc giCol
    lda giCol
    cmp #16
    bne !+
    lda #0
    sta giCol
    inc giPos
!:  lda giBack
    eor #1
    sta giBack
    // the copy goes S3 -> G2 or back: flip the high bytes of its 48 addresses
    ldx #15*6
!:  lda giCopy+2,x
    eor #(>S3)^(>G2)
    sta giCopy+2,x
    lda giCopy+5,x
    eor #(>S3)^(>G2)
    sta giCopy+5,x
    lda giLast+5,x
    eor #(>S3)^(>G2)
    sta giLast+5,x
    txa
    sec
    sbc #6
    tax
    bcs !-
    ldx #0
giCopy:
    .for (var r = 0; r < 16; r++) {
        lda G2 + (G_ROW+r)*40 + 1,x
        sta S3 + (G_ROW+r)*40,x
    }
    inx
    cpx #39
    beq giLast
    jmp giCopy
giLast:
    .for (var r = 0; r < 16; r++) {
        lda COLV+r
        sta S3 + (G_ROW+r)*40 + 39
    }
    lda #1
    sta giReady
    inc giHue
giHues:                                // colours run through the letters, row by row
    lda giHue
    and #15
    tay
    ldx #0
!:  lda ledHue,y
    sta COLV+32,x
    iny
    inx
    cpx #16
    bne !-
    ldx #39
!:  .for (var r = 0; r < 16; r++) {
        lda COLV+32+r
        sta $d800 + (G_ROW+r)*40,x
    }
    dex
    bmi !+
    jmp !-
!:  rts

//==============================================================================
// 5  SCOPING: DYCP. 40 columns x 6 characters of charset, each letter drawn at its own
//    height, 16 pixels tall. The same 240 characters show three times.
//==============================================================================
Dycp: {
.label pos   = sv                      // first letter on screen
.label fx    = sv+1                    // x fine scroll 0-7
.label ph1   = sv+2
.label ph2   = sv+3
.label back  = sv+4                    // 0 / 8: charset being drawn
.label ready = sv+5
.label col   = sv+6
.label hue   = sv+7
.label rd    = sv+8                    // 16 bit
.label next16= sv+10
.label w1    = sv+11
.label w2    = sv+12
@dyInit:
    lda #0
    ldx #0
!:  .for (var p = 0; p < 16; p++) sta WORK + p*$100,x
    inx
    bne !-
    ClearScreen(S3, 255)
    lda #0                             // codes column*6 + row
    ldx #0
!:  .for (var c = 0; c < 3; c++) sta S3 + (1+c*7)*40,x
    clc
    adc #1
    .for (var c = 0; c < 3; c++) sta S3 + (2+c*7)*40,x
    adc #1
    .for (var c = 0; c < 3; c++) sta S3 + (3+c*7)*40,x
    adc #1
    .for (var c = 0; c < 3; c++) sta S3 + (4+c*7)*40,x
    adc #1
    .for (var c = 0; c < 3; c++) sta S3 + (5+c*7)*40,x
    adc #1
    .for (var c = 0; c < 3; c++) sta S3 + (6+c*7)*40,x
    adc #1
    inx
    cpx #40
    beq !+
    jmp !-
!:  lda #$c0
    sta vd016
    lda #8
    sta back
    lda #16                            // start with the text already on its way in
    sta pos
    MkSine(5, 5, SIN1)
    mov16 #dyFrame : fvec
    mov16 #dyMain : mvec
    rts
@dyCol:
    jmp hues
@dyFrame:
    lda ready
    beq !+
    lda next16
    sta vd016
    sta $d016
    lda #toD018(S3, WORK)
    ldx back
    beq !b+
    lda #toD018(S3, WORK+$800)
!b: sta vd018
    sta $d018                          // at once: the main thread draws on the other one now
    lda back
    eor #8
    sta back
    lda #0
    sta ready
!:  rts
@dyMain:
    lda ready
    beq !+
    rts
!:  lda fx                             // two pixels to the left
    sec
    sbc #2
    bcs !+
    adc #8
    inc pos
    ldx pos                            // the text is 40 letters longer than its loop
    cpx #dyTextEnd-dyText-40
    bcc !+
    ldx #0
    stx pos
!:  and #7
    sta fx
    ora #$c0
    sta next16
    lda ph1
    clc
    adc #5
    sta ph1
    lda ph2
    sec
    sbc #3
    sta ph2
    ldx fx                             // the waves follow the fine scroll, or the
    lda dyFx1,x                        // letters would hop at every character step
    clc
    adc ph1
    sta w1
    txa
    adc ph2
    sta w2
    lda #0
    sta col
column:
    ldx col
    txa                                // height = two waves along the screen
    asl
    asl
    adc col
    adc w1
    tay
    lda SIN1,y
    sta mt
    txa
    asl
    asl
    asl
    adc w2
    tay
    lda SIN1,y
    clc
    adc mt
    adc dyBaseLo,x
    sta mdst
    lda dyBaseHi,x
    adc back                           // carry from the low byte
    sta mdst+1
    txa
    clc
    adc pos
    tax
    lda dyText,x                       // glyph: menu font + code*8
    sta mt
    asl mt
    asl mt
    asl mt
    lda dyText,x
    lsr
    lsr
    lsr
    lsr
    lsr
    ora #>FONT
    sta rd+1
    lda mt
    sta rd
    ldy #0
    tya
    .for (var i = 0; i < 4; i++) {     // blank margin: the letter moves < 4 pixels
        sta (mdst),y
        iny
    }
    .for (var i = 0; i < 8; i++) {
        ldy #i
        lda (rd),y
        lsr                            // one pixel bolder than the ROM font
        ora (rd),y
        ldy #4+2*i
        sta (mdst),y
        iny
        sta (mdst),y
    }
    lda #0
    .for (var i = 0; i < 4; i++) {
        iny
        sta (mdst),y
    }
    inc col
    lda col
    cmp #40
    beq !+
    jmp column
!:  lda #1
    sta ready
    inc hue
hues:
    ldx #39
!:  txa
    clc
    adc hue
    lsr
    and #15
    tay
    lda dyHueA,y
    .for (var r = 1; r < 7; r++)  sta $d800 + r*40,x
    lda dyHueB,y
    .for (var r = 8; r < 14; r++) sta $d800 + r*40,x
    lda dyHueC,y
    .for (var r = 15; r < 21; r++) sta $d800 + r*40,x
    dex
    bpl !-
    rts
}

//==============================================================================
// 6  PSEUDOCOMMANDS: plasma. Two sines along the columns, one phase and one sideways
//    shift per row, patched into the row engine.
//==============================================================================
.label plA = sv
.label plB = sv+1
.label plC = sv+2
.label plD = sv+3
plInit:
    jsr ditherSet
    jsr clearS3
    jsr reTables
    MkSine(31, 32, SIN1)
    MkSine(11, 11, SIN2)
    mov #$d8 : vd016
    mov #BLUE : vbg
    mov #PURPLE : $d022
    mov #LIGHT_RED : $d023
    mov16 #plMain : mvec
    rts
plCol:
    lda #8+YELLOW
    jmp fillCol
reTables:                              // every row reads RAMP
    .for (var r = 0; r < PIC_ROWS; r++) mov #>RAMP : reLoop + r*9 + 5
    rts
plMain:
    lda plA
    clc
    adc #2
    sta plA
    lda plB
    sec
    sbc #3
    sta plB
    inc plC
    lda plD
    clc
    adc #3
    sta plD
    lda plA                            // columns
    sta mt
    lda plB
    sta mt2
    ldx #63
!:  ldy mt
    lda SIN1,y
    ldy mt2
    clc
    adc SIN1,y
    sta COLV,x
    lda mt
    clc
    adc #5
    sta mt
    lda mt2
    clc
    adc #3
    sta mt2
    dex
    bpl !-
    lda plC
    sta mt
    lda plD
    sta mt2
    ldx #0                             // patch the 21 rows, 9 bytes of code apart
!:  ldy mt                             // shift 0-22 columns
    lda SIN2,y
    sta reLoop+1,x
    ldy mt2                            // phase
    lda SIN1,y
    clc
    adc plC
    sta reLoop+4,x
    lda mt
    clc
    adc #7
    sta mt
    lda mt2
    clc
    adc #9
    sta mt2
    txa
    clc
    adc #9
    tax
    cpx #PIC_ROWS*9
    bne !-
    jmp rowEngine

scenesA:
.errorif scenesA > $a000, "scenes 1-6 run into the camel"

* = $5a00 "Scenes 7-8"                 // the unused part of the menu font
//==============================================================================
// 7  PREPROCESSOR: fire. Every cell is the average of four below it, minus a little.
//==============================================================================
fiInit:
    jsr ditherSet
    jsr clearS3
    mov #$d8 : vd016
    #if BLUEFIRE
        mov #BLUE : $d022
        mov #LIGHT_BLUE : $d023
    #else
        mov #RED : $d022
        mov #ORANGE : $d023
    #endif
    mov16 #fiMain : mvec
    rts                                // it catches while the curtain opens
fiCol:
    #if BLUEFIRE
        lda #8+WHITE
    #else
        lda #8+YELLOW
    #endif
    jmp fillCol
fiMain:
    ldx #39                            // embers: rows 21 and 22, under the curtain's edge
!:  jsr nextRnd
    and #63
    tay
    lda embers,y
    sta S3+21*40,x
    sta S3+22*40+1,x
    dex
    bpl !-
    ldx #0
!:  .for (var k = 0; k < 4; k++) {
        .var c = S3 + k*CELLS/4
        lda c+39,x
        clc
        adc c+40,x
        adc c+41,x
        adc c+80,x
        lsr
        lsr
        tay
        lda cool,y
        sta c,x
    }
    inx
    cpx #CELLS/4
    beq !+
    jmp !-
!:  rts

//==============================================================================
// 8  LIBRARIES: tech-tech. Four charsets hold the logo 0, 8, 16 and 24 pixels further
//    right; every raster line picks one ($d018) and adds 0-7 pixels ($d016).
//==============================================================================
.const T16 = WORK+$400                 // $d016 per phase, 512 bytes
.const T18 = WORK+$c00                 // $d018 per phase, 512 bytes
teInit:
    ldx #0
    txa
!:  .for (var p = 0; p < 4; p++) {     // the four charsets, logo part
        .for (var q = 0; q < 4; q++) sta WORK + p*$800 + q*$100,x
    }
    inx
    bne !-
!:  .for (var q = 0; q < 4; q++) {
        lda logo + q*248,x
        .for (var p = 0; p < 4; p++) sta WORK + p*$800 + p*8 + q*248,x
    }
    inx
    cpx #248
    beq !+
    jmp !-
!:  ldx #0
!:  lda swing,x
    and #7
    ora #$c0
    sta T16,x
    sta T16+$100,x
    lda swing,x
    lsr
    lsr
    lsr
    tay
    lda teD018,y
    sta T18,x
    sta T18+$100,x
    inx
    bne !-
    ClearScreen(S3, 124)               // a blank character
    ldx #30
!:  txa
    .for (var r = 0; r < 4; r++) {
        .for (var c = 0; c < 3; c++) sta S3 + (2+c*6+r)*40 + 4,x
        .if (r < 3) {
            clc
            adc #31
        }
    }
    dex
    bpl !-
    mov16 #irqTech : kvec
    mov16 #teFrame : fvec
    rts
teCol:
    lda #<teRows
    sta msrc
    lda #>teRows
    sta msrc+1
    jmp rowCols
techBack:
* = techSpace "Scene 8 kernel"
// The same idea as the bar kernel: line L+1's pair is written at the end of line L.
// A badline has no time to look its pair up, so line 7 of each group fetches two.
.label teZ16 = sv+2
.label teZ18 = sv+3
.label teEnd = sv+4
.macro TechLine(delay) {
    WaitLine()
    Burn(delay)
t:  lda T16,x
    ldy T18,x
    sta $d016
    sty $d018
    inx
}
irqTech:
    irqIn
    lda kend
    sec
    sbc #7
    sta teEnd
    RowStart()
    lda rows
    cmp #2
    bcs !+
    jmp kernelOut
!:  jmp tech7
teFrame:
    lda sv
    clc
    adc #2
    sta sv
    sec                                // tables are indexed with the raster line
    sbc #51-2
    tay
    lda #>T16
    sbc #0
    .var spots = List().add(tech1.t, tech2.t, tech3.t, tech4.t, tech5.t, tech6.t, tech7t)
    .for (var n = 0; n < spots.size(); n++) {
        sty spots.get(n)+1
        sty spots.get(n)+4
        sta spots.get(n)+2
    }
    tax
    clc
    adc #>(T18-T16)
    .for (var n = 0; n < spots.size(); n++) sta spots.get(n)+5
    iny                                // one line further on
    sty tech7p+1
    sty tech7p+6
    bne !+
    inx
!:  stx tech7p+2
    txa
    clc
    adc #>(T18-T16)
    sta tech7p+7
    rts
    .errorif * > $0c00, "scene 8's kernel needs its own page"
* = $0c00 "Scene 8 kernel lines"
tech0:
    WaitLine()
    lda teZ16
    sta $d016
    lda teZ18
    sta $d018
    inx
tech1: TechLine(31)
tech2: TechLine(39)
tech3: TechLine(39)
tech4: TechLine(39)
tech5: TechLine(39)
tech6: TechLine(39)
tech7: WaitLine()
    Burn(23)
tech7p:
    lda T16,x
    sta teZ16
    lda T18,x
    sta teZ18
tech7t:
    lda T16,x
    ldy T18,x
    sta $d016
    sty $d018
    inx
    cpx teEnd
    bcs !+
    jmp tech0
!:  jmp kernelOut

.errorif * > TUNE, "scene 8 kernel runs into the tune"

* = techBack "Scenes 9-11"
//==============================================================================
// 9  PSID IMPORT: a spectrum analyser. The pitch of each voice picks the columns, its
//    gate the energy; the row engine turns 40 heights into bars and their reflection.
//==============================================================================
.const EQT = WORK+$1400                // bar characters by height, 256 bytes
.const EQM = WORK+$1500                // the same for the reflection
.label eqOld = sv+4                    // last control register per voice
eqInit:
    jsr clearS3
    ldx #0
!:  lda eqChars,x
    sta WORK,x
    inx
    cpx #18*8
    bne !-
    ldx #0
!:  lda #0                             // clamp(i-128, 0, 8) and clamp((i-128)/2, 0, 8)+9
    sta mt
    lda #9
    sta mt2
    txa
    bpl eqSet
    and #127
    pha
    cmp #8
    bcc !l+
    lda #8
!l: sta mt
    pla
    lsr
    cmp #8
    bcc !l+
    lda #8
!l: clc
    adc #9
    sta mt2
eqSet:
    lda mt
    sta EQT,x
    lda mt2
    sta EQM,x
    inx
    bne !-
    lda #0
    ldx #63
!:  sta COLV,x
    dex
    bpl !-
    .for (var r = 0; r < PIC_ROWS; r++) {
        mov #64 : reLoop + r*9 + 1
        .if (r >= 1 && r <= 14) {
            mov #128-8*(14-r) : reLoop + r*9 + 4
            mov #>EQT : reLoop + r*9 + 5
        }
        .if (r >= 15 && r <= 19) {
            mov #128-16*(r-15) : reLoop + r*9 + 4
            mov #>EQM : reLoop + r*9 + 5
        }
        .if (r == 0 || r == 20) {
            mov #0 : reLoop + r*9 + 4
            mov #>EQT : reLoop + r*9 + 5
        }
    }
    mov16 #eqMain : mvec
    rts
eqCol:
    lda #<eqRows
    sta msrc
    lda #>eqRows
    sta msrc+1
    jmp rowCols

// raise COLV[y] to at least A
.macro EqLift(d, amount) {
    lda mt
    .if (amount > 0) {
        sec
        sbc #amount
        bcs !+
        lda #0
    }
!:  cmp COLV+4+d,y
    bcc !+
    sta COLV+4+d,y
!:
}
eqMain:
    jsr waitTick
    ldx #63                            // everything falls
!:  lda COLV,x
    sec
    sbc #3
    bcs !+
    lda #0
!:  sta COLV,x
    dex
    bpl !--
    ldx #2
eqVoice:
    ldy voiceOfs,x
    lda sidz+4,y                       // control register
    pha
    eor eqOld,x
    sta mt2                            // bits that changed
    pla
    sta eqOld,x
    lsr
    bcs !+
    jmp eqNext                         // gate closed: let it fall
!:
    lsr mt2
    bcc !+
    lda #108                           // a new note
    bne eqHit
!:  jsr nextRnd                        // held: shimmer
    and #31
    clc
    adc #44
    ldy voiceOfs,x
eqHit:
    sta mt
    lda sidz+4,y
    bmi eqNoise
    lda sidz+1,y
    bne !+
    jmp eqNext                         // silent voice
!:    cmp #224
    bcc !+
    lda #223
!:  tay
    lda logCol,y
    jmp eqAt
eqNoise:
    jsr nextRnd                        // drums: anywhere in the upper half
    and #15
    clc
    adc #20
eqAt:
    tay
    EqLift(0, 0)
    EqLift(-1, 14)
    EqLift(1, 14)
    EqLift(-2, 36)
    EqLift(2, 36)
    EqLift(5, 44)                      // the octave above
    EqLift(4, 64)
    EqLift(6, 64)
eqNext:
    dex
    bmi !+
    jmp eqVoice
!:
    ldx #39                            // shift the window: the engine reads COLV+0..39
!:  lda COLV+4,x
    sta COLV+64,x
    dex
    bpl !-
    jmp rowEngine
voiceOfs: .byte 0, 7, 14

//==============================================================================
// 10  KOALA IMPORT: the picture under water. A 0-3 pixel sine in $d016, per line.
//==============================================================================
.const KOA_SPR = WORK+$1b00             // bouncing shapes, behind the bitmap
koInit:
    lda #<WORK                         // unpacked into bank 3
    sta mdst
    lda #>WORK
    sta mdst+1
    lda #<koaBitmap
    ldx #>koaBitmap
    jsr unpack
    lda #<S3
    sta mdst
    lda #>S3
    sta mdst+1
    lda #<koaScreen
    ldx #>koaScreen
    jsr unpack
    ldx #191                           // the bouncing shapes as well
!:  lda SPR_B1-1,x
    sta KOA_SPR-1,x
    dex
    bne !-
    lda SPR_B1+191
    sta KOA_SPR+191
    ldx #3
!:  lda spritePtrs,x
    clc
    adc #toSpritePtrOf(KOA_SPR)-SPR_PTR
    sta S3+$3f8,x
    dex
    bpl !-
    mov #$d3 : vd016
    mov #$3b : vd011
    mov #picture.getBackgroundColor() : vbg
    mov16 #irqWater : kvec
    mov16 #koFrame : fvec
    rts
koCol:
    lda #<$d800
    sta mdst
    lda #>$d800
    sta mdst+1
    lda #<koaColour
    ldx #>koaColour
    jmp unpack
koFrame:
    inc sv
    bne !+
    inc sv+1
!:  lda sv+1                           // strength: 16 steps of 32 frames
    sta tmp
    lda sv
    lsr tmp
    ror
    lsr
    lsr
    lsr
    lsr
    and #15
    tax
    lda waterAmp,x
    tax
    lda sv
    and #63
    clc
    adc waterLo,x
    sta water+1
    lda waterHi,x
    adc #0
    sta water+2
    rts
irqWater:
    irqIn
    KernelStart(51)
water:
    lda ripple,x
!w: cpx $d012
    bne !w-
    sta $d016
    inx
    cpx kend
    bcc water
    jmp kernelOut
waterLo: .fill 4, <(ripple + i*232 - 51)
waterHi: .fill 4, >(ripple + i*232 - 51)
waterAmp: .byte 3, 2, 2, 1, 1, 0, 0, 0, 0, 0, 0, 1, 1, 2, 3, 3

//==============================================================================
// 11  FLOYD-STEINBERG: the camel bitmap never changes; its colours flow in rings.
//==============================================================================
.const ringTab2 = WORK+$1800
caInit:
    jsr makeRamps
    lda #<ringStash
    sta msrc
    lda #>ringStash
    sta msrc+1
    lda #<ringTab2
    sta mdst
    lda #>ringTab2
    sta mdst+1
    lda #$34                           // the table waits in the RAM under I/O
    sta $01
    ldx #4
    jsr copyPages
    lda #$35
    sta $01
    lda #$01
    sta vbank
    mov #toD018(CAM_SCR, CAM_BMP) : vd018
    mov #$3b : vd011
    mov16 #caMain : mvec
caMain:
    jsr waitTick
    lda #0
    sec
    sbc frame
    sta mt
    Cells(ringTab2, HUE, CAM_SCR)
    rts
caCol:
    rts
.errorif * > $6000, "scenes 7-11 run into the 3D scenes"
