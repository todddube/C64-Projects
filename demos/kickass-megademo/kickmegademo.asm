//==============================================================================
//  KICKASS MEGADEMO   by RetroDubTRVA
//
//  The eleven official KickAssembler examples, each grown into an effect scene.
//  This file is the engine (IRQ chain, menu, transitions, tunes); scenes.asm holds
//  the eleven scenes, data.asm the tables, texts and graphics, calm.asm the tune DRIFT.
//
//   01 MUSIC IRQ       ring of copper bars, kicked by the music (per line $d021/$d020)
//   02 SCRIPTING       spiral tunnel, all geometry computed by the assembler's scripts
//   03 FUNCTIONS       40 shaded balls from 8 sprites, on sine tables
//   04 GRAPHICS        the GIF font as a 128 pixel tall LED scroller
//   05 SCOPING         DYCP: every letter on its own height, three waves
//   06 PSEUDOCOMMANDS  dithered plasma
//   07 PREPROCESSOR    fire (#define BLUEFIRE builds the other version)
//   08 LIBRARIES       tech-tech: a logo bent per raster line ($d016 + $d018)
//   09 PSID IMPORT     spectrum analyser on the real SID register stream
//   10 KOALA IMPORT    the picture under water (per line $d016)
//   11 FLOYD-STEINBERG the dithered camel in flowing colours
//
//  MENU   CRSR or joystick 2 + RETURN/fire, or 1-9 and 0.  T tour, M next tune,
//         RUN/STOP goodbye + exit.       SCENE   SPACE next, M tune, RUN/STOP menu.
//
//  FRAME (NTSC, 263 lines, 65 cycles/line, KERNAL out: $01=$35)
//   IRQ A  line 252   video mode, music, state machine, keys, sprites, scroller
//   IRQ K  optional   the scene's own line kernel or sprite multiplexer (rows 0-20)
//   IRQ R  seam-3     mode seam, then polled $d021/$d016/$d020 bars down to line 250
//   main thread       scene set-up and the heavy rendering
//  If IRQ A overruns the next IRQ's line, it jumps straight into it (armNext): a late
//  frame shows a line or two wrong instead of dropping.
//
//  The players run with I/O banked OUT, so their SID writes land in the RAM under
//  $d400; the frame is then copied to the SID. That gives every effect the full
//  register state, and one fade that works for every tune.
//
//  The program covers $0801-$dfff, RAM under I/O included, so it only starts through
//  the crunched file: ./build.sh  ->  bin/kickmegademo.prg
//==============================================================================

#import "Libs/MyStdLibs.lib"        // 08: mov, mov16, pause, ClearScreen...
#import "calm.asm"                   // DRIFT, the original ambient tune (CalmTune macro)

// 07: preprocessor switches ( -define NAME on the command line works too)
// #define DEBUG                      // CPU time of IRQ A as a white border
// #define BLUEFIRE                   // scene 7 burns blue

//------------------------------------------------------------------------------
// 02: assemble-time scripting: the banner, printed by every build
//------------------------------------------------------------------------------
.print ""
.print "KICKASS MEGADEMO by RetroDubTRVA"
.print "================================"
.var banner = List().add("Music IRQ", "Scripting", "Functions", "Graphics", "Scoping", "Pseudo", "Preprocessor", "Libraries", "PSID", "Koala", "Floyd-Steinberg")
.for (var n = 0; n < banner.size(); n++) .print "  " + (n+1) + ". " + banner.get(n)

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
.const TUNE      = $1000               // the live tune
.const D16BUF    = $0400               // $d016 per raster line, for IRQ R
.const LINEBUF   = $0500               // colour per raster line: menu bar, copper bars
.const COLV      = $0600               // row engine: one value per column
.const MUXBUF    = $0700               // scene 3: 2 buffers of 5 rows of 25 registers
                                       // ($0400-$07ff exist at run time only)
// VIC bank 1
.const TXT_SCR   = $4000
.const SPR_B1    = $4800
.const CHARSET   = $5000               // 2x2 font
.const FONT      = $5800               // menu font: ROM charset, copied at start-up
// VIC bank 2
.const CAM_SCR   = $8400
.const SPR_B2    = $8800
.const CAM_BMP   = $a000
// stashes
.const CALM_STASH = $8c00
.const NS_STASH  = $ba40
.const AD_STASH  = $d440               // RAM under I/O
// VIC bank 3: work area of the scenes, built at run time
.const S3        = $cc00
.const WORK      = $e000

.function toSpritePtrOf(addr) { .return (addr&$3fff)/$40 }
.const SPR_PTR   = toSpritePtrOf(SPR_B1)
.errorif toSpritePtrOf(SPR_B1) != toSpritePtrOf(SPR_B2), "sprite data must sit at the same offset in both banks"

.const PIC_ROWS   = 21                // rows of scene shown when fully open
.const CELLS      = PIC_ROWS*40
.const FIRST_LINE = 51                // first display line (25 rows, YSCROLL 3)
.const EASE_STEPS = 24
.const SCROLL_ROW = 22                // 2x2 scroller on rows 22 and 23
.const SCENES     = 13
.const TITLE_MIN  = 75                // frames a title card stays at least
.const TOUR_TIME  = 900               // frames per scene in the tour
.const MENU_WAIT  = 1500              // frames without a key before the tour starts
.const MENU_ROW   = 3                 // screen row of the first menu entry

// zero page. $f8-$fd belong to the tunes.
.label ntsc      = $02
.label frame     = $03
.label tick      = $04
.label state     = $05
.label t         = $06
.label cnt       = $07
.label scene     = $08
.label target    = $09                // scene to launch next
.label tune      = $0a
.label vol       = $0b
.label voltgt    = $0c
.label sx        = $0d
.label half      = $0e
.label msb       = $0f
.label rows      = $10
.label seam_line = $11
.label kend      = $12                // last line + 1 of a scene kernel
.label music_on  = $13
.label tmp       = $14
.label scrollval = $15
.label bidx      = $16
.label dd00_txt  = $17
.label txtd018   = $18
.label menumode  = $19
.label mnext     = $1a                // after the wipe: 0 launch, 1 menu, 2 outro
.label mrow      = $1b
.label kprev     = $1c
.label kpress    = $1d
.label sel       = $1e
.label bary      = $1f                // raster line of the menu bar, eased
.label src       = $20                // 16 bit, IRQ
.label dst       = $22                // 16 bit, IRQ
.label tptr      = $24                // 16 bit, scroll text
.label initreq   = $26                // IRQ -> main: 1 set the scene up, 2 colours, 0 done
.label runmain   = $27                // scene rendering allowed
.label spren     = $28                // $d015 outside the multiplexer
.label tline     = $29
.label mreq      = $2a                // IRQ -> main: next tune
.label tour      = $2b
.label idlecnt   = $2c                // 16 bit
.label seldirty  = $2e
.label stoplatch = $2f
.label phx       = $30                // 4 bytes
.label phy       = $34                // 4 bytes
// the scene's video mode, written by its set-up or frame routine
.label vbank     = $38                // $dd00 bits
.label vd018     = $39
.label vd016     = $3a
.label vd011     = $3b
.label vbg       = $3c
.label kvec      = $3d                // 16 bit: scene kernel IRQ, high byte 0 = none
.label kline     = $3f
.label fvec      = $40                // 16 bit: scene frame routine (IRQ)
.label mvec      = $42                // 16 bit: scene main routine
.label msrc      = $44                // 16 bit, main thread
.label mdst      = $46                // 16 bit, main thread
.label mt        = $48                // main thread temps
.label mt2       = $49
.label mt3       = $4a
.label mt4       = $4b
.label rnd       = $4c                // 16 bit
.label mclk      = $4e                // main thread's copy of frame
.label nvec      = $4f                // 16 bit: next IRQ handler, body address
.label sidz      = $52                // 25 bytes: this frame's SID registers
.label sv        = $6c                // 20 bytes of scene variables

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
.const ST_HCOL   = 10

.const K_UP = $10
.const K_DOWN = $11
.const K_GO = $12
.const K_SPACE = $13
.const K_STOP = $14
.const K_TUNE = $15
.const K_TOUR = $16

.const TITLE_D018 = toD018(TXT_SCR, CHARSET)
.const MENU_D018 = toD018(TXT_SCR, FONT)

// test builds:  :scene=N starts scene N (1-11) right after the title
.const AUTOSCENE = cmdLineVars.containsKey("scene") ? cmdLineVars.get("scene").asNumber() : 0

//------------------------------------------------------------------------------
// 09 / 10: imported assets
//------------------------------------------------------------------------------
.var music   = LoadSid("assets/Nightshift.sid")
.var picture = LoadBinary("assets/picture.prg", BF_KOALA)
.var adsid   = LoadSid("assets/80s_Ad.sid")

BasicUpstart2(start)

//==============================================================================
//  IRQ entry and exit. $01 is saved because the main thread copies from the RAM
//  under I/O with everything banked out.
//==============================================================================
.pseudocommand irqIn {
    pha
    txa
    pha
    tya
    pha
    lda $01
    pha
    mov #$35 : $01
    mov #$ff : $d019
}

* = $1e00 "Code"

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
    ldx #0                             // only codes 0-63: scenes 7-11 fill the rest
!:  lda $d000,x
    sta FONT,x
    lda $d100,x
    sta FONT+$100,x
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
    lda ntsc                          // variables: all zero, then the exceptions
    ldx #frame
    ldy #0
!:  sty $00,x
    inx
    cpx #$80
    bne !-
    sta ntsc
    lda $dd00
    and #$fc
    ora #$02
    sta dd00_txt
    lda #TITLE_D018
    sta txtd018
    lda #$0f
    sta spren
    lda #$06
    sta sx
    lda #15
    sta voltgt
    lda #$a7
    sta rnd
    lda #$3c
    sta rnd+1
    lda #$ff
    sta tune
    mov16 #scrollIntro : tptr
    lda #FIRST_LINE+MENU_ROW*8-1
    sta bary
    ldx #3                             // sprite phases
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

    ldx #0
!:  lda #$c0
    sta D16BUF,x
    lda #0
    sta LINEBUF,x
    inx
    bne !-
    lda #BLACK
    sta $d020
    sta $d021

    ClearScreen(TXT_SCR, $20)
    ldx #3
!:  lda spritePtrs,x
    sta TXT_SCR+$3f8,x
    sta CAM_SCR+$3f8,x
    dex
    bpl !-
    jsr scrollCols
    jsr plainSprites
    jsr clearSid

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
    lda #0                             // tune 0: Drift
    jsr loadTune

//==============================================================================
// The main thread: set-up on request, tune swaps, scene rendering
//==============================================================================
mainLoop:
    lda initreq
    beq noInit
    cmp #1
    bne !+
    jsr setupScene
    jmp initDone
!:  ldx scene
    lda scColLo,x
    sta mvecj+1
    lda scColHi,x
    sta mvecj+2
mvecj:
    jsr $0000
initDone:
    lda #0
    sta initreq
    jmp mainLoop
noInit:
    lda mreq
    beq !+
    lda #0
    sta mreq
    ldx tune
    inx
    cpx #3
    bcc useTune
    ldx #0
useTune:
    txa
    jsr loadTune
!:  lda runmain
    beq mainLoop
    lda mvec+1
    beq mainLoop
    jsr callMain
    jmp mainLoop
callMain:
    jmp (mvec)

// the scene in 'scene': its tune (after a fade), default registers, its own set-up
setupScene:
    jsr scrollCols
    ldx scene
    lda scTune,x
    bmi keepTune
    cmp tune
    beq keepTune
    pha
    lda #0
    sta voltgt
!:  lda vol
    bne !-
    pla
    jsr loadTune
    lda #15
    sta voltgt
keepTune:
    lda #0
    sta kvec+1
    sta mvec+1
    sta vbg
    sta $d015
    ldx #19
!:  sta sv,x
    dex
    bpl !-
    jsr plainSprites
    mov16 #noFrame : fvec
    lda #$00                           // bank 3 unless the scene says otherwise
    sta vbank
    lda #$c8
    sta vd016
    lda #$1b
    sta vd011
    lda #toD018(S3, WORK)
    sta vd018
    lda #48
    sta kline
    ldx scene
    lda scSpr,x
    sta spren
    lda scInitLo,x
    sta initj+1
    lda scInitHi,x
    sta initj+2
initj:
    jmp $0000
noFrame:
    rts

plainSprites:                          // the four bouncing sprites
    lda #$00
    sta $d01b
    sta $d01c
    sta $d017
    sta $d01d
    ldx #3
!:  lda spriteCols,x
    sta $d027,x
    dex
    bpl !-
    rts

//------------------------------------------------------------------------------
// loadTune: A = tune. Stops the player, copies the tune to $1000 and starts it.
// Everything runs with I/O out ($34): the 80's Ad stash is in the RAM under it, and the
// init routine's SID writes belong in the shadow, like the player's.
//------------------------------------------------------------------------------
loadTune:
    ldx #0
    stx music_on
    sta tune
    tax
    lda tuneStashLo,x
    sta msrc
    lda tuneStashHi,x
    sta msrc+1
    lda #<TUNE
    sta mdst
    lda #>TUNE
    sta mdst+1
    jsr waitFrame
    jsr clearSid
    lda #$34
    sta $01
    ldx tune
    lda tunePages,x
    tax
    jsr copyPages
    ldx #$18
    lda #0
!:  sta $d400,x
    dex
    bpl !-
    lda #$0f                           // for a tune that never sets the volume
    sta $d418
    ldx tune
    lda tuneInitLo,x
    sta init_call+1
    lda tuneInitHi,x
    sta init_call+2
    lda tunePlayLo,x
    sta play_call+1
    lda tunePlayHi,x
    sta play_call+2
    lda tuneA,x
    ldx #0
    ldy #0
init_call:
    jsr $0000
    lda #$35
    sta $01
    lda #0
    sta tick
    lda #1
    sta music_on
    sta seldirty                       // the menu shows the tune's name
    rts

clearSid:
    ldx #$18
    lda #0
!:  sta $d400,x
    dex
    bpl !-
    rts

// copy X pages (msrc) -> (mdst)
copyPages:
    ldy #0
!:  lda (msrc),y
    sta (mdst),y
    iny
    bne !-
    inc msrc+1
    inc mdst+1
    dex
    bne !-
    rts

waitFrame:
    lda frame
!:  cmp frame
    beq !-
    rts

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
    irqIn
irqAb:
    #if DEBUG
        lda #WHITE
        sta $d020
    #endif

    // ---- video mode for the top of the screen -----------------------------
    lda rows
    beq topText
    lda dd00_txt
    and #$fc
    ora vbank
    sta $dd00
    lda vd018
    sta $d018
    lda vd016
    sta $d016
    lda vd011
    sta $d011
    lda vbg
    sta $d021
    jmp topDone
topText:
    jsr textMode
topDone:
    lda rows
    beq !+
    lda spren                          // sprites live above the seam only
!:  sta $d015
    inc frame
    jsr playMusic
    jsr logic
    lda spren
    beq !+
    jsr sprites
!:  lda runmain
    beq !+
    jsr callFrame
!:  lda rows                           // the curtain may have closed in this very frame, after
    bne !+                             // the scene's mode went in at the top: all text now
    sta $d015
    jsr textMode
!:  lda menumode                       // the menu has no scroller
    beq doScroll
    lda #$c0
    jmp storeD16
doScroll:
    jsr Scroller.update
    lda scrollval
storeD16:                              // x scroll from row 21 on; above it stays 0
    .for (var r = 21; r < 25; r++) sta D16BUF + r*8 + FIRST_LINE + 1

    // next: the scene's kernel if it has one, or the seam
    lda rows
    beq seamNext
    lda kvec+1
    beq seamNext
    sta nvec+1
    lda kvec
    sta nvec
    lda kline
    sta tline
    #if DEBUG
        lda #BLACK
        sta $d020
    #endif
    jmp armNext
callFrame:
    jmp (fvec)
textMode:
    lda dd00_txt
    sta $dd00
    lda txtd018
    sta $d018
    lda #$c0                           // 38 columns: no edge ever shows, border = background
    sta $d016
    lda #$1b
    sta $d011
    lda #BLACK
    sta $d021
    rts

seamNext:
    #if DEBUG
        lda #BLACK
        sta $d020
    #endif
    mov16 #irqR : nvec
    lda seam_line
    sec
    sbc #3
    sta tline
// arm the IRQ (nvec) at line tline. If that line is already here or gone, run it now.
armNext:
    lda nvec
    sta $fffe
    lda nvec+1
    sta $ffff
    lda tline
    sta $d012
    lda $d011
    bmi irqLeave                       // still at the bottom of the frame
    lda $d012
    cmp #250
    bcs irqLeave
    adc #1                             // carry clear
    cmp tline
    bcc irqLeave
    mov #252 : $d012                   // first, or line tline could still latch a second IRQ
    mov #$ff : $d019
    lda nvec                           // skip the register save: we are inside one
    clc
    adc #irqAb-irqA
    sta nvec
    bcc !+
    inc nvec+1
!:  jmp (nvec)

irqLeave:
    pla
    sta $01
    pla
    tay
    pla
    tax
    pla
    rti

//------------------------------------------------------------------------------
// music: play with I/O out, take the registers, fade, write them to the SID.
//------------------------------------------------------------------------------
playMusic:
    lda vol                            // one step a frame towards the wanted volume
    cmp voltgt
    beq volOk
    bcc !+
    dec vol
    jmp volOk
!:  inc vol
volOk:
    lda music_on
    bne !+
    sta $d418
    rts
!:  lda ntsc                           // PAL tunes on NTSC: skip every 6th call
    beq play
    inc tick
    lda tick
    cmp #6
    bcc play
    lda #0
    sta tick
    jmp sidOut
play:
    lda #$34
    sta $01
play_call:
    jsr $0000
    .for (var r = 0; r < 25; r++) {
        lda $d400 + r
        sta sidz + r
    }
    lda #$35
    sta $01
sidOut:
    lda sidz+24                        // volume = min(tune's, fade), filter mode kept
    and #$0f
    cmp vol
    bcc !+
    lda vol
!:  sta tmp
    lda sidz+24
    and #$f0
    ora tmp
    sta $d418
    .for (var r = 23; r >= 0; r--) {   // downwards: envelope before gate
        lda sidz + r
        sta $d400 + r
    }
    rts

//==============================================================================
// The bar kernel: one colour per raster line, border included, written in the
// horizontal blank. It works in groups of 8 lines, L = a badline (YSCROLL 3).
//
// Each line waits for its own start (cpx $d012 / bcs, 0-6 cycles of jitter), burns a
// counted delay and writes the NEXT line's colour from cycle 57 on. The visible part
// of a line ends at cycle 60 and starts at 12, so neither the jitter nor the write
// shows. A badline takes 43 cycles away; it has a line type of its own. The wait is
// "until the raster is past X", so a late kernel runs through and catches up instead
// of missing its line. No sprite DMA is allowed in here: there is no slack for it.
//==============================================================================
.macro WaitLine() {
w:  cpx $d012
    bcs w
    .errorif (>w) != (>*), "wait loop crosses a page"
}
// X for an entry at l7: line FIRST_LINE-1, or, when a long frame made us late, the line
// before the next row that can still be reached. (Running behind instead could carry the
// kernel past line 255, where $d012 wraps and WaitLine would wait for a whole frame.)
.macro RowStart() {
    ldx #FIRST_LINE-2
!:  cpx $d012
    bcs !+
    txa
    adc #8                             // carry is clear
    tax
    bcc !-
!:
}
.macro Burn(n) {                       // n >= 8 cycles, uses A
    .var loops = floor((n-3)/5)
    .var rest = n-3-5*loops
    .if (rest == 1) {
        .eval loops = loops-1
        .eval rest = 6
    }
    lda #loops
    sec
b:  sbc #1
    bne b
    .errorif (>b) != (>*), "delay loop crosses a page"
    .if (mod(rest,2) == 1) {
        bit $02
        .eval rest = rest-3
    }
    .fill rest/2, NOP
}
// The delays leave a cycle for a table read that crosses a page: a line may never take
// more than its 65 cycles, or the lateness adds up down the screen.
// X = L-1 and A = colour of line L+1 on entry to l0; X = L on entry to l1;
// X = L+6 on entry to l7, which prepares line L+8 and A for the next group.
.macro BarGroups(erase, setD016) {
l0: WaitLine()
    inx
    nop
    nop
    nop
    sta $d021
    sta $d020
l1: WaitLine()
p1: ldy LINEBUF+2,x
    .if (erase) {
        lda #0
        sta LINEBUF,x
        sta LINEBUF+1,x
        Burn(38-12)                    // (LINEBUF is one page: no crossing to allow for)
    } else {
        Burn(37)                       // short: takes back the 7 cycles spent after l7
    }
    inx
    sty $d021
    sty $d020
l2: WaitLine()
p2: ldy LINEBUF+2,x
    .if (setD016) {
        lda D16BUF,x
        sta $d016
        Burn(44-8)
    } else {
        lda #0
        sta LINEBUF+1,x
        Burn(45-7)
    }
    inx
    sty $d021
    sty $d020
l3: .for (var n = 0; n < 4; n++) {
        WaitLine()
        ldy LINEBUF+2,x
        .if (erase) {
            lda #0
            sta LINEBUF+1,x
            Burn(45-7)
        } else {
            Burn(44)
        }
        inx
        sty $d021
        sty $d020
    }
l3e:
l7: WaitLine()
p7: ldy LINEBUF+2,x
    .if (erase) {
        lda #0
        sta LINEBUF+1,x
        Burn(41-7)
    } else {
        Burn(39)
    }
p8: lda LINEBUF+3,x
    inx
    sty $d021
    sty $d020
}

//==============================================================================
// IRQ R: seam into text mode, then bars to line 250
//==============================================================================
irqR:
    irqIn
irqRb:
    mov16 #irqA : $fffe
    mov #252 : $d012
    lda #0
    sta $d015                          // `sprites` keeps them clear of the bars
    lda rows
    bne seam
lateBars:
    RowStart()                         // all bars: line 50 sets up line 51
    jmp bars.l7
seam:
    ldx seam_line
seamcol:
    lda $2000,x                        // colour of line L+1 (operand set in finish)
    sta tmp
    dex                                // last picture line, L-1
    txa
    clc
    adc #2
    cmp $d012
    bcc lateSeam
    txa
!w: cmp $d012
    beq !+
    bcs !w-
!:  lda #$1b
    ldx dd00_txt
    pause #42                          // all four writes land in cycles 57 to 8
    ldy txtd018
    sta $d011                          // first: line L is a badline and stops the CPU
    stx $dd00
    sty $d018
    lda #$c0
    sta $d016
    ldx seam_line                      // line L keeps the scene's background colour
    lda tmp
    sta $d021
    sta $d020
    jmp bars.l1
lateSeam:                              // far too late: text mode now, bars from the next row
    lda #$1b
    sta $d011
    lda dd00_txt
    sta $dd00
    lda txtd018
    sta $d018
    lda #$c0
    sta $d016
    lda #BLACK
    sta $d021
    jmp lateBars
    .align $100
bars: BarGroups(false, true)
    cpx #250
    bcs barsEnd
    jmp bars.l0
barsEnd:
    lda #BLACK
    sta $d020                          // last bar colour must not stay in the border
    sta $d021
    jmp irqLeave

//==============================================================================
// logic: key handling and the state machine
//==============================================================================
logic:
    jsr readKeys                       // -> kpress: the key that went down this frame
    ldx state
    cpx #ST_IDLE
    beq stopNow
    cpx #ST_MENU
    beq stopNow
    cmp #K_STOP                        // RUN/STOP behind a title card or in the intro:
    bne stopDone                       // remember it (a wipe or the outro ignores it)
    lda stopAct,x
    beq stopDone
    sta stoplatch
    bne stopDone
stopNow:
    lda stoplatch
    beq stopDone
    sta kpress
    lda #0
    sta stoplatch
stopDone:
    lda stateLo,x
    sta stj+1
    lda stateHi,x
    sta stj+2
stj:
    jmp $0000
.var states = List().add(doIntro, doOpen, doIdle, doClose, doHold, doOClose, doOHold, doMenu, doMClear, doMDraw, doHCol)
stopAct: .byte K_STOP, K_STOP, 0, 0, K_STOP, 0, 0, 0, 0, 0, K_STOP      // by state
stateLo: .fill states.size(), <states.get(i)
stateHi: .fill states.size(), >states.get(i)

//------------------------------------------------------------------------------
// readKeys: one scan of the whole matrix per frame -> kpress (only the frame a key
// goes down). A joystick in port 1 shares $dc01 with the matrix: ignore the keys
// while it moves. Joystick 2 steers the menu.
//------------------------------------------------------------------------------
readKeys:
    lda #0
    sta tmp
    lda #$ff
    sta $dc00
    lda $dc00                          // joystick 2
    and #$1f
    cmp #$1f
    beq noJoy
    ldx #K_UP
    lsr
    bcc keyFound
    inx                                // K_DOWN
    lsr
    bcc keyFound
    ldx #K_GO
    and #$04
    beq keyFound
    bne scanned                        // left/right: nothing, and the matrix is not clean
noJoy:
    lda $dc01
    and #$1f
    cmp #$1f
    bne scanned
    ldx #7
scanRow:
    lda rowSel,x
    sta $dc00
    lda $dc01
    eor #$ff
    and rowAnd,x                       // without the SHIFT keys
    bne rowHit
    dex
    bpl scanRow
    bmi scanned
rowHit:
    ldy #$ff
!:  iny
    lsr
    bcc !-
    sty tmp
    txa
    asl
    asl
    asl
    ora tmp
    tay
    lda #0
    sta tmp
    ldx keyMap,y
    cpx #K_DOWN
    bne keyFound
    lda #$fd                           // CRSR down + either SHIFT = up
    sta $dc00
    lda $dc01
    bpl shifted
    lda #$bf
    sta $dc00
    lda $dc01
    and #$10
    bne keyFound
shifted:
    ldx #K_UP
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
    cmp #K_TUNE
    bne !+
    lda state                          // M: the next tune, in the menu and in a scene
    cmp #ST_MENU
    beq reqTune
    cmp #ST_IDLE
    bne !+
reqTune:
    lda #1
    sta mreq
!:  lda kpress
    rts

#if AUTOTEST
// test build (-define AUTOTEST): "presses" autoKeys[n] at time autoTimes[n] (16 frames each)
autoKey:
    lda frame
    and #15
    bne akHold
    inc autoClock
akHold:
    ldx autoIdx
    lda autoTimes,x                    // 0 = end of the script
    beq !+
    lda autoClock
    cmp autoTimes,x
    bne !+
    lda autoKeys,x
    sta tmp
    inc autoIdx
!:  rts
autoClock: .byte 0
autoIdx:   .byte 0
.var script = cmdLineVars.get("keys")     // :keys=TTKKTTKK..  hex time, key pairs
autoTimes: .fill script.size()/4, script.substring(i*4, i*4+2).asNumber(16)
           .byte 0
autoKeys:  .fill script.size()/4, script.substring(i*4+2, i*4+4).asNumber(16)
#endif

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
    sec
    sbc #3
    sta kend
    lda frame
    and #63
    sta bidx
    lda menumode                       // which colours: the menu's, or the moving bars
    bne menuBars
    lda #<(bartab-FIRST_LINE+1)
    clc
    adc bidx
    tay
    lda #>(bartab-FIRST_LINE+1)
    adc #0
    bne setBars
menuBars:
    ldy #1
    lda #>LINEBUF
setBars:                               // A/Y = table + 1: patch the kernel's operands
    sty seamcol+1
    sta seamcol+2
    iny                                // (the tables never sit so that +2, +3 wrap:
    .var ops = List().add(bars.p1, bars.p2, bars.l3+5, bars.l3+5+(bars.l3e-bars.l3)/4, bars.l3+5+2*(bars.l3e-bars.l3)/4, bars.l3+5+3*(bars.l3e-bars.l3)/4, bars.p7)
    bne !+                             //  handled anyway)
    clc
    adc #1
!:  .for (var n = 0; n < ops.size(); n++) {
        sty ops.get(n)+1
        sta ops.get(n)+2
    }
    iny
    bne !+
    clc
    adc #1
!:  sty bars.p8+1
    sta bars.p8+2
    rts

//--- intro: closed, title on screen, music fades in ---------------------------
doIntro:
    lda cnt
    bne !+
    FillRows($d800, $01, 8, 10)         // frame 0: colours
!:  cmp #1
    bne !+
    Print2x2(strKick, TXT_SCR, 8, 13)   // frame 1: the title, a line at a time
    jmp titled
!:  cmp #2
    bne !+
    Print2x2(strMega, TXT_SCR, 12, 12)
    jmp titled
!:  cmp #3
    bne titled
    Print2x2(strBy, TXT_SCR, 16, 5)
titled:
    inc cnt
    lda cnt
    cmp #170
    bcc !+
    .if (AUTOSCENE != 0) {
        lda #AUTOSCENE-1
        sta target
        lda #0
    } else {
        lda #1
    }
    jsr wipeTo
!:  jmp finish

// A = where to: 0 scene 'target', 1 menu, 2 outro. Wipes the text screen first.
wipeTo:
    sta mnext
    lda #0
    sta mrow
    lda #ST_MCLEAR
    sta state
    rts

//--- opening / idle / closing -------------------------------------------------
doOpen:
    inc t
    lda t
    cmp #EASE_STEPS
    bcc !+
    lda #ST_IDLE
    sta state
    lda #0
    sta idlecnt
    sta idlecnt+1
!:  jmp finish

doIdle:
    lda kpress
    bne idleKey
    lda tour
    beq idleOut
    inc idlecnt
    bne !+
    inc idlecnt+1
!:  lda idlecnt
    cmp #<TOUR_TIME
    lda idlecnt+1
    sbc #>TOUR_TIME
    bcc idleOut
nextScene:
    ldx scene
    inx
    stx target
    cpx #SCENES
    bcc goScene
    lda #0                             // after the last one: back to the menu
    sta tour
    beq toMenu
idleKey:
    cmp #K_SPACE
    beq nextScene
    cmp #K_STOP
    beq stopKey
    cmp #SCENES+1                      // digits: straight to that scene
    bcs idleOut
    sec
    sbc #1
    sta target
goScene:
    lda #0
    beq close
stopKey:
    lda #0
    sta tour
toMenu:
    lda #1
close:
    sta mnext
    lda #ST_CLOSE
    sta state
idleOut:
    jmp finish

doClose:
    dec t
    bne !+
    lda #0
    sta runmain
    lda mnext
    jsr wipeTo
!:  jmp finish

//--- hold: covered, title card up, the main thread sets the scene up -----------
beginHold:
    lda target
    sta scene
    lda #0
    sta runmain
    sta cnt
    lda #1
    sta initreq
    lda #ST_HOLD
    sta state
    rts

doHold:
    ldx cnt
    cpx #255
    beq !+
    inc cnt
!:  cpx #0
    bne !+
    ldx #79                            // title colours, rows 8-9 and 11-12
    lda #WHITE
tc: sta $d800+11*40,x
    dex
    bpl tc
    jmp finish
!:  cpx #1
    bne !+
    ldx #79
    lda #YELLOW
tc2:
    sta $d800+8*40,x
    dex
    bpl tc2
    ldx scene
    lda scTextLo,x
    sta tptr
    lda scTextHi,x
    sta tptr+1
    lda #0
    sta half
    jmp finish
!:  cpx #2
    bne !+
    ldx scene                          // "EXAMPLE nn", "BONUS n"
    cpx #11
    bcc example
    lda scNum1,x
    sta strBoNum
    Print2x2(strBonus, TXT_SCR, 8, 13)
    jmp finish
example:
    lda scNum10,x
    sta strExNum
    lda scNum1,x
    sta strExNum+1
    Print2x2(strEx, TXT_SCR, 8, 10)
    jmp finish
!:  cpx #3
    bne !+
    ldx scene
    lda scNameLo,x
    sta src
    lda scNameHi,x
    sta src+1
    lda scNameCol,x
    tax
    jsr printTitle
    jmp finish
!:  cpx #TITLE_MIN
    bcc !+
    lda initreq
    bne !+
    ldx #79                            // title away, then the scene's colours go in
    lda #$20
th: sta TXT_SCR+8*40,x
    sta TXT_SCR+11*40,x
    dex
    bpl th
    lda #2
    sta initreq
    lda #ST_HCOL
    sta state
!:  jmp finish

doHCol:
    lda initreq
    bne !+
    lda #1
    sta runmain
    lda #0
    sta t
    lda #ST_OPEN
    sta state
!:  jmp finish

// (src) = $ff terminated text -> rows 11/12 of the text screen, from column X
printTitle:
    ldy #0
!:  lda (src),y
    cmp #$ff
    beq !+
    sta TXT_SCR+11*40,x
    clc
    adc #$40
    sta TXT_SCR+12*40,x
    inx
    adc #$40
    sta TXT_SCR+11*40,x
    adc #$40
    sta TXT_SCR+12*40,x
    inx
    iny
    bne !-
!:  rts

//==============================================================================
// THE MENU: ROM font, a raster bar as the cursor
//==============================================================================
doMenu:
    jsr titleCycle
    jsr moveBar
    lda seldirty
    beq !+
    jsr showSel
!:  inc idlecnt                        // nobody there: the tour starts by itself
    bne !+
    inc idlecnt+1
!:  lda kpress
    beq noMenuKey
    ldx #0
    stx idlecnt
    stx idlecnt+1
    cmp #SCENES+1
    bcs !+
    sec
    sbc #1
    sta sel                            // a digit
    jmp launch
!:  cmp #K_UP
    bne !+
    dec sel
    bpl selNew
    lda #SCENES-1
    sta sel
selNew:
    lda #1
    sta seldirty
    jmp finish
!:  cmp #K_DOWN
    bne !+
    inc sel
    lda sel
    cmp #SCENES
    bcc selNew
    lda #0
    sta sel
    beq selNew
!:  cmp #K_GO
    beq launch
    cmp #K_SPACE
    beq launch
    cmp #K_TOUR
    beq startTour
    cmp #K_STOP
    bne menuDone
    lda #0
    sta voltgt
    lda #2
    jsr wipeTo
menuDone:
    jmp finish
noMenuKey:
    lda idlecnt
    cmp #<MENU_WAIT
    lda idlecnt+1
    sbc #>MENU_WAIT
    bcc menuDone
startTour:
    lda #1
    sta tour
    lda #0
    sta sel
launch:
    lda sel
    sta target
    lda #0
    jsr wipeTo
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

// the cursor bar: erase, ease towards the selected row, draw
moveBar:
    jsr eraseBar
    lda sel
    asl
    asl
    asl
    clc
    adc #FIRST_LINE+MENU_ROW*8-1
    sec
    sbc bary
    beq barDraw
    bcc barUp
    lsr
    lsr
    adc #1                             // at least one line a frame
    clc
    adc bary
    sta bary
    jmp barDraw
barUp:
    eor #$ff                           // distance - 1
    lsr
    lsr
    clc
    adc #1
    sta tmp
    lda bary
    sec
    sbc tmp
    sta bary
barDraw:
    ldx bary
    ldy #0
!:  lda cursorBar,y
    sta LINEBUF,x
    inx
    iny
    cpy #10
    bne !-
    rts
eraseBar:
    ldx bary
    ldy #10
    lda #0
!:  sta LINEBUF,x
    inx
    dey
    bne !-
    rts

// description of the selected scene and the tune's name
showSel:
    lda #0
    sta seldirty
    ldx sel
    lda descLo,x
    sta src
    lda descHi,x
    sta src+1
    ldy #39
!:  lda (src),y
    sta TXT_SCR+17*40,y
    dey
    bpl !-
    ldx tune
    lda tuneNameOfs,x
    tax
    ldy #0
!:  lda tuneNames,x
    sta TXT_SCR+19*40+16,y
    inx
    iny
    cpy #20
    bne !-
    rts

// wipe the text screen, two rows a frame
doMClear:
    ldy #2
clrRow:
    ldx mrow
    cpx #25
    bcs clrDone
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
    sta (dst),y
    dey
    bpl !-
    lda mrow                           // and those lines of the menu's bar buffer
    asl
    asl
    asl
    tax
    lda #0
    .for (var i = 0; i < 8; i++) sta LINEBUF+FIRST_LINE+i,x
    pla
    tay
    inc mrow
    dey
    bne clrRow
    jmp finish
clrDone:
    lda #0
    sta menumode
    lda #TITLE_D018
    sta txtd018
    lda #$0f
    sta spren
    lda mnext
    bne !+
    jsr beginHold
    jmp finish
!:  cmp #2
    beq clrOutro
    lda #1                             // -> menu
    sta menumode
    lda #MENU_D018
    sta txtd018
    lda #0
    sta $d015                          // no sprites over the text
    sta spren
    sta mrow
    sta idlecnt
    sta idlecnt+1
    lda scene                          // the cursor sits on the scene we came from
    sta sel
    lda #15
    sta voltgt
    lda #ST_MDRAW
    sta state
    jmp finish
clrOutro:
    jsr plainSprites                   // the last scene may have left multicolour on
    jsr scrollCols
    lda #0
    sta cnt
    lda #ST_OCLOSE
    sta state
    jmp finish

doMDraw:
    lda mrow
    bne !+
    lda #<MENUPAGE
    sta src
    lda #>MENUPAGE
    sta src+1
!:  ldx mrow
    lda rowLo,x
    sta dst
    lda rowHi,x
    sta dst+1
    ldy #39
!:  lda (src),y
    sta (dst),y
    dey
    bpl !-
    lda dst+1
    clc
    adc #$98                           // $4000 -> $d800
    sta dst+1
    lda menuCols,x
    ldy #39
!:  sta (dst),y
    dey
    bpl !-
    lda src
    clc
    adc #40
    sta src
    bcc !+
    inc src+1
!:  inc mrow
    lda mrow
    cmp #25
    bcc !+
    lda #ST_MENU
    sta state
    lda #1
    sta seldirty
!:  jmp finish

//--- outro ---------------------------------------------------------------------
doOClose:
    lda vol                            // let the music fade out
    bne !+
    sta music_on
    jsr clearSid
    lda #0
    sta cnt
    lda #ST_OHOLD
    sta state
!:  jmp finish

doOHold:
    lda cnt
    bne !+
    FillRows($d800, $01, 8, 10)
    lda #0
    sta $d015
    sta spren
    jmp byed
!:  cmp #1
    bne !+
    Print2x2(strSee, TXT_SCR, 8, 13)
    jmp byed
!:  cmp #2
    bne !+
    Print2x2(strOn, TXT_SCR, 12, 8)
    jmp byed
!:  cmp #3
    bne byed
    Print2x2(strRDT, TXT_SCR, 16, 8)
byed:
    inc cnt
    lda cnt
    cmp #150
    bcc !+
    jmp exit_demo
!:  jmp finish

//------------------------------------------------------------------------------
// text (04: the 2x2 font, printed two rows at a time)
//------------------------------------------------------------------------------
.macro Print2x2(str, scr, row, col) {
    ldx #0
    ldy #0
!:  lda str,x
    cmp #$ff
    beq !+
    sta scr + row*40 + col,y
    clc
    adc #$40
    sta scr + row*40 + 40 + col,y
    iny
    adc #$40
    sta scr + row*40 + col,y
    adc #$40
    sta scr + row*40 + 40 + col,y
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

// scroller rows: blank, and their colour gradient back (menu and scenes use colour RAM)
scrollCols:
    ldx #79
!:  lda scrollColors,x
    sta $d800 + SCROLL_ROW*40,x
    lda #$20
    sta TXT_SCR + SCROLL_ROW*40,x
    dex
    bpl !-
    rts

//==============================================================================
// the four bouncing sprites (03), 9 bit X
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
    cmp tmp
    bcc !+
    lda #0                             // would reach the bars: park it
!:  sta $d001 + 2*n
}
sprites:
    lda seam_line                      // a sprite must end above the seam
    sec
    sbc #23
    sta tmp
    lda #0
    sta msb
    Spr(3, 5, 3)
    Spr(2, 3, 4)
    Spr(1, 2, 1)
    Spr(0, 1, 2)
    lda msb
    sta $d010
    rts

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
    beq !+                             // only when it wrapped 0 -> 6
    rts
!:
    .for (var i = 0; i < 39; i++) {    // unrolled: 624 cycles
        lda TXT_SCR + SCROLL_ROW*40 + 1 + i
        sta TXT_SCR + SCROLL_ROW*40 + i
        lda TXT_SCR + SCROLL_ROW*40 + 41 + i
        sta TXT_SCR + SCROLL_ROW*40 + 40 + i
    }
again:
    ldy #0
    lda (tptr),y
    cmp #$ff
    bne !+
    lda state                          // end of the text: start over
    cmp #ST_INTRO
    beq done
    ldx scene
    lda scTextLo,x
    sta tptr
    lda scTextHi,x
    sta tptr+1
    jmp again
!:  ldy half
    beq left
    clc
    adc #$80                           // right half: TR, BR
    sta TXT_SCR + SCROLL_ROW*40 + 39
    adc #$40
    sta TXT_SCR + SCROLL_ROW*40 + 79
    lda #0
    sta half
    inc tptr
    bne done
    inc tptr+1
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
    jsr clearSid
    lda #$0b                           // blank: the reset tests the RAM for two seconds first
    sta $d011
    lda #$37
    sta $01
    lda #$ff
    sta $dc00
    jmp ($fffc)                        // no cli: the reset vector sei's itself

codeEnd:
#import "scenes.asm"
#import "scenes3d.asm"
#import "data.asm"
