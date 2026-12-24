//==============================================================================
//  KICKASS MEGADEMO   by RetroDubTRVA
//
//  All eleven KickAssembler example projects folded into one scene:
//
//   01 MusicIrq        raster IRQ chain; music_play from an IRQ; DEBUG border timing
//   02 Simple Scripting  assemble-time .print banner + list/loop scripting (see below)
//   03 Functions/Multilabels/Fill/Virtual
//                      toD018()/toSpritePtr()/sinus(), !multilabels, .fill sine tables,
//                      the four dancing sprites, 'virtual' screen blocks
//   04 Converting Graphics  LoadPicture(gif) -> the 2x2 charset, 2x2 text printer
//   05 Scoping         the DYCP-less 2x2 soft scroller lives in scopes { }
//   06 PseudoCommands  mov / mov16 / pause (Libs/MyPseudoCommands.lib), the
//                      DoubleSpeed/8thFrame players are NOT included (see README)
//   07 Preprocessor    #define / #if  -> DEBUG raster-time border
//   08 Namespace+libs  #import "Libs/MyStdLibs.lib"
//   09 PSID Import     LoadSid("Nightshift.sid")  (tune 4)
//   10 Koala Import    LoadBinary(..., BF_KOALA)  (picture 1)
//   11 Floyd-Steinberg floydSteinberg("camel.jpg") dithered at assembly (picture 2)
//   original           DRIFT, a calm ambient tune written for this demo (tune 3, calm.asm)
//
//  CONTROLS     1 Koala picture      2 Floyd-Steinberg camel
//               3 Drift (original)   4 Nightshift (PSID import)
//               RUN/STOP             outro + clean exit to READY.
//
//  Every pick closes a raster-bar curtain over the picture (rolling up from the
//  bottom of the screen), fades the SID volume, swaps the picture / tune while
//  the screen is covered, then rolls the curtain back open.
//
//  FRAME (NTSC, 263 lines, 65 cycles/line, KERNAL out: $01=$35)
//   IRQ A  line 252  top-of-frame video mode, music_play (PAL tune: every 6th call
//                    skipped on NTSC), state machine, keys, sprites, scroller.
//                    Deadline: IRQ R at line 48 (about 3800 cycles from line 252).
//   IRQ R  line L-3  mode seam (text below the picture) + polled $d021 raster bars
//                    for every text line down to 250.  L = 51 + 8*rows, rows 0..21
//
//  VIC BANK 1 $4000   $4000 text screen  $4400 Koala screen RAM  $4800 sprites
//                     $5000 2x2 charset  $6000 Koala bitmap
//  VIC BANK 2 $8000   $8400 camel screen RAM  $8800 sprites  $a000 camel bitmap
//  CPU only           $1000 live tune  $2400 code  $0c00 Koala colour RAM copy
//                     $8c00 Drift stash  $c000 Nightshift stash
//==============================================================================

#import "Libs/MyStdLibs.lib"        // 08: mov, mov16, pause, irqStart, ClearScreen...
#import "calm.asm"                   // DRIFT, the original ambient tune (CalmTune macro)

// 07: preprocessor switches.  Build with  -- -define DEBUG  to see CPU time as
// border colours (red = music, white = logic).
// #define DEBUG

//------------------------------------------------------------------------------
// 02: assemble-time scripting.  Prints a little sine and a countdown.
//------------------------------------------------------------------------------
.print ""
.print "KICKASS MEGADEMO by RetroDubTRVA"
.print "================================"
.var banner = List().add("Music IRQ", "Scripting", "Functions", "Graphics", "Scoping", "Pseudo", "Preprocessor", "Libraries", "PSID", "Koala", "Floyd-Steinberg")
.for (var n = 0; n < banner.size(); n++) .print "  " + (n+1) + ". " + banner.get(n)
.var spaceStr = "                          "
.for (var n = 0; n < 8; n++) {
    .var sx = 3 + 3*sin(n*2*PI/8)
    .print spaceStr.substring(0, sx) + "o"
}
.print ""

//------------------------------------------------------------------------------
// 03: address helper functions
//------------------------------------------------------------------------------
.function screenToD018(addr) { .return ((addr&$3fff)/$400)<<4 }
.function charsetToD018(addr) { .return ((addr&$3fff)/$800)<<1 }
.function toD018(screen, charset) { .return screenToD018(screen) | charsetToD018(charset) }
.function sinus(i, amplitude, center, noOfSteps) {
    .return round(center + amplitude*sin(toRadians(i*360/noOfSteps)))
}

//------------------------------------------------------------------------------
// Memory map
//------------------------------------------------------------------------------
.const TXT_SCR   = $4000
.const KOA_SCR   = $4400
.const SPR_B1    = $4800
.const CHARSET   = $5000
.const KOA_BMP   = $6000
.const CAM_SCR   = $8400
.const SPR_B2    = $8800
.const CAM_BMP   = $a000
.const KOA_COL   = $0c00
.const CALM_STASH = $8c00
.const NS_STASH  = $c000
.const TUNE      = $1000

.function toSpritePtrOf(addr) { .return (addr&$3fff)/$40 }
.const SPR_PTR   = toSpritePtrOf(SPR_B1)
.errorif toSpritePtrOf(SPR_B1) != toSpritePtrOf(SPR_B2), "sprite data must sit at the same offset in both banks"

.const PIC_ROWS   = 21                // rows of picture shown when fully open
.const FIRST_LINE = 51                // first display line (25 rows, YSCROLL 3)
.const EASE_STEPS = 24
.const SCROLL_ROW = 22                // 2x2 scroller on rows 22 and 23

// zero page
.label ntsc      = $02
.label frame     = $03
.label tick      = $04
.label state     = $05
.label t         = $06
.label cnt       = $07
.label pic       = $08
.label tune      = $09
.label act_pic   = $0a
.label act_tune  = $0b
.label vol       = $0c
.label sx        = $0d
.label half      = $0e
.label txtpos    = $0f
.label msb       = $10
.label rows      = $11
.label seam_line = $12
.label ln        = $13
.label music_on  = $14
.label ccount    = $15
.label ccol      = $16
.label cstep     = $17
.label tmp       = $18
.label scrollval = $19
.label bidx      = $1a
.label autocnt   = $1c                // 16 bit, AUTOTEST builds only
.label dd00_txt  = $1b
.label src       = $20                // 16 bit
.label dst       = $22                // 16 bit
.label phx       = $30                // 4 bytes
.label phy       = $34                // 4 bytes

.const ST_INTRO  = 0
.const ST_OPEN   = 1
.const ST_IDLE   = 2
.const ST_CLOSE  = 3
.const ST_HOLD   = 4
.const ST_OCLOSE = 5
.const ST_OHOLD  = 6

//------------------------------------------------------------------------------
// 09 / 10 / 11 / 04: imported assets
//------------------------------------------------------------------------------
.var music   = LoadSid("assets/Nightshift.sid")
.var picture = LoadBinary("assets/picture.prg", BF_KOALA)

BasicUpstart2(start)

//==============================================================================
//  CODE
//==============================================================================
* = $2400 "Code"

start:
    sei
    ldx #$ff
    txs
    cld
    lda #$7f
    sta $dc0d
    sta $dd0d
    lda $dc0d
    lda $dd0d
    lda #$00
    sta $d01a
    lda #$ff
    sta $d019

    lda #$35
    sta $01
    mov16 #nmi_rti : $fffa            // RESTORE does nothing (KERNAL is out)
    mov16 #irqA : $fffe
    lda #$ff
    sta $dc02                         // keyboard rows out
    lda #$00
    sta $dc03                         // columns in

    jsr detect_video

    lda $dd02
    ora #$03                          // VIC bank bits are outputs
    sta $dd02
    // dd00 value for the text bank (bank 1)
    lda $dd00
    and #$fc
    ora #$02
    sta dd00_txt

    // variables
    lda #0
    sta frame
    sta tick
    sta t
    sta cnt
    sta pic
    sta tune
    sta vol
    sta half
    sta txtpos
    sta rows
    sta ccount
    sta ccol
    lda #ST_INTRO
    sta state
    lda #$ff
    sta act_pic
    sta act_tune
    lda #$06
    sta sx
    // sprite phases
    ldx #3
!:  txa
    asl
    asl
    asl
    asl
    asl
    sta phx,x
    asl
    sta phy,x
    dex
    bpl !-

    lda #$c8
    ldx #0
!:  sta d16buf,x
    inx
    bne !-
    lda #BLACK
    sta $d020
    sta $d021

    // screens: text screen blank, sprite pointers in all three screens
    ClearScreen(TXT_SCR, $20)
    ldx #3
!:  lda spritePtrs,x
    sta TXT_SCR+$3f8,x
    sta KOA_SCR+$3f8,x
    sta CAM_SCR+$3f8,x
    dex
    bpl !-
    // colour RAM of the scroller rows: a gradient, so the colour slides under the text
    ldx #79
!:  lda scrollColors,x
    sta $d800 + SCROLL_ROW*40,x
    dex
    bpl !-
    // sprites
    lda #$0f
    sta $d015
    lda #$00
    sta $d01b
    sta $d01c
    sta $d017
    sta $d01d
    lda #YELLOW
    sta $d027
    lda #CYAN
    sta $d028
    lda #LIGHT_RED
    sta $d029
    lda #LIGHT_GREEN
    sta $d02a

    // music: tune 0 (Drift) is assembled in place at $1000
    lda #0
    ldx #0
    ldy #0
    jsr TUNE
    lda #<(TUNE+3)
    sta play_call+1
    lda #>(TUNE+3)
    sta play_call+2
    lda #1
    sta music_on

    // raster IRQ chain starts at line 252
    lda #252
    sta $d012
    lda #$1b
    sta $d011
    lda #$01
    sta $d01a
    lda #$ff
    sta $d019
    cli
    jmp *

nmi_rti:
    rti

//------------------------------------------------------------------------------
// detect_video: ntsc = 1 on NTSC (from c64-demo-framework)
//------------------------------------------------------------------------------
detect_video:
    lda #$00
    sta ntsc
!:  bit $d011
    bmi !-
!:  bit $d011
    bpl !-
!:  lda $d012
    cmp ntsc
    bcc !+
    sta ntsc
!:  bit $d011
    bmi !--
    lda ntsc
    ldx #$00
    cmp #$20
    bcs !+
    inx
!:  stx ntsc
    rts

//==============================================================================
// IRQ A (line 252): top-of-frame video mode, logic, sprites, scroller
//==============================================================================
irqA:
    irqStart
    #if DEBUG
        lda #WHITE
        sta $d020
    #endif

    // ---- video mode for the top of the screen -----------------------------
    lda rows
    beq topText
    ldx pic
    lda dd00_txt
    and #$fc
    ora dd00_pic,x
    sta $dd00                         // select the picture's VIC bank
    lda #toD018(KOA_SCR, KOA_BMP)     // Koala and camel share the same offsets
    sta $d018
    lda d016_pic,x
    sta $d016
    lda #$3b
    sta $d011
    lda bg_pic,x
    sta $d021
    jmp topDone
topText:
    lda dd00_txt
    sta $dd00
    lda #toD018(TXT_SCR, CHARSET)
    sta $d018
    lda #$c8
    sta $d016
    lda #$1b
    sta $d011
    lda #BLACK
    sta $d021
topDone:

    inc frame
    jsr playMusic
    jsr logic
    jsr sprites
    jsr Scroller.update
    ldx #16                            // $d016 for the scroller lines. One line early:
    lda scrollval                      // line 227 is a badline, where a write would land late
!:  sta d16buf + SCROLL_ROW*8 + FIRST_LINE - 1,x
    dex
    bpl !-

    // next: the region IRQ three lines above the seam
    mov16 #irqR : $fffe
    lda seam_line
    sec
    sbc #3
    sta $d012
    #if DEBUG
        lda #BLACK
        sta $d020
    #endif
    jmp irqLeave

//------------------------------------------------------------------------------
// music: called once a frame from IRQ A (so IRQ A has until line 48 to finish:
// 252 -> 262, 0 -> 48 is about 59 lines or 3800 cycles on NTSC)
//------------------------------------------------------------------------------
playMusic:
    lda music_on
    beq silent
    #if DEBUG
        lda #RED
        sta $d020
    #endif
    // PAL tune on NTSC: skip every 6th call
    lda ntsc
    beq play
    inc tick
    lda tick
    cmp #6
    bcc play
    lda #0
    sta tick
    jmp volume
play:
play_call:
    jsr $0000
volume:
    // $d418 is write-only, so it cannot be read back. Drift owns it entirely (mode
    // nibble + our fade volume). Nightshift writes it itself on every play call:
    // leave it alone at full volume, and only fade it (volume-only) during transitions.
    lda vol
    ldx tune
    cmp #15
    bcs fullVol
    ora tuneMode,x
    sta $d418
    rts
fullVol:
    cpx #1
    beq mdone
    ora tuneMode,x
    sta $d418
    rts
silent:
    lda #0
    sta $d418
mdone:
    rts

irqLeave:
    pla
    tay
    pla
    tax
    pla
    rti

//==============================================================================
// IRQ R: seam into text mode, then polled $d021 bars to line 250
//==============================================================================
irqR:
    irqStart
    mov16 #irqA : $fffe
    mov #252 : $d012
    lda rows
    beq noSeam
    ldx seam_line
    dex                               // last picture line, L-1
    stx tmp
    lda tmp
!w: cmp $d012
    bne !w-
    lda #0
    sta $d015                          // no sprite DMA around the seam (it steals the CPU's cycles)
    pause #46
    lda dd00_txt
    ldx #toD018(TXT_SCR, CHARSET)
    ldy #$c8
    sta $dd00
    stx $d018
    sty $d016
    lda #$1b
    sta $d011
    lda #$0f
    sta $d015                          // sprites back before line L's DMA decision
noSeam:
    // first bar line: L when there is no seam, L+1 after one (line L keeps the
    // picture's background colour: a one line separator)
    ldx seam_line
    lda rows
    beq !+
    inx
!:
barNext:
colload:
    lda $2000,x                        // self-modified (absolute: never zero page): bartab - 51 + bidx
    ldy d16buf,x                       // prefetch this line's $d016 too
barLine:
    cpx $d012                          // wait for the start of line X
    bne barLine
    sta $d021                          // most important first: a badline stalls the CPU from cycle 15
    sty $d016
    sta $d020                          // the side borders too: full-width bars
    inx
    cpx #251
    bne barNext
barsDone:
    lda #$c8
    sta $d016
    lda #BLACK
    sta $d020                          // last bar colour must not stay in the border
    jmp irqLeave

//==============================================================================
// logic: key handling and the transition state machine
//==============================================================================
logic:
    // RUN/STOP quits from anywhere but the outro
    lda state
    cmp #ST_OCLOSE
    bcs !+
    lda #$7f
    sta $dc00
    lda $dc01
    ldx #$ff
    stx $dc00
    and #$80
    bne !+
    lda #ST_OCLOSE
    sta state
!:
    lda state
    cmp #ST_INTRO
    bne !+
    jmp doIntro
!:  cmp #ST_OPEN
    bne !+
    jmp doOpen
!:  cmp #ST_IDLE
    bne !+
    jmp doIdle
!:  cmp #ST_CLOSE
    bne !+
    jmp doClose
!:  cmp #ST_HOLD
    bne !+
    jmp doHold
!:  cmp #ST_OCLOSE
    bne !+
    jmp doOClose
!:  jmp doOHold

// rows = ease[t]; seam_line; bar phase
finish:
    ldx t
    lda ease,x
    sta rows
    asl
    asl
    asl
    clc
    adc #FIRST_LINE
    sta seam_line
    lda frame
    and #63
    sta bidx
    lda #<(bartab-FIRST_LINE)          // colload operand = bartab - 51 + bidx
    clc
    adc bidx
    sta colload+1
    lda #>(bartab-FIRST_LINE)
    adc #0
    sta colload+2
    rts

//--- intro: closed, title on screen, music fades in ---------------------------
doIntro:
    lda cnt
    bne !+
    FillRows($d800, $01, 8, 10)         // frame 0: colours
!:  cmp #1
    bne !+
    Print2x2(strKick, 8, 13)            // frame 1: the title, a line at a time
    jmp titled
!:  cmp #2
    bne !+
    Print2x2(strMega, 12, 12)
    jmp titled
!:  cmp #3
    bne titled
    Print2x2(strBy,   16, 5)
titled:
    inc cnt
    lda cnt
    and #3
    bne !+
    lda vol
    cmp #15
    bcs !+
    inc vol
!:  lda cnt
    cmp #170
    bcc !+
    jsr clearTitle
    lda #0
    sta act_pic                        // pic 0: copy its colours in, then open
    lda #0
    sta ccol
    lda #<KOA_COL
    sta src
    lda #>KOA_COL
    sta src+1
    lda #<$d800
    sta dst
    lda #>$d800
    sta dst+1
    lda #ST_HOLD
    sta state
!:  jmp finish

//--- opening: curtain rolls up ---------------------------------------------
doOpen:
    lda vol
    cmp #15
    bcs !+
    inc vol
!:  inc t
    lda t
    cmp #EASE_STEPS
    bcc !+
    lda #ST_IDLE
    sta state
!:  jmp finish

//--- idle: keys ----------------------------------------------------------------
doIdle:
    lda #$ff                           // a joystick in port 1 shares $dc01: ignore picks while it moves
    sta $dc00
    lda $dc01
    and #$1f
    cmp #$1f
    beq !+
    jmp finish
!:
    #if AUTOTEST
        // test build (-define AUTOTEST): press 2, 4, 1 and RUN/STOP by itself
        inc autocnt
        bne !+
        inc autocnt+1
    !:  ldx autocnt+1
        lda autocnt
        cpx #0
        bne !+
        cmp #100
        bne !+
        lda #1
        sta act_pic
        jmp startClose
    !:  cpx #1
        bne !+
        cmp #$2c
        bne !+
        lda #1
        sta act_tune
        jmp startClose
    !:  cpx #1
        bne !+
        cmp #$f4
        bne !+
        lda #0
        sta act_pic
        jmp startClose
    !:  cpx #2
        bne !+
        cmp #$bc
        bne !+
        lda #ST_OCLOSE
        sta state
        jmp finish
    !:
    #endif
    lda #$7f                           // row 7: 1, 2
    sta $dc00
    lda $dc01
    sta tmp
    lda #$fd                           // row 1: 3, 4
    sta $dc00
    lda $dc01
    ldx #$ff
    stx $dc00
    tax                                // x = row 1
    lda tmp
    and #$01                           // '1'
    bne !+
    lda pic
    beq nokey
    lda #0
    sta act_pic
    jmp startClose
!:  lda tmp
    and #$08                           // '2'
    bne !+
    lda pic
    bne nokey
    lda #1
    sta act_pic
    jmp startClose
!:  txa
    and #$01                           // '3'
    bne !+
    lda tune
    beq nokey
    lda #0
    sta act_tune
    jmp startClose
!:  txa
    and #$08                           // '4'
    bne nokey
    lda tune
    bne nokey
    lda #1
    sta act_tune
startClose:
    lda #ST_CLOSE
    sta state
nokey:
    jmp finish

//--- closing: curtain rolls down, volume fades ---------------------------------
doClose:
    lda vol
    beq !+
    dec vol
!:  lda t
    beq closed
    dec t
    bne !+
closed:
    jsr beginHold
    lda #ST_HOLD
    sta state
!:  jmp finish

// the screen is fully covered: get the pending swap ready
beginHold:
    // silence the SID, stop the player
    lda #0
    sta music_on
    ldx #$18
!:  sta $d400,x
    dex
    bpl !-
    lda act_tune
    bmi !+
    tax
    lda tuneStashLo,x
    sta src
    lda tuneStashHi,x
    sta src+1
    lda #<TUNE
    sta dst
    lda #>TUNE
    sta dst+1
    lda tuneChunks,x
    sta ccount
    rts
!:  lda act_pic
    bne !+                             // camel needs no colour RAM
    lda #0
    sta ccol
    lda #<KOA_COL
    sta src
    lda #>KOA_COL
    sta src+1
    lda #<$d800
    sta dst
    lda #>$d800
    sta dst+1
!:  rts

//--- hold: screen covered, copy a slice per frame ------------------------------
doHold:
    lda act_tune
    bmi picPhase
    lda ccount
    beq tuneDone
    lda #64
    jsr copy_n
    dec ccount
    jmp finish
tuneDone:
    ldx act_tune
    lda tuneInitLo,x
    sta init_call+1
    lda tuneInitHi,x
    sta init_call+2
    lda tunePlayLo,x
    sta play_call+1
    lda tunePlayHi,x
    sta play_call+2
    lda tuneA,x
    stx tune
    ldx #0
    ldy #0
init_call:
    jsr $0000
    lda #0
    sta tick
    lda #1
    sta music_on
    lda #$ff
    sta act_tune
    jmp finish
picPhase:
    lda act_pic
    bmi allDone
    sta pic
    bne picDone                        // camel: nothing to copy
    lda ccol
    cmp #14
    bcs picDone
    lda #60
    jsr copy_n
    inc ccol
    jmp finish
picDone:
    lda #$ff
    sta act_pic
    jmp finish
allDone:
    lda #ST_OPEN
    sta state
    jmp finish

//--- outro ---------------------------------------------------------------------
doOClose:
    lda vol
    beq !+
    dec vol
!:  lda t
    beq !+
    dec t
    bne ocDone
!:  lda #ST_OHOLD
    sta state
    lda #0
    sta cnt
    lda #0
    sta music_on
    ldx #$18
    lda #0
!:  sta $d400,x
    dex
    bpl !-
ocDone:
    jmp finish

doOHold:
    lda cnt
    bne !+
    FillRows($d800, $01, 8, 10)
    lda #0
    sta $d015
    jmp byed
!:  cmp #1
    bne !+
    Print2x2(strSee,  8, 13)
    jmp byed
!:  cmp #2
    bne !+
    Print2x2(strOn,   12, 8)
    jmp byed
!:  cmp #3
    bne byed
    Print2x2(strRDT,  16, 8)
byed:
    inc cnt
    lda cnt
    cmp #150
    bcc !+
    jmp exit_demo
!:  jmp finish

//------------------------------------------------------------------------------
// copy_n: copy A (<=128) bytes (we use 64 and 60: one slice of ~1000 cycles a frame) (src) -> (dst), advance both
//------------------------------------------------------------------------------
copy_n:
    sta cstep
    tay
    dey
!:  lda (src),y
    sta (dst),y
    dey
    bpl !-
    lda src
    clc
    adc cstep
    sta src
    bcc !+
    inc src+1
!:  lda dst
    clc
    adc cstep
    sta dst
    bcc !+
    inc dst+1
!:  rts

//------------------------------------------------------------------------------
// title / outro text (04: the 2x2 font, printed two rows at a time)
//------------------------------------------------------------------------------
.macro Print2x2(str, row, col) {
    ldx #0
    ldy #0
!:  lda str,x
    cmp #$ff
    beq !+
    sta TXT_SCR + row*40 + col,y
    clc
    adc #$40
    sta TXT_SCR + row*40 + 40 + col,y
    iny
    adc #$40
    sta TXT_SCR + row*40 + col,y
    adc #$40
    sta TXT_SCR + row*40 + 40 + col,y
    iny
    inx
    jmp !-
!:
}

.macro FillRows(base, value, firstRow, rowCount) {
    lda #value
    ldx #0
!:  sta base + firstRow*40,x
    sta base + firstRow*40 + rowCount*40 - 256,x
    inx
    bne !-
}

clearTitle:
    FillRows(TXT_SCR, $20, 8, 11)
    rts

//==============================================================================
// sprites (03): four sprites on sine tables, 9 bit X
//==============================================================================
.macro Spr(n, dx, dy) {
    lda phx+n
    clc
    adc #dx
    sta phx+n
    tax
    lda xlo,x
    sta $d000 + 2*n
    lda xhi,x
    lsr
    rol msb
    lda phy+n
    clc
    adc #dy
    sta phy+n
    tax
    lda ysin,x
    sta $d001 + 2*n
}
sprites:
    lda #0
    sta msb
    Spr(3, 5, 3)
    Spr(2, 3, 4)
    Spr(1, 2, 1)
    Spr(0, 1, 2)
    lda msb
    sta $d010
    rts

// 03: two sprite shapes drawn by script: a disc and a ring
.macro SpriteData() {
    .for (var shape=0; shape<2; shape++) {
        .for (var y=0; y<21; y++) {
            .for (var bx=0; bx<3; bx++) {
                .var b = 0
                .for (var bit=0; bit<8; bit++) {
                    .var x = bx*8+bit
                    .var d = sqrt(pow(x-11.5,2)+pow(y-10,2))
                    .var on = 0
                    .if (shape==0 && d<=10) .eval on = 1
                    .if (shape==1 && d<=10 && d>=6) .eval on = 1
                    .eval b = b*2 + on
                }
                .byte b
            }
        }
        .byte 0
    }
}

//==============================================================================
// 05: the scroller, in a scope
//==============================================================================
Scroller: {
update:
    lda sx
    sec
    sbc #2
    and #7
    sta sx
    ora #$c0                           // 38 column mode, text, xscroll
    sta scrollval
    lda sx
    cmp #6
    bne done                           // only when it wrapped 0 -> 6
    ldx #0
shift:
    lda TXT_SCR + SCROLL_ROW*40 + 1,x
    sta TXT_SCR + SCROLL_ROW*40,x
    lda TXT_SCR + SCROLL_ROW*40 + 41,x
    sta TXT_SCR + SCROLL_ROW*40 + 40,x
    inx
    cpx #39
    bne shift
    ldx txtpos
    lda text,x
    ldy half
    beq left
    clc
    adc #$80                           // right half: TR, BR
    sta TXT_SCR + SCROLL_ROW*40 + 39
    adc #$40
    sta TXT_SCR + SCROLL_ROW*40 + 79
    lda #0
    sta half
    inx
    lda text,x
    cmp #$ff
    bne store
    ldx #0
store:
    stx txtpos
    rts
left:
    sta TXT_SCR + SCROLL_ROW*40 + 39   // left half: TL, BL
    clc
    adc #$40
    sta TXT_SCR + SCROLL_ROW*40 + 79
    lda #1
    sta half
done:
    rts
}

//==============================================================================
// DATA
//==============================================================================
.encoding "screencode_upper"
text:
    .text "      KICKASS MEGADEMO BY RETRODUBTRVA ...  EVERY KICKASSEMBLER EXAMPLE IN ONE SCENE ...  "
    .text "PRESS 1 FOR THE KOALA PICTURE ... 2 FOR THE FLOYD STEINBERG CAMEL ... "
    .text "3 FOR DRIFT ... 4 FOR NIGHTSHIFT ... RUN STOP TO QUIT ...  "
    .text "ORIGINAL AMBIENT MUSIC BY RETRODUBTRVA ... MUSIC IRQ, SCRIPTING, FUNCTIONS, MULTILABELS, FILL, VIRTUAL, CONVERTED GRAPHICS, SCOPING, "
    .text "PSEUDO COMMANDS, PREPROCESSOR, NAMESPACES AND LIBRARIES, PSID IMPORT, KOALA IMPORT AND "
    .text "FLOYD STEINBERG DITHERING ...  ALL ASSEMBLED BY KICKASSEMBLER ...      "
    .byte $ff
strKick: .text "KICKASS"
         .byte $ff
strMega: .text "MEGADEMO"
         .byte $ff
strBy:   .text "BY RETRODUBTRVA"
         .byte $ff
strSee:  .text "SEE YOU"
         .byte $ff
strOn:   .text "ON THE SCENE"
         .byte $ff
strRDT:  .text "RETRODUBTRVA"
         .byte $ff

spritePtrs:  .byte SPR_PTR, SPR_PTR+1, SPR_PTR, SPR_PTR+1

dd00_pic:    .byte $02, $01              // bank 1 (Koala), bank 2 (camel)
d016_pic:    .byte $d8, $c8              // multicolour, hires
bg_pic:      .byte picture.getBackgroundColor(), BLACK

scrollColors:                            // 80 bytes: two rows, colour slides along the columns
    .for (var r = 0; r < 2; r++)
        .for (var c = 0; c < 40; c++)
            .byte List().add(WHITE, YELLOW, LIGHT_RED, LIGHT_BLUE, CYAN, LIGHT_GREEN, YELLOW, WHITE).get(((c>>1)+r) & 7)

// tunes
tuneStashLo: .byte <CALM_STASH, <NS_STASH
tuneStashHi: .byte >CALM_STASH, >NS_STASH
tuneChunks:  .byte 32, ceil(music.size/64)          // 64 byte slices
tuneInitLo:  .byte <TUNE, <music.init
tuneInitHi:  .byte >TUNE, >music.init
tunePlayLo:  .byte <(TUNE+3), <music.play
tunePlayHi:  .byte >(TUNE+3), >music.play
tuneA:       .byte 0, music.startSong-1
tuneMode:    .byte $10, $00               // $d418 mode nibble: Drift low-pass; Nightshift owns its own

// the curtain easing: rows of picture visible for t = 0..24
ease:
    .fill EASE_STEPS+1, round(PIC_ROWS*(1-cos(PI*i/EASE_STEPS))/2)

// two raster bars (blue and orange), one every 64 lines
.function barcol(n) {
    .var i = n & 63
    .var blue = List().add(BLACK, BLUE, LIGHT_BLUE, CYAN, WHITE)
    .var red  = List().add(BLACK, BROWN, RED, ORANGE, YELLOW)
    .var d1 = abs(i-32)
    .var d2 = abs(((i+32)&63)-32)
    .var l1 = max(0, 4 - floor(d1/2))
    .var l2 = max(0, 4 - floor(d2/2))
    .if (l1 >= l2) .return blue.get(l1)
    .return red.get(l2)
}
bartab:
    .fill 272, barcol(i)

// sprites: 9 bit X and Y sine tables (03: sinus())
xlo: .fill 256, <sinus(i, 138, 184, 256)
xhi: .fill 256, >sinus(i, 138, 184, 256)
ysin: .fill 256, sinus(i, 78, 140, 256)

//==============================================================================
//  GRAPHICS AND TUNES, placed in their banks
//==============================================================================
* = KOA_COL "Koala colour RAM copy"
    .fill picture.getColorRamSize(), picture.getColorRam(i)

* = $3c00 "d16buf" virtual
d16buf: .fill 256, 0

* = TXT_SCR "Text screen" virtual
    .fill 1000, 0

* = KOA_SCR "Koala screen RAM"
    .fill picture.getScreenRamSize(), picture.getScreenRam(i)

* = SPR_B1 "Sprites bank 1"
    SpriteData()

* = CHARSET "2x2 charset"
    .var charsetPic = LoadPicture("assets/2x2char.gif", List().add($000000, $ffffff))
    .fill $200, charsetPic.getSinglecolorByte(  2*(i>>3),   i&7)
    .fill $200, charsetPic.getSinglecolorByte(  2*(i>>3), 8+(i&7))
    .fill $200, charsetPic.getSinglecolorByte(1+2*(i>>3),   i&7)
    .fill $200, charsetPic.getSinglecolorByte(1+2*(i>>3), 8+(i&7))

* = KOA_BMP "Koala bitmap"
    .fill picture.getBitmapSize(), picture.getBitmap(i)

* = CAM_SCR "Camel screen RAM"
    .fill 1000, BLACK | (WHITE<<4)

* = SPR_B2 "Sprites bank 2"
    SpriteData()

* = CAM_BMP "Camel (Floyd-Steinberg)"
    .var pic1 = floydSteinberg("assets/camel.jpg")
    .fill 40*200, pic1.get(i)

* = TUNE "Drift (live)"
    CalmTune()

* = NS_STASH "Nightshift stash"
    .fill music.size, music.getData(i)

* = CALM_STASH "Drift stash"
    .pseudopc TUNE {
        CalmTune()
    }

//------------------------------------------------------------------------------
// 11: Floyd-Steinberg dithering as an assemble-time function
//------------------------------------------------------------------------------
.function floydSteinberg(filename) {
    .var width = 320
    .var height = 200
    .var picture = LoadPicture(filename)

    // intensity map
    .var intensityMap = List()
    .var maxInt = $0
    .var minInt = $ffffff
    .for (var y=0; y<height; y++) {
        .for (var x=0; x<width; x++) {
            .var rgb = picture.getPixel(x,y)
            .var intensity = sqrt(pow(rgb&$ff,2) + pow((rgb>>8)&$ff,2) + pow((rgb>>16)&$ff,2))
            .eval intensityMap.add(intensity)
            .eval maxInt = max(maxInt, intensity)
            .eval minInt = min(minInt, intensity)
        }
        .eval intensityMap.add(0)           // extra column catches overflow
    }
    .for (var x=0; x<width+1; x++)
        .eval intensityMap.add(0)           // extra row

    // dither
    .var limit = (maxInt+minInt)/2
    .for (var y=0; y<height; y++) {
        .for (var x=0; x<width; x++) {
            .var int = intensityMap.get(x+y*(width+1))
            .var selectedPixel = int < limit ? 0 : 1
            .var selectedIntensity = int < limit ? minInt : maxInt
            .var error = int - selectedIntensity
            .eval intensityMap.set(x+y*(width+1), selectedPixel)
            .var idx
            .eval idx = (x+1)+(y+0)*(width+1)
            .eval intensityMap.set(idx, intensityMap.get(idx) + error *7/16)
            .eval idx = (x-1)+(y+1)*(width+1)
            .eval intensityMap.set(idx, intensityMap.get(idx) + error *3/16)
            .eval idx = (x+0)+(y+1)*(width+1)
            .eval intensityMap.set(idx, intensityMap.get(idx) + error *5/16)
            .eval idx = (x+1)+(y+1)*(width+1)
            .eval intensityMap.set(idx, intensityMap.get(idx) + error *1/16)
        }
    }

    // to a char-ordered byte stream
    .var result = List()
    .for (var charY=0; charY<25; charY++) {
        .for (var charX=0; charX<40; charX++) {
            .for (var charRow=0; charRow<8; charRow++) {
                .var byte = 0
                .var idx = charX*8 + (charY*8+charRow)*(width+1)
                .for (var pixelNo=0; pixelNo<8; pixelNo++)
                    .eval byte=byte*2+intensityMap.get(idx+pixelNo)
                .eval result.add(byte)
            }
        }
    }
    .return result
}

//------------------------------------------------------------------------------
// exit: silence and hand the machine back to the KERNAL
//------------------------------------------------------------------------------
exit_demo:
    sei
    lda #$00
    sta $d01a
    sta $d015
    lda #$01
    sta $d019
    ldx #$18
    lda #0
!:  sta $d400,x
    dex
    bpl !-
    lda #$1b
    sta $d011
    lda #$37
    sta $01
    lda #$ff
    sta $dc00
                                      // no cli: the reset vector sei's itself
    jmp ($fffc)
