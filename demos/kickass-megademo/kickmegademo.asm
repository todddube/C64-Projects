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
.const AD_STASH  = $9100               // lesson 10: 80's Ad
.const FONT      = $5800               // the menu font: ROM charset copied to RAM at start-up
.const PAGE1     = $2000               // menu page screens, 25 rows x 40 columns each
.const PAGE2     = $8000
.const PAGECOL   = $0900               // 25 row colours per page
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
.label txtd018   = $1e                // $d018 value for the text screen (2x2 font or menu font)
.label menumode  = $1f                // 1 while the menu font + menu bars are active
.label mnext     = $24                // where the screen wipe leads: 0 launch, 1 menu, 2 outro
.label mpage     = $25
.label mrow      = $26
.label kprev     = $27
.label kpress    = $28                // new key this frame (0 none, 1-5 digits, 6 space, 7 run/stop)
.label ccp       = $29                // 16 bit: colour RAM row pointer
.label stoplatch = $2b
.label vk        = $2c                // AUTOTEST: virtual key
.label autoidx   = $2d
.label autowait  = $2e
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
.const ST_MENU   = 7
.const ST_MCLEAR = 8
.const ST_MDRAW  = 9
.const MENU_D018 = toD018(TXT_SCR, FONT)

//------------------------------------------------------------------------------
// 09 / 10 / 11 / 04: imported assets
//------------------------------------------------------------------------------
.var music   = LoadSid("assets/Nightshift.sid")
.var picture = LoadBinary("assets/picture.prg", BF_KOALA)
.var adsid   = LoadSid("assets/80s_Ad.sid")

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

    // the menu font: the ROM character set (uppercase/graphics), copied under the VIC
    lda #$33                           // character ROM visible at $d000
    sta $01
    ldx #0
!:  .for (var pg = 0; pg < 8; pg++) {
        lda $d000 + pg*$100,x
        sta FONT + pg*$100,x
    }
    inx
    bne !-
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
    sta menumode
    sta mnext
    sta mpage
    sta mrow
    sta kprev
    sta stoplatch
    sta vk
    sta autoidx
    sta autowait
    lda #toD018(TXT_SCR, CHARSET)
    sta txtd018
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
    lda txtd018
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
    lda menumode                       // the menu has no scroller: plain $c8 on every line
    beq doScroll
    lda #$c8
    jmp storeD16
doScroll:
    jsr Scroller.update
    lda scrollval
storeD16:
    ldx #16                            // $d016 for the scroller lines. One line early:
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
    // nibble + our fade volume). Nightshift and 80's Ad write it themselves on every
    // play call: leave it alone at full volume, and only fade it during transitions.
    lda vol
    ldx tune
    cmp #15
    bcs fullVol
    ora tuneMode,x
    sta $d418
    rts
fullVol:
    ldy tuneOwn,x
    bne mdone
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
    ldx txtd018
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
    jsr readKeys                       // -> kpress: the key that went down this frame
    lda kpress
    cmp #7
    bne notStop
    lda state                          // RUN/STOP: picture -> menu, menu -> outro and exit
    cmp #ST_MENU
    bne !+
    lda #2
    sta mnext
    lda #0
    sta mrow
    lda #ST_MCLEAR
    sta state
    jmp dispatch
!:  cmp #ST_IDLE
    bne notStop
    lda #1
    sta mnext
    lda #ST_CLOSE
    sta state
notStop:
dispatch:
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
!:  cmp #ST_MENU
    bne !+
    jmp doMenu
!:  cmp #ST_MCLEAR
    bne !+
    jmp doMClear
!:  cmp #ST_MDRAW
    bne !+
    jmp doMDraw
!:  jmp doOHold

//------------------------------------------------------------------------------
// readKeys: one scan per frame -> kpress (edge: only the frame a key goes down)
//   1..5 = the digit keys, 6 = SPACE, 7 = RUN/STOP.  A joystick in port 1 shares
//   $dc01 with the matrix: ignore the keyboard while it moves.
//------------------------------------------------------------------------------
readKeys:
    lda #0
    sta tmp                            // key this frame
    lda #$ff
    sta $dc00
    lda $dc01
    and #$1f
    cmp #$1f
    bne scanned
    lda #$7f                           // row 7: 1, 2, SPACE, RUN/STOP
    sta $dc00
    lda $dc01
    ldx #1
    lsr
    bcc keyFound                       // bit 0: '1'
    ldx #2
    lsr
    lsr
    lsr
    bcc keyFound                       // bit 3: '2'
    ldx #6
    lsr
    bcc keyFound                       // bit 4: SPACE
    ldx #7
    lsr
    lsr
    lsr
    bcc keyFound                       // bit 7: RUN/STOP
    lda #$fd                           // row 1: 3, 4
    sta $dc00
    lda $dc01
    ldx #3
    lsr
    bcc keyFound                       // bit 0: '3'
    ldx #4
    lsr
    lsr
    lsr
    bcc keyFound                       // bit 3: '4'
    lda #$fb                           // row 2: 5
    sta $dc00
    lda $dc01
    ldx #5
    lsr
    bcc keyFound                       // bit 0: '5'
    jmp scanned
keyFound:
    stx tmp
scanned:
    lda #$ff
    sta $dc00
    #if AUTOTEST
        jsr autoKey
    #endif
    lda tmp
    ldx kprev
    sta kprev
    cpx tmp
    bne !+
    lda #0                             // held: not a new press
!:  sta kpress
    rts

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
    lda menumode                       // colload operand = table - 51 + bidx
    bne menuBars
    lda #<(bartab-FIRST_LINE)
    ldx #>(bartab-FIRST_LINE)
    jmp setBars
menuBars:
    lda #<(barmenu-FIRST_LINE)
    ldx #>(barmenu-FIRST_LINE)
setBars:
    clc
    adc bidx
    sta colload+1
    txa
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
    lda #1
    sta mnext                          // after the colour copy: wipe to the menu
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
    lda kpress
    beq nokey
    cmp #6
    bcs nokey                          // SPACE / RUN/STOP are not picks here
    jsr selectItem
    lda #0
    sta mnext
    lda #ST_CLOSE
    sta state
nokey:
    jmp finish

// A = key 1..5 -> act_pic / act_tune ($ff = unchanged)
selectItem:
    ldx #$ff
    stx act_pic
    stx act_tune
    cmp #1
    bne !+
    lda #0
    sta act_pic                        // Koala
    rts
!:  cmp #2
    bne !+
    lda #1
    sta act_pic                        // camel
    rts
!:  sec
    sbc #3
    sta act_tune                       // 0 Drift, 1 Nightshift, 2 80's Ad
    rts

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
    lda mnext
    beq launchHold
    lda #0                             // RUN/STOP: wipe the text screen, then the menu
    sta mrow
    lda #ST_MCLEAR
    sta state
    jmp finish
launchHold:
    jsr beginHold
    lda #ST_HOLD
    sta state
!:  jmp finish

// the screen is fully covered: get the pending swap ready
beginHold:
    lda act_tune
    bmi picSetup
    // silence the SID, stop the player (only for a tune swap: a picture swap
    // leaves the music running, it just rides the volume fade)
    lda #0
    sta music_on
    ldx #$18
!:  sta $d400,x
    dex
    bpl !-
    ldx act_tune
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
picSetup:
    lda act_pic
    bne !+                             // camel needs no colour RAM
colSetup:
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
    lda act_pic
    bne !+
    jsr colSetup                       // coming back from the menu: Koala colours again
!:  jmp finish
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
    lda mnext
    beq !+
    lda #0                             // first time: wipe to the menu instead of opening
    sta mrow
    lda #ST_MCLEAR
    sta state
    jmp finish
!:  lda #ST_OPEN
    sta state
    jmp finish

//==============================================================================
// THE MENU: its own 1x1 font (the ROM set, copied to $5800), dark blue bars behind it.
//   ST_MCLEAR  wipes the text screen two rows a frame (and fades the music)
//   ST_MDRAW   writes one menu row (40 chars + its colour) a frame
//   ST_MENU    waits for a key: 1-5 launch, SPACE flips the page, RUN/STOP quits
//==============================================================================
doMenu:
    lda vol
    cmp #15
    bcs !+
    inc vol
!:  jsr titleCycle
    lda kpress
    beq menuDone
    cmp #6
    bne !+
    lda mpage                          // SPACE: the other page
    eor #1
    sta mpage
    lda #0
    sta mrow
    lda #ST_MDRAW
    sta state
    jmp menuDone
!:  cmp #6
    bcs menuDone                       // RUN/STOP was handled in logic
    jsr selectItem
    lda act_tune
    bmi !+
    lda pic                            // a tune pick still has to restore the picture's colours
    sta act_pic
!:  lda #0
    sta mnext                          // wipe, then launch
    sta mrow
    lda #ST_MCLEAR
    sta state
menuDone:
    jmp finish

// the title row cycles through a rainbow
titleCycle:
    lda frame
    lsr
    and #15
    tay
    ldx #0
!:  lda rainbow,y
    sta $d800,x
    iny
    tya
    and #15
    tay
    inx
    cpx #40
    bne !-
    rts

doMClear:
    lda vol
    beq !+
    dec vol
!:  ldy #2
clrRow:
    lda mrow
    cmp #25
    bcs clrDone
    tax
    lda rowLo,x
    sta dst
    lda rowHi,x
    sta dst+1
    tya
    pha
    ldy #39
    lda #$20
!:  sta (dst),y
    dey
    bpl !-
    pla
    tay
    inc mrow
    dey
    bne clrRow
    jmp finish
clrDone:
    lda mnext
    beq clrLaunch
    cmp #2
    beq clrOutro
    lda #1                             // -> menu
    sta menumode
    lda #MENU_D018
    sta txtd018
    lda #0
    sta $d015                          // no sprites over the text
    sta mrow
    lda #ST_MDRAW
    sta state
    jmp finish
clrOutro:
    jsr restoreScreen
    lda #0
    sta menumode
    lda #toD018(TXT_SCR, CHARSET)
    sta txtd018
    lda #ST_OCLOSE
    sta state
    jmp finish
clrLaunch:
    lda #0                             // -> a picture / tune pick
    sta menumode
    lda #toD018(TXT_SCR, CHARSET)
    sta txtd018
    jsr restoreScreen
    jsr beginHold
    lda #ST_HOLD
    sta state
    jmp finish

// sprites back on, scroller colours back (the menu overwrote colour RAM)
restoreScreen:
    lda #$0f
    sta $d015
    ldx #79
!:  lda scrollColors,x
    sta $d800 + SCROLL_ROW*40,x
    dex
    bpl !-
    rts

doMDraw:
    lda mrow
    bne !+
    lda mpage                          // first row: point at the page
    tax
    lda pageLo,x
    sta src
    lda pageHi,x
    sta src+1
    lda #<TXT_SCR
    sta dst
    lda #>TXT_SCR
    sta dst+1
!:  lda #40
    jsr copy_n                         // screen row
    lda mpage                          // colour row
    beq !+
    lda #25
!:  clc
    adc mrow
    tax
    lda PAGECOL,x
    pha
    ldx mrow
    lda rowLo,x
    sta ccp
    lda rowHi,x
    clc
    adc #$98                           // $4000 -> $d800
    sta ccp+1
    pla
    ldy #39
!:  sta (ccp),y
    dey
    bpl !-
    inc mrow
    lda mrow
    cmp #25
    bcc !+
    lda #ST_MENU
    sta state
!:  jmp finish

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
    // lesson 11: the ball sprite from the sprite lessons (shape 3)
    .byte   0,   0,   0,   0, 126,   0,   1, 255, 128,   3, 255, 192,   7, 249, 224
    .byte   7, 252, 224,  15, 254, 240,  15, 254, 240,  31, 255, 248,  31, 255, 248
    .byte  31, 255, 248,  31, 255, 248,  31, 255, 248,  15, 255, 240,  15, 255, 240
    .byte   7, 255, 224,   7, 255, 224,   3, 255, 192,   1, 255, 128,   0, 126,   0
    .byte   0,   0,   0,   0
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

#if AUTOTEST
// test build (-define AUTOTEST): a scripted walk through the whole menu. Each step
// waits <n> frames in a state, then "presses" a key: 2, 4, RUN/STOP (menu), SPACE, 5,
// RUN/STOP, 1, RUN/STOP, RUN/STOP (outro).
autoKey:
    ldx autoidx
    lda autoState,x
    cmp state
    bne akDone
    inc autowait
    lda autowait
    cmp autoWaitT,x
    bcc akDone
    lda #0
    sta autowait
    inc autoidx
    lda autoKeyT,x
    sta tmp
akDone:
    rts
autoState: .byte ST_MENU, ST_IDLE, ST_IDLE, ST_MENU, ST_MENU, ST_IDLE, ST_MENU, ST_IDLE, ST_MENU, $ff
autoWaitT: .byte 40,      90,       100,      30,      30,      100,      30,      80,       30,      0
autoKeyT:  .byte 2,       4,        7,        6,       5,       7,        1,       7,        7,       0
#endif

//==============================================================================
// DATA
//==============================================================================
.encoding "screencode_upper"
text:
    .text "      KICKASS MEGADEMO BY RETRODUBTRVA ...  EVERY KICKASSEMBLER EXAMPLE IN ONE SCENE ...  "
    .text "1 KOALA ... 2 FLOYD STEINBERG CAMEL ... 3 DRIFT ... 4 NIGHTSHIFT ... 5 EIGHTY'S AD ... "
    .text "RUN STOP TAKES YOU BACK TO THE MENU ...  "
    .text "ORIGINAL AMBIENT MUSIC BY RETRODUBTRVA ... MUSIC IRQ, SCRIPTING, FUNCTIONS, MULTILABELS, FILL, VIRTUAL, CONVERTED GRAPHICS, SCOPING, "
    .text "PSEUDO COMMANDS, PREPROCESSOR, NAMESPACES AND LIBRARIES, PSID IMPORT, KOALA IMPORT AND "
    .text "FLOYD STEINBERG DITHERING ...  PLUS THE LESSONS: SID TUNE AND SPRITE BALL ...  ALL ASSEMBLED BY KICKASSEMBLER ...      "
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

spritePtrs:  .byte SPR_PTR, SPR_PTR+2, SPR_PTR+1, SPR_PTR+2     // disc, lesson-11 ball, ring, ball

dd00_pic:    .byte $02, $01              // bank 1 (Koala), bank 2 (camel)
d016_pic:    .byte $d8, $c8              // multicolour, hires
bg_pic:      .byte picture.getBackgroundColor(), BLACK

scrollColors:                            // 80 bytes: two rows, colour slides along the columns
    .for (var r = 0; r < 2; r++)
        .for (var c = 0; c < 40; c++)
            .byte List().add(WHITE, YELLOW, LIGHT_RED, LIGHT_BLUE, CYAN, LIGHT_GREEN, YELLOW, WHITE).get(((c>>1)+r) & 7)

// tunes: 0 Drift (original), 1 Nightshift (example 09), 2 80's Ad (lesson 10)
tuneStashLo: .byte <CALM_STASH, <NS_STASH, <AD_STASH
tuneStashHi: .byte >CALM_STASH, >NS_STASH, >AD_STASH
tuneChunks:  .byte ceil((calmStashEnd-CALM_STASH)/64), ceil(music.size/64), ceil(adsid.size/64)    // 64 byte slices
tuneInitLo:  .byte <TUNE, <music.init, <adsid.init
tuneInitHi:  .byte >TUNE, >music.init, >adsid.init
tunePlayLo:  .byte <(TUNE+3), <music.play, <adsid.play
tunePlayHi:  .byte >(TUNE+3), >music.play, >adsid.play
tuneA:       .byte 0, music.startSong-1, adsid.startSong-1
tuneMode:    .byte $10, $00, $00          // $d418 mode nibble: Drift low-pass; the others own theirs
tuneOwn:     .byte 0, 1, 1                // 1 = the tune writes $d418 itself

// menu: row addresses, page table, title rainbow, dark bars
rowLo: .fill 25, <(TXT_SCR + i*40)
rowHi: .fill 25, >(TXT_SCR + i*40)
pageLo: .byte <PAGE1, <PAGE2
pageHi: .byte >PAGE1, >PAGE2
rainbow: .byte RED, ORANGE, YELLOW, LIGHT_GREEN, GREEN, CYAN, LIGHT_BLUE, BLUE, PURPLE, LIGHT_RED, ORANGE, YELLOW, WHITE, YELLOW, ORANGE, LIGHT_RED
.function menubarcol(n) {
    .var d = abs((n&63)-32)
    .if (d <= 5) .return BLUE
    .if (d <= 9) .return DARK_GREY
    .return BLACK
}
barmenu:
    .fill 272, menubarcol(i)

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

//------------------------------------------------------------------------------
// the two menu pages (40 x 25 screen codes) and the colour of each row
//------------------------------------------------------------------------------
.encoding "screencode_upper"
.macro Row(str, col) {
    .text str
    .fill 40 - str.size(), $20
}
* = PAGE1 "Menu page 1: the tour"
    Row("    KICKASS  MEGADEMO  -  MAIN MENU", 0)
    Row("         BY RETRODUBTRVA", 0)
    Row("  ======================================", 0)
    Row(" 1  KOALA PICTURE               (EX 10)", 0)
    Row("    MULTICOLOUR BITMAP, DECODED BY", 0)
    Row("    LOADBINARY(BF_KOALA) AT ASSEMBLY", 0)
    Row(" 2  FLOYD-STEINBERG CAMEL       (EX 11)", 0)
    Row("    A JPG DITHERED TO 1 BIT BY A", 0)
    Row("    KICKASS FUNCTION WHILE ASSEMBLING", 0)
    Row(" 3  DRIFT: AMBIENT ORIGINAL   (CALM.ASM)", 0)
    Row("    3 VOICES + FILTER SWEEP, WRITTEN", 0)
    Row("    AS A KICKASS MACRO, NTSC TUNED", 0)
    Row(" 4  NIGHTSHIFT                  (EX 09)", 0)
    Row("    A PSID FILE IMPORTED WITH LOADSID,", 0)
    Row("    PLAYED FROM THE RASTER IRQ (EX 01)", 0)
    Row(" 5  EIGHTY'S AD              (LESSON 10)", 0)
    Row("    THE COURSE'S SID TUNE, SAME PLAYER", 0)
    Row("", 0)
    Row("  EVERY PICK: RASTER-BAR CURTAIN CLOSES,", 0)
    Row("  THE SWAP HAPPENS UNSEEN, THEN IT OPENS", 0)
    Row("", 0)
    Row("  INSIDE A DEMO:  RUN/STOP = BACK HERE", 0)
    Row("  HERE: SPACE = NEXT PAGE", 0)
    Row("        RUN/STOP = SAY GOODBYE AND EXIT", 0)
    Row("  PRESS 1 2 3 4 5 TO START", 0)

* = PAGE2 "Menu page 2: what is what"
    Row("  THE ELEVEN KICKASSEMBLER EXAMPLES", 0)
    Row("  ======================================", 0)
    Row("  01 MUSIC IRQ    TUNE FROM A RASTER IRQ", 0)
    Row("  02 SCRIPTING    THE BANNER AT ASSEMBLY", 0)
    Row("  03 FUNCTIONS    SINE TABLES, SPRITES", 0)
    Row("  04 GRAPHICS     GIF TO THE 2X2 FONT", 0)
    Row("  05 SCOPING      SCROLLER IN A SCOPE", 0)
    Row("  06 PSEUDO CMDS  MOV, MOV16, PAUSE", 0)
    Row("  07 PREPROCESSOR DEBUG/AUTOTEST #IF", 0)
    Row("  08 LIBRARIES    #IMPORT MYSTDLIBS", 0)
    Row("  09 PSID IMPORT  NIGHTSHIFT     (KEY 4)", 0)
    Row("  10 KOALA IMPORT THE PICTURE    (KEY 1)", 0)
    Row("  11 FLOYD-STEIN. THE CAMEL      (KEY 2)", 0)
    Row("", 0)
    Row("  FROM THE LESSONS (C64_LESSONS)", 0)
    Row("  ======================================", 0)
    Row("  10      80'S AD SID TUNE       (KEY 5)", 0)
    Row("  11      BALL SPRITE: 2 OF THE 4", 0)
    Row("          BOUNCING SPRITES", 0)
    Row("  01-09   STAND-ALONE DRILLS (TEXT,", 0)
    Row("          SCROLL, CHARSET): RUN THEM", 0)
    Row("          FROM THEIR OWN FOLDERS", 0)
    Row("", 0)
    Row("  SPACE = BACK TO PAGE 1", 0)
    Row("  RUN/STOP = EXIT", 0)

.errorif (PAGE1+1000 > $2400), "page 1 must stay below the code at $2400"

* = PAGECOL "Menu row colours"
    // page 1
    .byte YELLOW, WHITE, GREY
    .byte LIGHT_GREEN, CYAN, CYAN, LIGHT_GREEN, CYAN, CYAN, LIGHT_GREEN, CYAN, CYAN
    .byte LIGHT_GREEN, CYAN, CYAN, LIGHT_GREEN, CYAN, GREY
    .byte LIGHT_BLUE, LIGHT_BLUE, GREY, ORANGE, ORANGE, ORANGE, YELLOW
    // page 2
    .byte YELLOW, GREY
    .fill 11, LIGHT_GREEN + (CYAN-LIGHT_GREEN)*(i&1)
    .byte GREY, YELLOW, GREY, LIGHT_GREEN, CYAN, CYAN, LIGHT_BLUE, LIGHT_BLUE, LIGHT_BLUE, GREY, ORANGE, ORANGE

* = AD_STASH "80's Ad stash"
    .fill adsid.size, adsid.getData(i)

* = TUNE "Drift (live)"
    CalmTune()

* = NS_STASH "Nightshift stash"
    .fill music.size, music.getData(i)

* = CALM_STASH "Drift stash"
    .pseudopc TUNE {
        CalmTune()
    }
calmStashEnd:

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
