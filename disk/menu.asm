//==============================================================================
//  C64 PROJECTS DISK MENU   by RetroDubTRVA
//
//  Loaded and started by boot.asm (LOAD"*",8,1).  Pick with 1-9, a, b, or move
//  with the cursor keys / joystick 2 and press RETURN / SPACE / fire.  The demo
//  is loaded with the KERNAL and started the same way RUN would.  Every demo
//  leaves with RUN/STOP; LOAD"*",8,1 brings this menu back.  The Galactic
//  Rasterbar never exits by design: use RESET.  RUN/STOP here resets.
//
//  EFFECTS  chrome 2x2 logo with a travelling colour wave, raster bars behind
//  it, 8-sprite parallax starfield, text that decrypts into place, a smooth
//  scroller and a pixel dissolve on the way out.  NTSC first.
//
//  The KERNAL stays banked in (it has to load).  Three raster IRQs through
//  $0314:  line 48 bars and keyboard scan, line 232 scroller x-scroll, line 244
//  frame work (it must finish by line 48: about 4300 cycles on NTSC).
//
//  MEMORY  code/data $0801-$1fff   sprite $2000   charset $3000
//          clean copy of the charset $3800 (the dissolve masks from it)
//
//  Build with  :pick=N  to start entry N (1-11) by itself, for tests in VICE.
//==============================================================================
BasicUpstart2(main)

.const names = List().add("kickmegademo","stardust","spritemove","hiresplasma","plasma","ascii","spritro","tetris","galactic","swinth","theend")
.const entries = 11
.const firstRow = 6                     // screen row of entry 1

.const CHROUT = $ffd2
.const GETIN  = $ffe4
.const SCNKEY = $ff9f
.const SETNAM = $ffbd
.const SETLFS = $ffba
.const LOAD   = $ffd5
.const CINT   = $ff81
.const IOINIT = $ff84
.const RESTOR = $ff8a
.const STUB   = $0334                   // cassette buffer: survives every demo's load

.const SCREEN  = $0400
.const COLOR   = $d800
.const SPRITE  = $2000
.const CHARSET = $3000
.const MASTER  = $3800
.const LOGOCH  = 64                     // 44 logo characters from here
.const JOY2    = $dc00

// ROM glyphs of the logo, lowercase set: upper case = 64+n
.const logo = List().add(67,54,52,32,80,82,79,74,69,67,84,83)
.const logoLen = 12

.const BARTOP   = 50                    // first raster line of the bar area
.const BARLINES = 40
.const SCROLLROW = 23
.const INFOROW   = 18

// zero page (BASIC is not running)
.const sel     = $02
.const lastJoy = $fb
.const tick    = $fc                    // set by the frame IRQ
.const frame   = $fd
.const rnd     = $fe
.const step    = $07
.const infoT   = $08                    // decrypt timer of the info line
.const xscroll = $09
.const barA    = $0a
.const barB    = $0b
.const level   = $0c                    // pixel dissolve level 0..8
.const src     = $22                    // 2
.const dst     = $24                    // 2
.const dly     = $26                    // 2
.const text    = $28                    // 2: scroll text pointer
.const tmp     = $2a

//------------------------------------------------------------------------------
main:
    sei
    lda #0
    sta $d020
    sta $d021
    sta $d011                           // blank while we build
    sta infoT
    sta frame
    sta sel
    sta barA
    lda #90
    sta barB
    lda #7
    sta xscroll
    lda #$5a
    sta rnd
    lda #<scrollText
    sta text
    lda #>scrollText
    sta text+1

    jsr makeCharset
    jsr clearScreen
    jsr initSprites

    lda #$1c                            // screen $0400, chars $3000
    sta $d018
    lda #$c8
    sta $d016

    lda #$7f
    sta $dc0d                           // no CIA timer IRQ: we scan the keys
    lda $dc0d
    lda #<irqBars
    sta $0314
    lda #>irqBars
    sta $0315
    lda #48
    sta $d012
    lda #$1b
    sta $d011
    lda #1
    sta $d01a
    sta $d019
    cli

    jsr intro

    jsr highlight
    jsr newInfo
    lda #0
    sta $c6                             // drop anything typed during the intro
    lda JOY2
    sta lastJoy

    .if (cmdLineVars.containsKey("pick")) {
        ldx #60
        jsr frames
        lda #cmdLineVars.get("pick").asNumber()-1
        jmp choose
    }

//------------------------------------------------------------------------------
loop:
    jsr waitFrame
    jsr highlight
    jsr infoStep
    jsr GETIN
    cmp #$03                            // RUN/STOP
    bne !+
    jmp ($fffc)
!:  cmp #$11
    beq down
    cmp #$91
    beq up
    cmp #13
    beq fire
    cmp #' '
    beq fire
    cmp #'1'
    bcc joy
    cmp #'9'+1
    bcs letter
    sec
    sbc #'1'
    jmp choose
letter:
    cmp #$41                            // unshifted A, B
    bcc joy
    cmp #$41+entries-9
    bcs joy
    sec
    sbc #$41-9
    jmp choose
joy:
    lda frame
    and #3
    bne loop
    lda JOY2
    tax
    eor #$ff
    and lastJoy                         // bits that went from 1 to 0: new presses
    stx lastJoy
    lsr
    bcs up
    lsr
    bcs down
    and #%00000100                      // fire (bit 4, shifted twice)
    bne fire
    jmp loop
up:
    jsr unhighlight
    dec sel
    bpl moved
    lda #entries-1
    sta sel
    bne moved
down:
    jsr unhighlight
    inc sel
    lda sel
    cmp #entries
    bcc moved
    lda #0
    sta sel
moved:
    jsr newInfo
    jmp loop
fire:
    lda sel

//------------------------------------------------------------------------------
choose:                                 // A = entry, 0-based
    pha
    jsr unhighlight
    pla
    sta sel
    jsr highlight
    ldx #12
    jsr frames

    lda #1                              // pixel dissolve: 8 steps to black
    sta level
!:  jsr dissolve
    ldx #2
    jsr frames
    inc level
    lda level
    cmp #9
    bne !-

    sei
    lda #0
    sta $d01a                           // our IRQs off
    sta $d015
    sta $d01b
    lda #$81
    sta $d019
    lda #$9b                            // compare line 311: never reached on NTSC, so
    sta $d011                           // CINT's PAL/NTSC test sees no stale match
    lda #$37
    sta $d012
    lda #$81
    sta $d019
    jsr IOINIT                          // CIA timers back
    jsr RESTOR                          // $0314 back
    jsr CINT                            // VIC, screen, charset back
    lda #0
    sta $d020
    sta $d021
    lda #13                             // light green text
    sta $0286
    cli
    lda #0
    sta $c6

    ldx #stubEnd-stubStart-1
!:  lda stubStart,x
    sta STUB,x
    dex
    bpl !-

    lda #<loadingText
    ldy #>loadingText
    jsr print
    ldx sel
    lda nameLo,x
    sta src
    lda nameHi,x
    sta src+1
    ldy #0
!:  lda (src),y                         // print the name
    jsr CHROUT
    iny
    tya
    cmp nameLen,x
    bne !-

    ldx sel
    lda nameLen,x
    pha
    lda nameLo,x
    ldy nameHi,x
    tax
    pla                                 // A = length, X/Y = name
    jsr SETNAM
    lda #1
    ldx $ba                             // same drive as the menu
    ldy #1                              // load to the address in the file header
    jsr SETLFS
    jmp STUB

// this runs from $0334: the load overwrites this program
stubStart:
    lda #0
    jsr LOAD
    bcs failed
    lda $90                             // a read error can leave carry clear
    and #$bf
    bne failed
    stx $2d
    sty $2e
    lda #14                             // stock colours, as after RUN
    sta $0286
    sta $d020
    lda #6
    sta $d021
    lda #$93
    jsr CHROUT
    jsr $a659                           // CLR, TXTPTR to the start
    jmp $a7ae                           // run it
failed:
    jmp $a474                           // READY.
stubEnd:

//------------------------------------------------------------------------------
// frames
waitFrame:
    lda #0
    sta tick
!:  lda tick
    beq !-
    rts
frames:                                 // X = how many
!:  jsr waitFrame
    dex
    bne !-
    rts

random:
    lda rnd
    asl
    bcc !+
    eor #$1d
!:  sta rnd
    rts

//------------------------------------------------------------------------------
// charset: ROM lowercase set to MASTER and CHARSET, then the 2x2 logo glyphs
makeCharset:
    lda #$33
    sta $01                             // char ROM at $d000
    ldx #0
!:  .for (var p=0; p<8; p++) {
        lda $d800+p*256,x
        sta MASTER+p*256,x
    }
    inx
    bne !-

    lda #<(MASTER+LOGOCH*8)
    sta dst
    lda #>(MASTER+LOGOCH*8)
    sta dst+1
    lda #0
    sta step                            // letter
!letter:
    ldx step
    lda logoLo,x
    sta src
    lda logoHi,x
    sta src+1
    ldx #0                              // quadrant 0..3: TL TR BL BR
!quad:
    ldy #0                              // output row
!row:
    sty tmp
    tya
    lsr                                 // two output rows per source row
    cpx #2
    bcc !+
    ora #4                              // bottom half: source rows 4-7
!:  tay
    lda (src),y
    pha
    txa
    lsr                                 // carry = right half
    pla
    bcs !right+
    lsr
    lsr
    lsr
    lsr
    jmp !dbl+
!right:
    and #15
!dbl:
    tay
    lda doubled,y
    ldy tmp
    cpx #2
    bcc !store+
    pha                                 // dither the lower half: chrome look
    tya
    lsr
    pla
    bcc !store+
    and #$aa
!store:
    sta (dst),y
    iny
    cpy #8
    bne !row-
    clc
    lda dst
    adc #8
    sta dst
    bcc !+
    inc dst+1
!:  inx
    cpx #4
    bne !quad-
    inc step
    lda step
    cmp #logoLen
    bne !letter-

    lda #$37
    sta $01
    lda #0
    sta level                           // falls into dissolve: MASTER -> CHARSET

// CHARSET = MASTER with `level` pixel rows' worth of bits masked away (0..8)
dissolve:
    ldx #7
!:  stx tmp
    lda level
    asl
    asl
    asl
    ora tmp                             // level*8 + glyph row
    tay
    lda masks,y
    sta rowMask,x
    dex
    bpl !-
    ldy #0
!:  tya
    and #7
    tax
    .for (var p=0; p<8; p++) {
        lda MASTER+p*256,y
        and rowMask,x
        sta CHARSET+p*256,y
    }
    iny
    bne !-
    rts

//------------------------------------------------------------------------------
clearScreen:
    ldx #0
!:  lda #32
    sta SCREEN,x
    sta SCREEN+$100,x
    sta SCREEN+$200,x
    sta SCREEN+$2e8,x
    lda #0
    sta COLOR,x
    sta COLOR+$100,x
    sta COLOR+$200,x
    sta COLOR+$2e8,x
    inx
    bne !-
    rts

// every cell of the target text scrambles for a few steps, then settles
intro:
    lda #0
    sta step
!pass:
    jsr waitFrame
    lda #<target
    sta src
    lda #>target
    sta src+1
    lda #<delays
    sta dly
    lda #>delays
    sta dly+1
    lda #<SCREEN
    sta dst
    lda #>SCREEN
    sta dst+1
    ldx #0                              // row
!row:
    ldy #39
!cell:
    lda step
    sec
    sbc (dly),y
    bcc !skip+                          // not its turn yet
    cmp #8
    bcs !settle+
    lda (src),y
    cmp #32
    beq !skip+
    jsr random
    and #31
    sta (dst),y
    lda dst+1                           // colour RAM is $d400 above the screen
    pha
    clc
    adc #$d4
    sta dst+1
    lda #1
    sta (dst),y
    pla
    sta dst+1
    jmp !skip+
!settle:
    cmp #11
    bcs !skip+                          // done long ago
    lda (src),y
    sta (dst),y
    lda dst+1
    pha
    clc
    adc #$d4
    sta dst+1
    lda rowColor,x
    sta (dst),y
    pla
    sta dst+1
!skip:
    dey
    bpl !cell-
    .for (var i=0; i<3; i++) {
        .var p = List().add(src,dly,dst).get(i)
        clc
        lda p
        adc #40
        sta p
        bcc !+
        inc p+1
    !:
    }
    inx
    cpx #25
    beq !+
    jmp !row-
!:  inc step
    lda step
    cmp #58
    beq !+
    jmp !pass-
!:  rts

//------------------------------------------------------------------------------
// the selected entry: reverse video with a colour wave
highlight:
    jsr rowPointers
    ldy #32
!:  lda (dst),y
    ora #$80
    sta (dst),y
    tya
    lsr
    clc
    adc frame
    lsr
    and #7
    tax
    lda wave,x
    sta (src),y
    dey
    cpy #7
    bcs !-
    rts

unhighlight:
    jsr rowPointers
    ldy #32
!:  lda (dst),y
    and #$7f
    sta (dst),y
    lda #13
    sta (src),y
    dey
    cpy #7
    bcs !-
    rts

rowPointers:                            // dst = screen row, src = its colours
    lda sel
    clc
    adc #firstRow
    tax
    lda rowLo,x
    sta dst
    sta src
    lda rowHi,x
    sta dst+1
    clc
    adc #$d4
    sta src+1
    rts

//------------------------------------------------------------------------------
// the description line decrypts from left to right
newInfo:
    ldx sel
    lda infoLo,x
    sta infoRead+1
    lda infoHi,x
    sta infoRead+2
    lda #1
    sta infoT
    rts

infoStep:
    lda infoT
    beq !done+
    ldx #39
!:  txa
    lsr
    clc
    adc #6                              // cell x settles at step 6 + x/2
    cmp infoT
    bcc !settle+
    jsr random
    and #31
    ldy #1
    bne !put+
!settle:
    jsr infoRead
    ldy #7
!put:
    sta SCREEN+INFOROW*40,x
    tya
    sta COLOR+INFOROW*40,x
    dex
    bpl !-
    inc infoT
    lda infoT
    cmp #28
    bne !done+
    lda #0
    sta infoT
!done:
    rts
infoRead:
    lda $ffff,x
    rts

//------------------------------------------------------------------------------
initSprites:
    ldx #63
    lda #0
!:  sta SPRITE,x
    dex
    bpl !-
    lda #$80                            // three single-pixel stars in one sprite
    sta SPRITE+0
    lda #$10
    sta SPRITE+9*3+1
    lda #$02
    sta SPRITE+17*3+2
    ldx #7
!:  lda #SPRITE/64
    sta SCREEN+$3f8,x
    lda starColor,x
    sta $d027,x
    lda starX0,x
    sta starX,x
    lda #0
    sta starHi,x
    sta starFrac,x
    txa
    asl
    tay
    lda starY,x
    sta $d001,y
    dex
    bpl !-
    lda #$ff
    sta $d015
    sta $d01b                           // behind the text
    lda #0
    sta $d017
    sta $d01c
    sta $d01d
    rts

//------------------------------------------------------------------------------
// IRQ 1: raster bars behind the logo, one colour per line
irqBars:
    ldx #0
    ldy #BARTOP
!:  lda barBuf,x
!w: cpy $d012
    bne !w-
    sta $d021
    iny
    inx
    cpx #BARLINES
    bne !-
!w: cpy $d012
    bne !w-
    lda #0
    sta $d021
    jsr SCNKEY                          // here there is time: a held key costs ~1200 cycles more
    lda #232
    sta $d012
    lda #<irqSplit
    sta $0314
    lda #>irqSplit
    sta $0315
    lda #1
    sta $d019
    jmp $ea81

// IRQ 2: fine scroll for the scroller row only
irqSplit:
    lda xscroll
    ora #$c0                            // 38 columns
    ldy #234
!:  cpy $d012
    bne !-
    sta $d016
    lda #244
    sta $d012
    lda #<irqFrame
    sta $0314
    lda #>irqFrame
    sta $0315
    lda #1
    sta $d019
    jmp $ea81

// IRQ 3: everything that moves, in the lower border and vblank
irqFrame:
    lda #$c8
    sta $d016
    inc frame
    lda #1
    sta tick
    sta $d019

    // scroller
    dec xscroll
    bpl !stars+
    lda #7
    sta xscroll
    ldx #0
!:  lda SCREEN+SCROLLROW*40+1,x
    sta SCREEN+SCROLLROW*40,x
    inx
    cpx #39
    bne !-
    ldy #0
    lda (text),y
    cmp #$ff
    bne !+
    lda #<scrollText
    sta text
    lda #>scrollText
    sta text+1
    lda (text),y
!:  sta SCREEN+SCROLLROW*40+39
    inc text
    bne !stars+
    inc text+1

!stars:
    ldx #7
!:  lda starFrac,x
    clc
    adc starSpeed,x
    sta starFrac,x
    lda starX,x
    adc #0
    sta starX,x
    lda starHi,x
    adc #0
    sta starHi,x
    beq !+
    lda starX,x
    cmp #<345
    bcc !+
    lda #0
    sta starX,x
    sta starHi,x
!:  txa
    asl
    tay
    lda starX,x
    sta $d000,y
    lda starHi,x
    cmp #1                              // carry = X msb
    rol $d010
    dex
    bpl !--

    // logo colour wave: diagonal stripes over two rows of 24
    ldx #23
!:  txa
    clc
    adc frame
    lsr
    and #15
    tay
    lda ramp,y
    sta COLOR+40+8,x
    txa
    clc
    adc frame
    adc #3
    lsr
    and #15
    tay
    lda ramp,y
    ldy SCREEN+80+8,x                   // do not colour before the intro got here
    cpy #32
    beq !+
    sta COLOR+80+8,x
!:  dex
    bpl !--

    // two bars moving through the buffer
    ldx #BARLINES-1
    lda #0
!:  sta barBuf,x
    dex
    bpl !-
    inc barA
    inc barB
    inc barB
    ldx barA
    jsr drawBar
    ldx barB
    jsr drawBar

    lda #48
    sta $d012
    lda #<irqBars
    sta $0314
    lda #>irqBars
    sta $0315
    jmp $ea81

drawBar:                                // X = phase
    lda barPath,x
    tax
    ldy #0
!:  lda barShade,y
    sta barBuf,x
    inx
    iny
    cpy #9
    bne !-
    rts

print:
    sta src
    sty src+1
    ldy #0
!:  lda (src),y
    beq !+
    jsr CHROUT
    iny
    bne !-
!:  rts

//------------------------------------------------------------------------------
rowLo: .fill 25, <(SCREEN+i*40)
rowHi: .fill 25, >(SCREEN+i*40)
rowColor:                               // by screen row
    .byte 0,1,1,0,15,0
    .fill entries, 13
    .byte 0,7,0,3,11,0,14,0

wave:     .byte 13,13,3,1,1,3,13,13
ramp:     .byte 14,3,13,1,1,7,15,10,8,10,15,1,13,3,14,14
barShade: .byte 9,9,11,6,6,6,11,9,9
barPath:  .fill 256, round(15.5 + 15.5*sin(toRadians(i*360/256)))
doubled:  .byte 0,3,12,15,48,51,60,63,192,195,204,207,240,243,252,255

// masks[level][row]: each level clears one more bit of every row, rows staggered
.var order = List().add(3,6,0,5,2,7,1,4)
masks:
    .for (var l=0; l<9; l++) {
        .for (var r=0; r<8; r++) {
            .var m = 255
            .for (var k=0; k<l; k++) .eval m = m & (255 ^ (1 << order.get((k+r*3)&7)))
            .byte m
        }
    }
rowMask:  .fill 8, 0

starColor: .byte 11,12,15,11,12,1,11,15
starSpeed: .byte 40,90,150,55,110,220,30,170   // 1/256 pixels per frame
starY:     .byte 92,108,124,140,156,172,188,208
starX0:    .byte 30,200,90,250,140,10,180,60
starX:     .fill 8, 0
starHi:    .fill 8, 0
starFrac:  .fill 8, 0
barBuf:    .fill BARLINES, 0

// where each logo glyph sits in the character ROM
logoLo: .fill logoLen, <($d800 + logo.get(i)*8)
logoHi: .fill logoLen, >($d800 + logo.get(i)*8)

//------------------------------------------------------------------------------
// text
.encoding "petscii_upper"
loadingText:
    .byte 147
    .fill 11, 17
    .text "         LOADING "
    .byte 0

nameLo:  .fill entries, <(nameBase + nameOffset(i))
nameHi:  .fill entries, >(nameBase + nameOffset(i))
nameLen: .fill entries, names.get(i).size()
.function nameOffset(i) {
    .var o = 0
    .for (var k=0; k<i; k++) .eval o = o + names.get(k).size()
    .return o
}
.encoding "petscii_mixed"
nameBase:
    .for (var i=0; i<entries; i++) .text names.get(i)

.encoding "screencode_mixed"
infos: .var infoList = List()
    .eval infoList.add("menu and 13 scenes of effects")
    .eval infoList.add("sprite logo, planet, dycp scroller")
    .eval infoList.add("bouncing boing balls with collisions")
    .eval infoList.add("hires plasma with open borders")
    .eval infoList.add("three layers of colour plasma")
    .eval infoList.add("text mode demos and sid tunes")
    .eval infoList.add("dustlayer intro turned shooter")
    .eval infoList.add("wiebo de wit's tetris, new screens")
    .eval infoList.add("obliterator918/strate. reset to leave")
    .eval infoList.add("1985 line visualiser, reversed")
    .eval infoList.add("a pal 4k intro made to run on ntsc")
.function centred(s) {
    .var out = ""
    .for (var i=0; i<floor((40-s.size())/2); i++) .eval out = out + " "
    .eval out = out + s
    .for (; out.size()<40;) .eval out = out + " "
    .return out
}
infoLo: .fill entries, <(infoText + i*40)
infoHi: .fill entries, >(infoText + i*40)
infoText:
    .for (var i=0; i<entries; i++) .text centred(infoList.get(i))

scrollText:
    .text "                                        "
    .text "retrodubtrva presents the c64 projects disk ...   "
    .text "cursor keys or joystick 2 to move, return or fire to load, "
    .text "or just hit the number ...   run/stop leaves a demo, then "
    .text "load"
    .byte 34, 42, 34
    .text ",8,1 brings you back here ...   "
    .text "greetings to everyone still typing sys 2064 ...   "
    .byte $ff

// the screen as the intro leaves it
.var screen = List()
.for (var i=0; i<25; i++) .eval screen.add(centred(""))
.eval screen.set(4, centred("* by retrodubtrva *"))
.var lines = List().add("1  kickmegademo","2  stardust","3  spritemove","4  hiresplasma","5  plasma","6  ascii hybrid","7  spritro","8  tetris","9  galactic","a  swinth","b  the end is near")
.for (var i=0; i<entries; i++) {
    .var s = "        " + lines.get(i)
    .for (; s.size()<40;) .eval s = s + " "
    .eval screen.set(firstRow+i, s)
}
.eval screen.set(20, centred("cursor / joy 2    return / fire"))
.eval screen.set(21, centred("run/stop: reset"))
target:
    .for (var r=0; r<25; r++) {
        .if (r==1 || r==2) {            // the two logo rows: custom characters
            .fill 8, 32
            .for (var i=0; i<logoLen; i++) {
                .if (logo.get(i)==32) .byte 32, 32
                else .byte LOGOCH+i*4+(r-1)*2, LOGOCH+i*4+(r-1)*2+1
            }
            .fill 8, 32
        } else {
            .text screen.get(r)
        }
    }
.var seed = 20261225
delays:                                 // when each cell starts, top rows first
    .for (var r=0; r<25; r++) {
        .for (var c=0; c<40; c++) {
            .eval seed = mod(seed*75+74, 65537)
            .byte r + mod(seed, 22)
        }
    }

.errorif * > SPRITE, "menu runs into the sprite and charset area"
