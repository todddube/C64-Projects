//==============================================================================
//  The two bonus scenes, both over water:
//   12  FIREWORKS  shells of 48 sparks: 24 directions, points of a sphere or of a tilted ring,
//                  two sparks at the same height for each. Every spark is drawn a second
//                  time, upside down and half as tall, in the water.
//                  A flight depends on nothing but the shell's age, so the eraser just
//                  flies it again FW_TRAIL steps later: long trails, and no list of them.
//   13  THE CUBE   real-time 3D: rotation about two axes, perspective, hidden faces,
//                  dithered light on every face, double buffered, and its mirror image.
//  The water is one raster IRQ every four lines that moves $d016 (irqRipple).
//  Both use zero page $80-$f7, which neither the engine nor the tunes touch.
//==============================================================================

* = $6000 "Bonus scenes"
//------------------------------------------------------------------------------
// RLE: 0 = end, 1-127 = run (count, value), 129-255 = count-128 literal bytes
//------------------------------------------------------------------------------
.function rle(b) {
    .var r = List()
    .var i = 0
    .while (i < b.size()) {
        .var j = i
        .while (j < b.size() && j-i < 127 && b.get(j) == b.get(i)) .eval j++
        .if (j-i >= 3) {
            .eval r.add(j-i, b.get(i))
            .eval i = j
        } else {
            .var k = i
            .var go = true
            .while (go) {
                .eval k++
                .if (k >= b.size() || k-i >= 127) .eval go = false
                else .if (k+2 < b.size() && b.get(k) == b.get(k+1) && b.get(k) == b.get(k+2)) .eval go = false
            }
            .eval r.add(128+k-i)
            .for (var n = i; n < k; n++) .eval r.add(b.get(n))
            .eval i = k
        }
    }
    .eval r.add(0)
    .return r
}

unpack:                                // A/X = packed data, mdst = where to
    sta msrc
    stx msrc+1
unNext:
    ldy #0
    lda (msrc),y
    beq unDone
    bmi unLit
    sta mt
    iny
    lda (msrc),y
    ldy mt
!:  dey
    sta (mdst),y
    bne !-
    ldx #2                             // source used, mt = bytes made
unStep:
    lda mt
    clc
    adc mdst
    sta mdst
    bcc !+
    inc mdst+1
!:  txa
    clc
    adc msrc
    sta msrc
    bcc unNext
    inc msrc+1
    bne unNext
unLit:
    and #127
    sta mt
    tax
    tay
!:  lda (msrc),y                       // literals sit one byte further on: copy mt..1
    dey
    sta (mdst),y
    bne !-
    inx
    bne unStep
unDone:
    rts

//------------------------------------------------------------------------------
// The water. At line rpFirst: new charset and colours (written at the end of the line
// above it), then every 4 lines a new x scroll. The swell grows towards the viewer.
//------------------------------------------------------------------------------
.label rpFirst = $f0                   // a badline: 51 + 8*row
.label rpD018  = $f1
.label rpD021  = $f2
.label rpD022  = $f3
.label rpBase  = $f5                   // $d016 without the scroll
.label rpN     = $f6
.label rpPhase = $f7

rippleOn:                              // A = first water line
    sta rpFirst
    sec
    sbc #2
    sta kline
    rts
rippleFrame:                           // every frame: is any water above the curtain?
    inc rpPhase
    lda #0
    sta rpN
    ldx #>irqWaterline
    lda rpFirst
    clc
    adc #12
    cmp seam_line
    bcc !+
    ldx #0
!:  stx kvec+1
    lda #<irqWaterline
    sta kvec
    rts

irqWaterline:
    irqIn
    ldx rpFirst
    dex
    dex
!:  cpx $d012                          // until line rpFirst-1
    bcs !-
    pause #42                          // the three writes land in cycles 56 to 6
    lda rpD018
    ldx rpD021
    ldy rpD022
    sta $d018
    stx $d021
    sty $d022
    lda rpFirst
    jmp rippleNext
irqRipple:
    irqIn
    lda rpPhase                        // two waves of different length, by line group
    lsr
    lsr
    clc
    adc rpN
    adc rpN
    adc rpN
    and #15
    ldx rpN
    cpx #5
    bcc !+
    ora #16
!:  tax
    lda swell,x
    ora rpBase
    sta $d016
    inc rpN
    lda tline
rippleNext:
    clc
    adc #4
    sta tline
    adc #3
    cmp kend
    bcs !+
    mov16 #irqRipple : nvec
    jmp armNext
!:  jmp seamNext
swell:  .fill 16, round(3 + 1.2*sin(toRadians(i*360/16)))
        .fill 16, round(3 + 2.8*sin(toRadians(i*360/16)))

//==============================================================================
// 12  FIREWORKS. Units of 2x2 pixels: x 0-159, y 0-55 above the water line.
//     A shell's whole life is three tables over its age: radius, height, colour. A step
//     builds the 16 multiples of the radius, and a spark is then two lookups and adds.
//==============================================================================
.const FW_PAIRS = 24
.const FW_LIFE = 84                    // 20 steps of rocket, 50 of shell, 14 of fading trails
.const FW_UP = 20
.const FW_TRAIL = 14                   // steps a spark's track stays alight
.label fwT    = $80                    // age, per shell
.label fwX    = $82
.label fwY    = $84
.label fwKind = $86
.label fwB    = $88                    // the shell being drawn
.label fwAge  = $89                    // the age this pass draws or erases
.label fwCx   = $8a
.label fwCy   = $8b
.label fwDirI = $8c
.label fwRow  = $8d
.label fwI    = $8e
.label fwM    = $8f
.label fwP    = $90                    // pointers
.label fwQ    = $92
.label fwC    = $94
.label fwOfsL = $96
.label fwOfsH = $97
.label fwSp   = $98                    // colour rows, sky and water
.label fwSq   = $9a
.label fwHue  = $9c                    // two colours, sky and water
.label fwHueW = $9e
.label fwOff  = $a0                    // 32 offsets: 0..15 x radius, and their negatives
.label fwRl   = $c0
.label fwRh   = $c1
.label fwAl   = $c2
.label fwAh   = $c3
.label fwLast = $c4
.label fwDir  = $c5
.label fwInk  = $d6
.label fwInkW = $d7

fwInit:
    lda #0                             // bitmap
    tax
!:  .for (var p = 0; p < 27; p++) sta WORK + p*$100,x
    inx
    bne !-
    lda #WHITE<<4                      // sky black, water blue
    ldx #0
!:  sta S3,x
    sta S3+$100,x
    inx
    bne !-
    ldx #14*40-512-1
!:  sta S3+512,x
    dex
    bpl !-
    lda #(LIGHT_BLUE<<4) | BLUE
    ldx #0
!:  sta S3+14*40,x
    sta S3+21*40-256,x
    inx
    bne !-
    jsr fwCity
    lda #$3b
    sta vd011
    lda #$c3
    sta vd016
    lda #$c0
    sta rpBase
    lda #toD018(S3, WORK)
    sta rpD018
    lda #0
    sta rpD021
    lda #FIRST_LINE+14*8
    jsr rippleOn
    ldx #1
!:  stx fwB
    jsr fwNew
    dex
    bpl !-
    lda #0                             // the second shell half a life ahead
    sta fwT
    lda #FW_LIFE/2
    sta fwT+1
    mov16 #rippleFrame : fvec
    mov16 #fwMain : mvec
fwCol:
    rts

fwNew:                                 // a new shell for X
    lda #0
    sta fwT,x
    jsr nextRnd
    and #63
    clc
    adc #48
    sta fwX,x
    jsr nextRnd
    and #7
    clc
    adc #14
    sta fwY,x
    jsr nextRnd
    and #3
    sta fwKind,x
    rts

// city lights along the shore (rows 12-13), and their short reflection (row 14)
fwCity:
    lda #39
    sta fwI
cityCol:
    lda fwI
    asl
    asl
    asl
    sta mdst                           // column*8
    lda #0
    rol
    sta mt
    ldx #15
cityLine:
    txa
    and #3
    cmp #1
    bne cityNext
    txa                                // line 0 = roof of the tallest house
    eor #15
    ldy fwI
    cmp skyline,y
    bcs cityNext
    jsr nextRnd                        // some windows are lit
    sta fwM
    jsr nextRnd
    and fwM
    and #$6c
    sta fwM
    txa
    cmp #8                             // row 12 or 13
    and #7
    tay
    lda #>(WORK+12*320)
    bcc !+
    lda #>(WORK+13*320)
!:  clc
    adc mt
    sta mdst+1
    lda mdst                           // low bytes of the rows: $00 and $40
    pha
    cpx #8
    bcc !+
    adc #<(WORK+13*320)-1              // carry set
    sta mdst
    bcc !+
    inc mdst+1
!:  lda fwM
    sta (mdst),y
    pla
    sta mdst
    pha
    txa                                // mirrored, half as tall
    eor #15
    lsr
    tay
    lda #>(WORK+14*320)
    clc
    adc mt
    sta mdst+1
    lda mdst
    clc
    adc #<(WORK+14*320)
    sta mdst
    bcc !+
    inc mdst+1
!:  lda fwM
    sta (mdst),y
    pla
    sta mdst
cityNext:
    dex
    bpl cityLine
    ldx fwI                            // colours: warm windows, one house at a time
    lda skyline,x
    and #3
    tay
    lda cityHue,y
    sta S3+12*40,x
    sta S3+13*40,x
    ora #BLUE
    sta S3+14*40,x
    dec fwI
    bmi !+
    jmp cityCol
!:
    ldx #30                            // stars
!:  jsr nextRnd
    sta mdst
    jsr nextRnd
    and #7
    clc
    adc #>WORK
    sta mdst+1
    ldy #0
    lda #$10
    sta (mdst),y
    dex
    bne !-
    rts

fwMain:                                // a step every second frame, or as fast as it goes
    lda frame
    sec
    sbc fwLast
    cmp #2
    bcs !+
    rts
!:  lda frame
    sta fwLast
    ldx #1
!:  stx fwB
    jsr fwShell
    ldx fwB
    inc fwT,x
    lda fwT,x
    cmp #FW_LIFE
    bcc !n+
    jsr fwNew
!n: dex
    bpl !-
    rts

// a spark at (fwC, X): sky and water, and when drawing its two colour cells
.macro FwPlot(erase) {
    lda fwC
    and #$fc
    asl
    sta fwOfsL
    lda #0
    rol
    sta fwOfsH
    lda fwOfsL
    clc
    adc plLo,x
    sta fwP
    lda fwOfsH
    adc plHi,x
    sta fwP+1
    lda fwOfsL
    clc
    adc rlLo,x
    sta fwQ
    lda fwOfsH
    adc rlHi,x
    sta fwQ+1
    lda fwC
    and #3
    tay
    lda fwMask,y
    .if (erase) eor #$ff
    sta fwM
    ldy #0
    .if (erase) {
        and (fwP),y
        sta (fwP),y
        lda fwM
        and (fwQ),y
        sta (fwQ),y
        iny
        lda fwM
        and (fwP),y
        sta (fwP),y
    } else {
        ora (fwP),y
        sta (fwP),y
        iny
        sta (fwP),y
        dey
        lda fwM
        ora (fwQ),y
        sta (fwQ),y
        lda fwC
        lsr
        lsr
        tay
        lda fwInk
        sta (fwSp),y
        lda fwInkW
        sta (fwSq),y
    }
}
// all sparks of shell fwB at age fwAge (fwSetup has been called)
.macro FwSparks(erase) {
    ldy #FW_PAIRS-1
    bne spark
skip:
    ldy fwI
    dey
    bpl spark
    rts
spark:
    sty fwI
    .if (!erase) {
        lda fwAge
        cmp #FW_LIFE-FW_TRAIL-16       // dying: the sparks crackle
        bcc !+
        adc fwI
        and #3
        beq skip
    !:  tya
    } else tya
    ora fwDir
    sta fwDirI
    tay
    ldx fwDirY,y
    lda fwOff,x
    clc
    adc fwCy
    cmp #48                            // above the houses only; "negative" is out too
    bcs skip
    sta fwRow
    ldx fwDirX,y                       // x needs no check: 48-111, and a radius below 40
    lda fwOff,x
    clc
    adc fwCx
    sta fwC
    ldx fwRow
    .if (!erase) {
        ldy #0
        lda fwI
        cmp #16
        bcc !+
        iny
    !:  lda fwHue,y
        sta fwInk
        lda fwHueW,y
        sta fwInkW
        lda scLo,x
        sta fwSp
        lda scHi,x
        sta fwSp+1
        lda rcLo,x
        sta fwSq
        lda rcHi,x
        sta fwSq+1
    }
    FwPlot(erase)
    ldy fwDirI                         // the other spark at this height
    ldx fwDirX2,y
    lda fwOff,x
    clc
    adc fwCx
    sta fwC
    ldx fwRow
    FwPlot(erase)
    ldy fwI
    dey
    bmi !+
    jmp spark
!:  rts
}

fwShell:                               // X = shell: erase the end of the trails, draw the tips
    lda fwT,x
    sec
    sbc #FW_TRAIL
    bcc !+
    jsr fwSetup
    jsr fwEraser
!:  ldx fwB
    lda fwT,x
    cmp #FW_LIFE-FW_TRAIL
    bcc !+
    rts
!:  jsr fwSetup
    FwSparks(false)
fwEraser:
    FwSparks(true)

fwSetup:                               // A = age, X = shell: centre, colours, radius
    sta fwAge
    tay
    lda fwRadL,y
    sta fwRl
    lda fwRadH,y
    sta fwRh
    lda fwX,x
    sta fwCx
    lda fwY,x
    clc
    adc fwFall,y
    sta fwCy
    tya                                // colour: kind*16 + age/8
    lsr
    lsr
    lsr
    sta mt
    lda fwKind,x
    asl
    asl
    asl
    asl
    ora mt
    tay
    lda fwHues,y
    sta fwHue
    ora #BLUE
    sta fwHueW
    tya
    eor #16                            // the partner's colour for the last 8 pairs
    tay
    lda fwHues,y
    sta fwHue+1
    ora #BLUE
    sta fwHueW+1
    lda fwKind,x                       // sphere or ring
    lsr
    lda #0
    ror
    lsr
    lsr
    sta fwDir                          // 0 or 32
    lda #0                             // multiples of the radius
    sta fwAh
    lda #$80
    sta fwAl
    ldx #0
!:  lda fwAh
    sta fwOff,x
    eor #$ff
    clc
    adc #1
    sta fwOff+16,x
    lda fwAl
    clc
    adc fwRl
    sta fwAl
    lda fwAh
    adc fwRh
    sta fwAh
    inx
    cpx #16
    bne !-
    rts

fwMask: .byte $c0, $30, $0c, $03
plLo:   .fill 48, <(WORK + (i>>2)*320 + (i&3)*2)
plHi:   .fill 48, >(WORK + (i>>2)*320 + (i&3)*2)
rlLo:   .fill 48, <(WORK + (14+((55-i)>>3))*320 + ((55-i)&7))
rlHi:   .fill 48, >(WORK + (14+((55-i)>>3))*320 + ((55-i)&7))
scLo:   .fill 48, <(S3 + (i>>2)*40)
scHi:   .fill 48, >(S3 + (i>>2)*40)
rcLo:   .fill 48, <(S3 + (14+((55-i)>>3))*40)
rcHi:   .fill 48, >(S3 + (14+((55-i)>>3))*40)
// radius/15 by age, 8.8: a tight ball of sparks going up, then a burst slowed by the air
.function fwRad(t) {
    .if (t < FW_UP) .return 26
    .return round(256*32/15*(1-exp(-(t-FW_UP+1.5)/13)))
}
fwRadL: .fill FW_LIFE, <fwRad(i)
fwRadH: .fill FW_LIFE, >fwRad(i)
// height below the burst point by age: the rocket slows as it climbs, the sparks sink
.function fwDrop(t) {
    .if (t < FW_UP) .return round(38*pow(1-t/FW_UP, 2))
    .return round(14*pow((t-FW_UP)/64, 2))
}
fwFall: .fill FW_LIFE, fwDrop(i)
// directions as offsets into fwOff: 0-15, +16 = negative
.function fwLevel(v) { .return round(abs(v)*15) + (v < 0 ? 16 : 0) }
.function fwSphere(k, c) {             // c: 0, 2 the two x, 1 the common y. A sphere seen flat
    .var i = mod(k*7, 24)              // shuffled: the last 8 pairs have the other colour
    .var y = 0.97 - 1.94*i/23
    .if (c == 1) .return y
    .return sqrt(1-y*y)*cos(i*2.39996 + c*0.95)
}
.const FW_TILT = atan2(0.42, 0.306)
.function fwRing(i, c) {               // 32 on a tilted ring, 16 on a small circle in it
    .if (i >= 16) {
        .var b = (i-16+0.5)*PI/8
        .if (c == 1) .return 0.42*cos(b)
        .return c == 0 ? 0.42*sin(b) : -0.42*sin(b)
    }
    .var a = (i+0.5)*PI/16 - PI/2 - FW_TILT
    .if (c == 2) .eval a = PI - a - 2*FW_TILT
    .if (c == 1) .return 0.42*cos(a) + 0.306*sin(a)
    .return 0.9*cos(a) - 0.143*sin(a)
}
.macro FwDirs(c) {
    .fill 32, i < 24 ? fwLevel(fwSphere(i, c)) : 0
    .fill 24, fwLevel(fwRing(i, c))
}
fwDirX:  FwDirs(0)
fwDirX2: FwDirs(2)
fwDirY:  FwDirs(1)
fwHues:                                // by kind and age/8, as screen RAM high nibbles
    .var fwPal = List()
    .eval fwPal.add(List().add(ORANGE,ORANGE, WHITE,WHITE,YELLOW,YELLOW,ORANGE,ORANGE,RED,BROWN,BROWN))
    .eval fwPal.add(List().add(ORANGE,ORANGE, WHITE,CYAN,CYAN,LIGHT_BLUE,LIGHT_BLUE,CYAN,LIGHT_BLUE,PURPLE,PURPLE))
    .eval fwPal.add(List().add(ORANGE,ORANGE, WHITE,LIGHT_GREEN,LIGHT_GREEN,LIGHT_GREEN,GREEN,YELLOW,GREEN,GREEN,DARK_GREY))
    .eval fwPal.add(List().add(ORANGE,ORANGE, WHITE,LIGHT_RED,LIGHT_RED,PURPLE,LIGHT_RED,WHITE,PURPLE,RED,RED))
    .for (var k = 0; k < 4; k++) .for (var n = 0; n < 16; n++) .byte n < 11 ? fwPal.get(k).get(n)*16 : 0
skyline: .byte 3,3,7,7,5,11,11,11,4,9,9,14,14,14,6,6,10,10,3,3,8,8,8,12,12,5,5,15,15,7,7,10,10,10,4,4,6,6,3,2
cityHue: .byte YELLOW<<4, ORANGE<<4, LIGHT_GREY<<4, YELLOW<<4

//==============================================================================
// 13  THE CUBE. Window: 14 x 13 characters, multicolour, two charsets; the mirror image
//     14 x 7 in two more, shown from the water line down. Characters run down the
//     columns, so a column is 104 bytes in a row. Units: a quarter of a (double) pixel.
//==============================================================================
.const CU_COLS = 14
.const CU_H    = 104                   // lines
.const CU_RH   = 56
.const CU_BUF  = WORK                  // $e000 / $e800
.const CU_REF  = WORK+$1000            // $f000 / $f800
.const CU_SPAN = WORK+$600             // left edges, +$80 right edges
.const CU_QLO  = WORK+$1400            // by x: column address, masks, code offset
.const CU_QHI  = WORK+$1500
.const CU_QML  = WORK+$1600
.const CU_QMR  = WORK+$1700
.const CU_Q6   = WORK+$1c00
.const CU_SIN  = WORK+$1d00            // 320 bytes, amplitude 25 = half the half-edge
.const CU_DARK = 11                    // shade of a face in the shadow, of 48
.const CU_S    = 50
.const CU_D    = 250                   // eye distance
.label cuA   = $80
.label cuB   = $81
.label cuBh  = $82
.label cuSum = $83
.label cuDif = $84
.label cuU   = $86                     // 9: three axes, x y z each
.label cuVx  = $90
.label cuVy  = $98
.label cuVz  = $a0
.label cuF   = $a8
.label cuMin = $a9                     // rows (2 lines each) this picture uses
.label cuMax = $aa
.label cuPat = $ab                     // 4
.label cuCp  = $af
.label cuCl  = $b0
.label cuCr  = $b1
.label cuM   = $b2
.label cuP   = $b4
.label cuXl  = $b6
.label cuXh  = $b7
.label cuSl  = $b8
.label cuSh  = $b9
.label cuEnd = $ba
.label cuDy  = $bb
.label cuNeg = $bc
.label cuK   = $bd
.label cuFmin= $be
.label cuFmax= $bf
.label cuE   = $c0
.label cuLo  = $c2                     // used rows per buffer (2)
.label cuHi  = $c4
.label cuBn  = $c6                     // buffer number 0/1
.label cuRdy = $c7
.label cuLast= $c8
.label cuN   = $c9                     // 3: normal of the face
.label cuTop = $cc

cuInit:
    lda #0                             // both charset pairs
    tax
!:  .for (var p = 0; p < 32; p++) .if (p != 31) sta WORK + p*$100,x
    inx
    bne !-
    MkSine(25, 0, CU_SIN)
    ldx #63
!:  lda CU_SIN,x
    sta CU_SIN+$100,x
    dex
    bpl !-
    ldx #0                             // the x tables
!:  txa
    lsr
    lsr
    lsr
    lsr
    tay
    lda cuColLo,y
    sta CU_QLO,x
    lda cuColHi,y
    sta CU_QHI,x
    lda cuCol6,y
    sta CU_Q6,x
    txa
    lsr
    lsr
    and #3
    tay
    lda cuLeft,y
    sta CU_QML,x
    eor #$ff
    sta CU_QMR,x
    inx
    bne !-
    ldx #31                            // stars (codes 183-185) and wavelets (99, 100)
!:  lda cuStars,x
    sta CU_BUF+182*8,x
    sta CU_BUF+$800+182*8,x
    dex
    bpl !-
    ldx #15
!:  lda cuWaves,x
    sta CU_REF+99*8,x
    sta CU_REF+$800+99*8,x
    dex
    bpl !-
    jsr cuMap
    lda cuBufBit                       // which buffer the code is patched for survives
    lsr                                // from the last visit
    lsr
    lsr
    sta cuBn
    lda #0
    sta cuLo
    sta cuLo+1
    sta cuHi
    sta cuHi+1
    sta cuRdy
    sta cuA
    sta cuBh
    lda #20
    sta cuB
    lda #$d3
    sta vd016
    lda #$d0
    sta rpBase
    lda #BLUE
    sta rpD021
    lda #PURPLE
    sta rpD022
    jsr cuShow
    lda #FIRST_LINE+13*8
    jsr rippleOn
    mov16 #cuFrame : fvec
    mov16 #cuMain : mvec
    rts

cuCol:
    lda #8+WHITE
    jsr fillCol
    ldx #0
    lda #8+YELLOW                      // rows 13-20: the water's fourth colour
!:  sta $d800+13*40,x
    sta $d800+21*40-256,x
    inx
    bne !-
    rts

cuMap:                                 // sky, water, and the two windows
    ldx #0
!:  jsr nextRnd
    and #63
    cmp #3                             // 0-2: a star
    bcc !n+
    lda #$ff                           // (-1 + 183 = 182: blank)
!n: clc
    adc #183
    sta S3,x
    jsr nextRnd
    and #63
    cmp #3
    bcc !n+
    lda #$ff
!n: clc
    adc #183
    sta S3+13*40-256,x
    jsr nextRnd
    and #15
    cmp #2                             // 0, 1: a wavelet
    bcc !n+
    lda #$ff
!n: clc
    adc #99
    sta S3+13*40,x
    sta S3+21*40-256,x
    inx
    bne !-
    ldx #CU_COLS-1                     // window codes: column*13 + row, column*7 + row
!:  lda cuCode13,x
    clc
    .for (var r = 0; r < 13; r++) {
        sta S3 + r*40 + 13,x
        adc #1
    }
    lda cuCode7,x
    .for (var r = 0; r < 7; r++) {
        sta S3 + (13+r)*40 + 13,x
        adc #1
    }
    dex
    bmi !+
    jmp !-
!:  rts

cuShow:                                // show the buffer that is not being drawn
    ldx cuBn
    lda cuD018,x
    sta vd018
    lda cuR018,x
    sta rpD018
    rts
cuD018: .byte toD018(S3, CU_BUF+$800), toD018(S3, CU_BUF)
cuR018: .byte toD018(S3, CU_REF+$800), toD018(S3, CU_REF)

cuFrame:
    lda #BLACK
    sta $d021
    lda #RED
    sta $d022
    lda #LIGHT_RED
    sta $d023
    lda cuRdy
    beq !+
    lda cuBn                           // finished: draw on the other one from now on
    eor #1
    sta cuBn
    jsr cuShow
    lda vd018
    sta $d018
    lda #0
    sta cuRdy
!:  jmp rippleFrame

cuMain:
    lda cuRdy
    beq !+
    rts
!:  lda cuBn                           // patch the drawing code for this buffer
    asl
    asl
    asl
    cmp cuBufBit
    beq !+
    sta cuBufBit
    jsr cuPatch
!:  lda frame                          // time passed -> angles
    sec
    sbc cuLast
    tax
    lda frame
    sta cuLast
    txa
    clc
    adc cuA
    sta cuA
    txa
    clc
    adc cuB
    sta cuB
    bcc !+
    inc cuBh
!:  lda cuBh                           // the second axis turns half as fast
    lsr
    lda cuB
    ror
    sta mt
    clc
    adc cuA
    sta cuSum
    lda cuA
    sec
    sbc mt
    sta cuDif
    // the three axes of the cube. sin*sin and friends are sums of table values:
    // sin a sin b = (cos(a-b) - cos(a+b))/2
    ldx cuA
    ldy mt
    lda CU_SIN+64,x
    asl
    sta cuU                            // cos a
    lda CU_SIN,x
    asl
    sta cuU+6                          // sin a
    lda #0
    sta cuU+3
    lda CU_SIN+64,y
    asl
    sta cuU+4                          // cos b
    lda CU_SIN,y
    asl
    sta cuU+5                          // sin b
    ldx cuDif
    ldy cuSum
    lda CU_SIN+64,x
    sec
    sbc CU_SIN+64,y
    sta cuU+1                          // sin a sin b
    lda #0
    sec
    sbc CU_SIN,x
    sec
    sbc CU_SIN,y
    sta cuU+2                          // -sin a cos b
    lda CU_SIN,x
    sec
    sbc CU_SIN,y
    sta cuU+7                          // -cos a sin b
    lda CU_SIN+64,x
    clc
    adc CU_SIN+64,y
    sta cuU+8                          // cos a cos b

    // corners: all sums +-u +-v +-w
    .for (var c = 0; c < 3; c++) {
        .var v = cuVx + c*8
        lda #0
        sec
        sbc cuU+c
        sec
        sbc cuU+3+c
        sec
        sbc cuU+6+c
        sta v
        .for (var k = 0; k < 3; k++) {
            .for (var n = 0; n < (1<<k); n++) {
                lda v+n
                clc
                adc cuU+k*3+c
                clc
                adc cuU+k*3+c
                sta v+n+(1<<k)
            }
        }
    }
    // perspective, then screen units: x in quarter pixels, y in rows
    ldx #7
!:  ldy cuVz,x
    lda cuPersp,y
    sta cuK
    lda cuVx,x
    jsr cuMul
    clc
    adc #CU_COLS*8
    sta cuVx,x
    lda cuVy,x
    jsr cuMul
    clc
    adc #CU_H+2
    lsr
    lsr
    sta cuVy,x
    dex
    bpl !-

    jsr cuClear
    lda #255
    sta cuMin
    lda #0
    sta cuMax
    lda #5
    sta cuF
cuFaces:
    jsr cuFace
    dec cuF
    bpl cuFaces
    jsr cuMirror
    ldx cuBn
    lda cuMin
    sta cuLo,x
    lda cuMax
    sta cuHi,x
    lda #1
    sta cuRdy
    rts

cuMul:                                 // A = A * cuK / 128, signed
    cmp #$80
    php
    bcc !+
    eor #$ff
    adc #0                             // carry set
!:  sta mt
    lda #0
    ldy #8
    lsr mt
!:  bcc !z+
    clc
    adc cuK
!z: ror
    ror mt
    dey
    bne !-
    asl mt
    rol
    plp
    bcc !+
    eor #$ff
    clc
    adc #1
!:  rts

//--- one face: visible? how bright? edges, then fill --------------------------
cuFace:
    ldx cuF                            // face -> axis*3, and which end of it
    ldy cuAxis,x
    lda cuSide,x
    beq cuMinus
    .for (var c = 0; c < 3; c++) {
        lda cuU+c,y
        sta cuN+c
    }
    jmp cuTest
cuMinus:
    .for (var c = 0; c < 3; c++) {
        lda #0
        sec
        sbc cuU+c,y
        sta cuN+c
    }
cuTest:
    lda cuN+2                          // seen in perspective only if n.z < -S*S/D
    bpl !+
    cmp #256-CU_S*CU_S/CU_D
    bcc cuSeen
!:  rts
cuSeen:
    cmp #$80                           // light from the upper left, behind the viewer
    ror
    sta mt
    lda cuN
    cmp #$80
    ror
    clc
    adc mt
    sta mt
    lda cuN+1
    cmp #$80
    ror
    clc
    adc mt
    eor #$ff
    clc
    adc #1+6                           // brightness = 6 - (x+y+z)/2
    bmi cuDark
    cmp #CU_DARK
    bcs !+
cuDark:
    lda #CU_DARK
!:  cmp #48
    bcc !+
    lda #48
!:  asl                                // its dither pattern: 4 bytes
    asl
    ldy #0
    sty mt
    asl
    rol mt
    clc
    adc #<ditherChars
    sta msrc
    lda mt
    adc #>ditherChars
    sta msrc+1
    ldy #3
!:  lda (msrc),y
    sta cuPat,y
    dey
    bpl !-

    lda #255
    sta cuFmin
    lda #0
    sta cuFmax
    lda cuF                            // four edges, clockwise
    asl
    asl
    adc cuF
    sta cuE
    lda #4
    sta cuTop+1
cuEdges:
    ldy cuE
    ldx cuFaceV,y
    lda cuVy,x
    cmp cuFmin
    bcs !+
    sta cuFmin
!:  cmp cuFmax
    bcc !+
    sta cuFmax
!:  lda cuFaceV+1,y
    tay
    jsr cuEdge
    inc cuE
    dec cuTop+1
    bne cuEdges

    lda cuFmin
    cmp cuMin
    bcs !+
    sta cuMin
!:  lda cuFmax
    cmp cuMax
    bcc !+
    sta cuMax
!:  jmp cuFill

//--- edge X -> Y. Clockwise: going down it is a right edge, going up a left edge -----
cuEdge:
    lda cuVy,y
    sec
    sbc cuVy,x
    bne !+
    rts
!:  bcs cuDown
    eor #$ff                           // upwards: swap the ends
    adc #1
    sta cuDy
    stx mt
    tya
    tax
    ldy mt
    lda #0
    beq !+
cuDown:
    sta cuDy
    lda #$80
!:  sta cuPut+1
    lda cuVx,y                         // |dx|, sign
    sec
    sbc cuVx,x
    bcs !+
    eor #$ff
    adc #1
    clc
!:  sta cuSh
    ror cuNeg                          // bit 7 clear = negative
    lda cuVy,y
    asl
    sta cuEnd
    lda cuVx,x
    sta cuXh
    lda cuVy,x
    asl
    sta cuTop
    lda #0                             // slope = |dx|/dy, 8.8
    sta cuSl
    ldy #16
!:  asl cuSl
    rol cuSh
    rol
    cmp cuDy
    bcc !n+
    sbc cuDy
    inc cuSl
!n: dey
    bne !-
    bit cuNeg
    bmi !+
    lda #0
    sec
    sbc cuSl
    sta cuSl
    lda #0
    sbc cuSh
    sta cuSh
!:  ldy cuTop
    ldx #$80                           // X = fraction
cuStep:
    lda cuXh
cuPut:
    sta CU_SPAN,y
    txa
    clc
    adc cuSl
    tax
    lda cuXh
    adc cuSh
    sta cuXh
    iny
    iny
    cpy cuEnd
    bne cuStep
    rts

//--- fill rows cuFmin..cuFmax-1 between the edges; every row is two equal lines --------
cuFill:
    lda cuFmax
    asl
    sta cuEnd
    lda cuFmin
    asl
    tay
    cpy cuEnd
    bne cuRow
    rts
cuRow:
    ldx CU_SPAN,y
    txa
    cmp CU_SPAN+$80,y
    bcc !+
    jmp cuNextRow
!:  tya
    lsr
    and #3
    tax
    lda cuPat,x
    sta cuCp
    ldx CU_SPAN,y
    lda CU_QLO,x
    sta cuP
    lda CU_QHI,x
    ora cuBufBit
    sta cuP+1
    lda CU_Q6,x
    sta cuCl
    lda CU_QML,x
    and cuCp
    sta cuM
    ldx CU_SPAN+$80,y
    lda CU_Q6,x
    cmp cuCl
    beq cuOne                          // starts and ends in the same byte
    sta cuCr
    lda cuM
    ora (cuP),y
    sta (cuP),y
    iny
    sta (cuP),y
    dey
    lda CU_QMR,x
    and cuCp
    beq !+
    sta cuM
    lda CU_QLO,x
    sta cuP
    lda CU_QHI,x
    ora cuBufBit
    sta cuP+1
    lda cuM
    ora (cuP),y
    sta (cuP),y
    iny
    sta (cuP),y
    dey
!:  ldx cuCr                           // whole bytes: jump into the unrolled stores,
    lda #RTS                           // with an rts planted where the right end is
    sta cuFillCode,x
    lda cuCl
    clc
    adc #6+<cuFillCode
    sta cuCall+1
    lda cuCp
cuCall:
    jsr cuFillCode
    lda #STA_ABSY
    sta cuFillCode,x
cuNextRow:
    iny
    iny
    cpy cuEnd
    beq !+
    jmp cuRow
!:  rts
cuOne:
    lda CU_QMR,x
    and cuM
    ora (cuP),y
    sta (cuP),y
    iny
    sta (cuP),y
    dey
    jmp cuNextRow

//--- clear the rows this buffer used last time -----------------------------------------
cuClear:
    ldx cuBn
    lda cuLo,x
    asl
    sta mt
    lda cuHi,x
    asl
    tay
    cpy mt
    beq !+
    lda #0
cuClrLoop:
    dey
cuClrCode:
    .for (var c = 0; c < CU_COLS; c++) sta CU_BUF + c*CU_H,y
    cpy mt
    bne cuClrLoop
!:  rts

//--- the mirror image: every second line, bottom up, over the rows used now or before ----
cuMirror:
    ldx cuBn
    lda cuHi,x
    cmp cuMax
    bcs !+
    lda cuMax
!:  sta mt
    lda cuLo,x
    cmp cuMin
    bcc !+
    lda cuMin
!:  sta mt2
    lda cuHi,x                         // first picture in this buffer: nothing old
    bne !+
    lda cuMin
    sta mt2
!:  lda #CU_H/2
    sec
    sbc mt
    tax                                // mirror line of the lowest row
    lda #CU_H/2
    sec
    sbc mt2
    sta mt2
    lda mt
    asl
    tay
cuMirLoop:
    dey
    dey
cuMirCode:
    .for (var c = 0; c < CU_COLS; c++) {
        lda CU_BUF + c*CU_H,y
        sta CU_REF + c*CU_RH,x
    }
    inx
    cpx mt2
    bne cuMirLoop
    rts

cuPatch:                               // buffer 0 <-> 1: flip bit 11 of every address
    ldx #CU_COLS*3-3
!:  lda cuClrCode+2,x
    eor #8
    sta cuClrCode+2,x
    dex
    dex
    dex
    bpl !-
    ldx #CU_COLS*6-3
!:  lda cuMirCode+2,x
    eor #8
    sta cuMirCode+2,x
    lda cuFillCode+2,x
    eor #8
    sta cuFillCode+2,x
    dex
    dex
    dex
    bpl !-
    rts
cuBufBit: .byte 0                      // 0 / 8: what the code is patched for

cuColLo:  .fill 16, <(CU_BUF + min(i,13)*CU_H)
cuColHi:  .fill 16, >(CU_BUF + min(i,13)*CU_H)
cuCol6:   .fill 16, min(i,13)*6
cuLeft:   .byte $ff, $3f, $0f, $03
cuCode13: .fill CU_COLS, i*13
cuCode7:  .fill CU_COLS, i*7
cuAxis:   .byte 0, 0, 3, 3, 6, 6
cuSide:   .byte 0, 1, 0, 1, 0, 1
cuFaceV:  .byte 0,2,6,4,0,  5,7,3,1,5,  4,5,1,0,4,  2,3,7,6,2,  0,1,3,2,0,  6,7,5,4,6
cuStars:  .fill 8, 0                   // sky blank, three stars; pair 11 = white
          .byte 0, 0, 0, $0c, 0, 0, 0, 0
          .byte 0, $c0, 0, 0, 0, 0, 0, 0
          .byte 0, 0, 0, 0, 0, $30, 0, 0
cuWaves:  .byte 0, 0, 0, $15, 0, 0, 0, 0
          .byte 0, 0, 0, 0, 0, 0, $54, 0
cuPersp:  .fill 256, cuPk(i < 128 ? i : i-256)
.function cuPk(z) { .return min(255, round(128*CU_D/(CU_D+z))) }
.align $80
cuFillCode:
    .for (var c = 0; c < CU_COLS; c++) {
        sta CU_BUF + c*CU_H,y
        sta CU_BUF + c*CU_H + 1,y
    }
    rts
.errorif (>cuFillCode) != (>(*-1)), "the fill code must stay in one page"
bonusEnd:
