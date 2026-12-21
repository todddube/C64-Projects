//==================================================================
// ASCII HYBRID - five text-mode effects in one demo
// by RetroDubTRVA
//
// Build:  java -jar KickAss.jar ascii_hybrid.asm -odir bin
// Run:    x64sc -ntsc -autostart bin/ascii_hybrid.prg        RUN/STOP exits
//
// Everything is plain text mode on the ROM character set: no sprites, no
// bitmap, no custom charset. The look comes from PETSCII/ASCII characters
// and colour RAM. Parts, in order (each ~10-20 s, then a row wipe):
//
//   0 INTRO    block-letter title made of '#', rows revealed one by one (4 frames each),
//              colour wash rolling down the screen
//   1 DIAGONAL mirrored '/' '\' weave (the idea of Xenon's PETSCII
//              Patterns), colours from the gradient of demo_ascii.asm
//              sweeping across it
//   2 FIRE     12x20 heat map shown as 2x2 character blocks with an
//              ASCII density ramp  . , : ; + = * % # & $ and a red/yellow
//              palette (cf. feldim2425's PETSCII fireplace; code is new)
//   3 PLASMA   sine-sum colour field over a dither character, half the
//              rows per frame
//   4 RAIN     falling characters with a fading green trail, plus a
//              scroll text on the bottom line
//
// Nightshift.sid plays throughout (a PAL tune: skipped every 6th frame on
// NTSC to keep its tempo, as spritemove does).
//
// TARGET: NTSC first (65 cycles/line, 17095 cycles/frame), PAL second.
// One polled frame loop, no IRQs. All per-frame work is written to finish
// ahead of the beam (see the notes at each part). $01 = $35: KERNAL and
// BASIC out, I/O in, so code may sit anywhere in $4000-$cfff.
//
// Memory: $1000-$1d77 Nightshift   $4000- code and tables
//         $c000-$c6ff run-time tables (see .label block)
//==================================================================

.encoding "screencode_upper"

BasicUpstart2(start)

.var music = LoadSid("Nightshift.sid")
* = music.location "Music"
.fill music.size, music.getData(i)
.label MUSIC_INIT = music.init
.label MUSIC_PLAY = music.play
.print "Music: $" + toHexString(music.location) + "-$" + toHexString(music.location + music.size - 1)

//------------------------------------------------------------------
// Constants
//------------------------------------------------------------------
.const SCREEN   = $0400
.const COLOR    = $d800
.const VIC_CTRL1 = $d011
.const VIC_RASTER = $d012
.const VIC_CTRL2 = $d016
.const VIC_MEMPTR = $d018
.const VIC_IRQSTAT = $d019
.const VIC_IRQEN = $d01a
.const VIC_BORDER = $d020
.const VIC_BG = $d021
.const VIC_SPR_EN = $d015
.const CIA1_PA = $dc00
.const CIA1_PB = $dc01
.const CIA1_ICR = $dc0d
.const CIA2_ICR = $dd0d
.const CIA2_PA = $dd00
.const SID = $d400

// Parts
.const P_INTRO = 0
.const P_DIAG = 1
.const P_FIRE = 2
.const P_PLASMA = 3
.const P_RAIN = 4
.const NPARTS = 5

// Run-time tables (RAM, never emitted into the PRG)
.label xs     = $c100       // 40 bytes: per-column value, 0..127
.label rowv   = $c130       // 24 bytes: per-row value, 0..127
.label pal    = $c200       // 256 bytes: sum -> colour
.label heat   = $c400       // 13 rows x 24 bytes (col c at index c+1)
.label rhead  = $c600       // rain: head row per column (signed)
.label rcnt   = $c630
.label rspd   = $c660

// Zero page
.label ntsc      = $02
.label music_div = $03
.label frame     = $04
.label part      = $05
.label nextpart  = $06
.label wiping    = $07
.label wrow      = $08
.label tlo       = $09
.label thi       = $0a
.label rnd       = $0b
.label sptr      = $0c      // 2: general source pointer
.label dptr      = $0e      // 2: general destination pointer
.label t1        = $10
.label t2        = $11
.label t3        = $12
.label t4        = $13
.label a1        = $14
.label a2        = $15
.label rv        = $16      // row value for the colour field routines
.label jv        = $17      // 2: indirect jump vector
.label hn        = $19      // 2: fire, row below
.label hp        = $1b      // 2: fire, row being written
.label fslice    = $1d
.label frow      = $1e
.label fcnt      = $1f
.label rcol      = $20      // rain
.label rh        = $21
.label rch       = $22
.label rtmp      = $23
.label rptr      = $24      // 2
.label ipos      = $26      // intro: rows revealed
.label spos      = $27      // scroller position
.label scnt      = $28      // scroller frame divider
.label cyc       = $29

//------------------------------------------------------------------
// Entry
//------------------------------------------------------------------
* = $4000 "Main Code"

start:
    sei
    ldx #$ff
    txs
    lda #$35                    // I/O on, KERNAL + BASIC out
    sta $01

    // Vectors live in RAM now: point NMI and IRQ at an rti so RESTORE and
    // any stray interrupt do nothing.
    lda #<nmi_rti
    sta $fffa
    sta $fffe
    lda #>nmi_rti
    sta $fffb
    sta $ffff

    lda #$7f                    // all CIA interrupt sources off,
    sta CIA1_ICR                // then read to acknowledge anything latched
    sta CIA2_ICR
    lda CIA1_ICR
    lda CIA2_ICR
    lda #$00
    sta VIC_IRQEN
    lda #$ff
    sta VIC_IRQSTAT

    jsr detect_video

    lda CIA2_PA                 // VIC bank 0
    ora #$03
    sta CIA2_PA
    lda #$1b
    sta VIC_CTRL1
    lda #$c8
    sta VIC_CTRL2
    lda #$15                    // screen $0400, ROM charset (upper/graphics)
    sta VIC_MEMPTR
    lda #$00
    sta VIC_BORDER
    sta VIC_BG
    sta VIC_SPR_EN

    lda #$a5
    sta rnd
    lda #$00
    sta frame
    sta wiping
    sta music_div               // overwritten by detect_video's value below
    jsr detect_video            // (sets music_div; cheap to repeat)

    lda #$00
    jsr MUSIC_INIT

    lda #P_INTRO
    sta part
    jsr init_part

main_loop:
    lda #$fa                    // raster line 250: the visible area is over
!:  cmp VIC_RASTER
    bne !-
!:  cmp VIC_RASTER              // ... and wait for it to pass, so a short
    beq !-                      // frame cannot count twice
    inc frame

    jsr music_tick
    jsr check_exit

    lda wiping
    bne do_wipe

    lda part                    // per-frame handler of the current part
    asl
    tax
    lda part_tab,x
    sta jv
    lda part_tab+1,x
    sta jv+1
    jsr call_jv

    // part timer: 16-bit down counter
    lda tlo
    sec
    sbc #$01
    sta tlo
    lda thi
    sbc #$00
    sta thi
    bcs main_loop               // no borrow: still running

    // expired: start the wipe to the next part
    ldx part
    inx
    cpx #NPARTS
    bcc !+
    ldx #P_DIAG                 // after RAIN, loop without the intro
!:  stx nextpart
    lda #$01
    sta wiping
    lda #$00
    sta wrow
    jmp main_loop

do_wipe:                        // one screen row per frame, top to bottom
    ldx wrow
    jsr row_ptr                 // dptr = screen row X
    ldy #39
    lda #$20
!:  sta (dptr),y
    dey
    bpl !-
    inc wrow
    lda wrow
    cmp #25
    bcc main_loop
    lda nextpart                // all rows blank: bring in the next part
    sta part
    lda #$00
    sta wiping
    jsr init_part
    jmp main_loop

call_jv:
    jmp (jv)

nmi_rti:
    rti

//------------------------------------------------------------------
// part tables
//------------------------------------------------------------------
part_tab:
    .word intro_frame, diag_frame, fire_frame, plasma_frame, rain_frame

//------------------------------------------------------------------
// init_part - one-time setup for the part in `part`; sets the timer
//------------------------------------------------------------------
init_part:
    lda part
    asl
    tax
    lda init_tab,x
    sta jv
    lda init_tab+1,x
    sta jv+1
    jmp (jv)

init_tab:
    .word init_intro, init_diag, init_fire, init_plasma, init_rain

.macro SetTimer(frames) {
    lda #<frames
    sta tlo
    lda #>frames
    sta thi
}

//------------------------------------------------------------------
// Small helpers
//------------------------------------------------------------------

// row_ptr - X = row (0..24): dptr = screen row address
row_ptr:
    lda scr_lo,x
    sta dptr
    lda scr_hi,x
    sta dptr+1
    rts

// copy_pages - sptr -> dptr, X pages
copy_pages:
    ldy #$00
!:  lda (sptr),y
    sta (dptr),y
    iny
    bne !-
    inc sptr+1
    inc dptr+1
    dex
    bne !-
    rts

// fill_screen - A = char, fills the 1000 text cells (not the sprite pointers)
fill_screen:
    ldx #$00
!:  sta SCREEN,x
    sta SCREEN+$100,x
    sta SCREEN+$200,x
    sta SCREEN+$2e8,x
    inx
    bne !-
    rts

// fill_color - A = colour, fills the 1000 colour cells
fill_color:
    ldx #$00
!:  sta COLOR,x
    sta COLOR+$100,x
    sta COLOR+$200,x
    sta COLOR+$2e8,x
    inx
    bne !-
    rts

// draw_label - X = label number (0..3): bottom line text, light grey
draw_label:
    lda lab_lo,x
    sta sptr
    lda lab_hi,x
    sta sptr+1
    ldy #39
!:  lda (sptr),y
    sta SCREEN+24*40,y
    lda #$0f
    sta COLOR+24*40,y
    dey
    bpl !-
    rts

// rand - 8-bit Galois LFSR (taps $1d), A = next value; X, Y kept
rand:
    lda rnd
    asl
    bcc !+
    eor #$1d
!:  sta rnd
    rts

// copy_pal - sptr -> pal (256 bytes)
copy_pal:
    ldy #$00
!:  lda (sptr),y
    sta pal,y
    iny
    bne !-
    rts

//------------------------------------------------------------------
// Music: NTSC/PAL detect and tempo
//------------------------------------------------------------------
detect_video:                   // ntsc = 1 on a 263-line VIC, 0 on PAL
    lda #$00
    sta ntsc
dv_below:
    bit VIC_CTRL1
    bmi dv_below
dv_wait:
    bit VIC_CTRL1
    bpl dv_wait                 // now in lines 256+
dv_track:
    lda VIC_RASTER
    cmp ntsc
    bcc !+
    sta ntsc                    // keep the highest low byte seen
!:  bit VIC_CTRL1
    bmi dv_track
    lda ntsc
    ldx #$00
    cmp #$20
    bcs !+
    inx                         // NTSC tops out at line $106
!:  stx ntsc
    lda #$05
    sta music_div
    rts

music_tick:                     // Nightshift is a 50 Hz tune
    lda ntsc
    beq mt_play
    dec music_div
    bpl mt_play
    lda #$05
    sta music_div
    rts                         // sixth NTSC frame: skip, keeps PAL tempo
mt_play:
    jmp MUSIC_PLAY

//------------------------------------------------------------------
// Exit: RUN/STOP (row 7, bit 7) or Q (bit 6) -> clean BASIC via reset
//------------------------------------------------------------------
check_exit:
    lda #$7f
    sta CIA1_PA
    lda CIA1_PB
    and #$c0
    cmp #$c0
    bne exit_demo
    lda #$ff
    sta CIA1_PA
    rts

exit_demo:
    sei
    lda #$00
    ldx #$18
!:  sta SID,x                   // silence the SID
    dex
    bpl !-
    lda #$1b
    sta VIC_CTRL1
    lda #$ff
    sta CIA1_PA
    lda #$37                    // ROMs back in, so $fffc is the KERNAL's
    sta $01
    jmp ($fffc)                 // reset vector; no cli

//==================================================================
// PART 0 - INTRO
// 25 rows of big '#' letters revealed 3 frames apiece, then the whole
// screen is recoloured every frame from a ring that rolls downwards.
//==================================================================
init_intro:
    lda #$20
    jsr fill_screen
    lda #$00
    jsr fill_color
    lda #$00
    sta ipos
    SetTimer(330)
    rts

intro_frame:
    lda ipos
    cmp #25
    bcs ifr_color
    lda frame                   // reveal a row every 4th frame
    and #$03
    bne ifr_color
    ldx ipos
    lda intro_lo,x
    sta sptr
    lda intro_hi,x
    sta sptr+1
    jsr row_ptr                 // dptr = screen row
    ldy #39
!:  lda (sptr),y
    sta (dptr),y
    dey
    bpl !-
    inc ipos
ifr_color:
    lda frame
    lsr
    sta rtmp
    ldx #$00                    // row 0..24
ifc_row:
    txa
    clc
    adc rtmp
    and #$0f
    tay
    lda ring16,y
    pha
    lda scr_lo,x                // colour row = screen row + $d400
    sta dptr
    lda scr_hi,x
    clc
    adc #$d4
    sta dptr+1
    pla
    ldy #39
!:  sta (dptr),y
    dey
    bpl !-
    inx
    cpx #25
    bne ifc_row
    rts

//==================================================================
// PART 1 - DIAGONAL WEAVE
// Static character weave, colours = pal[ xs[c] + rowv[r] ] where
// xs[c] = (3c + t) & 127 and rowv[r] = 3r & 127: diagonal bands that
// slide as t advances. The routines update ONE PARITY OF ROWS PER FRAME
// (30 Hz), 480 cells x 17 cycles = 8.2K cycles, starting at line 250 so the
// writes stay ahead of the beam.
//==================================================================
init_diag:
    lda #<diag_screen
    sta sptr
    lda #>diag_screen
    sta sptr+1
    lda #<SCREEN
    sta dptr
    lda #>SCREEN
    sta dptr+1
    ldx #$04
    jsr copy_pages
    lda #<pal_diag
    sta sptr
    lda #>pal_diag
    sta sptr+1
    jsr copy_pal
    ldx #23
!:  lda rowmul3,x
    and #$7f
    sta rowv,x
    dex
    bpl !-
    lda #$00
    sta t1
    ldx #1
    jsr draw_label
    SetTimer(660)
    rts

diag_frame:
    lda t1                      // xs[c] = (3c + t1) & 127
    sta a1
    ldx #$00
!:  lda a1
    and #$7f
    sta xs,x
    lda a1
    clc
    adc #$03
    sta a1
    inx
    cpx #40
    bne !-
    lda t1
    clc
    adc #$02
    sta t1
    jmp cf_dispatch

// cf_dispatch - run the even or odd row routine by frame parity
cf_dispatch:
    lda frame
    and #$01
    bne !+
    jmp cf_even
!:  jmp cf_odd

//==================================================================
// colour-field routines. Per cell: lda xs+c / adc rv / tay / lda pal,y /
// sta COLOR+. Sums never exceed 254 so the carry stays clear after the
// one clc.
//==================================================================
.macro CFRows(par) {
    clc
    .for (var r = par; r < 24; r += 2) {
        lda rowv + r
        sta rv
        .for (var c = 0; c < 40; c++) {
            lda xs + c
            adc rv
            tay
            lda pal,y
            sta COLOR + r*40 + c
        }
    }
    rts
}
cf_even:
    CFRows(0)
cf_odd:
    CFRows(1)

//==================================================================
// PART 2 - FIRE
// Heat map 20 x 12 (values 0..15) at `heat`, row stride 24, column c at
// index c+1 (padding either side stays 0), a 13th row at the bottom is
// the random seed. One tick = 3 frames, one slice of 4 heat rows per
// frame: simulate (new = ftab[left + 2*mid + right] of the row below),
// then draw those rows as 2x2 characters: top pair = ramp[h], bottom
// pair = ramp[h-1] (softens the blocks), colours the same way.
//==================================================================
init_fire:
    lda #$20
    jsr fill_screen
    lda #$00
    jsr fill_color
    ldx #$00                    // clear the heat map (13*24 = 312 bytes)
    lda #$00
!:  sta heat,x
    sta heat+$38,x              // overlaps; covers $c438..$c537
    inx
    bne !-
    lda #$00
    sta fslice
    ldx #2
    jsr draw_label
    SetTimer(840)
    rts

fire_frame:
    ldx fslice
    cpx #$02
    bne ff_sim
    // last slice: seed the bottom row before row 11 reads it
    ldy #20
seed_loop:
    jsr rand
    and #$0f
    cmp #$03
    bcs seed_hot
    lda #$00                    // cold gap
seed_hot:
    sta heat + 12*24,y
    dey
    bne seed_loop               // y = 20..1 = columns 0..19
ff_sim:
    lda fslice
    asl
    asl
    sta frow
    lda #$04
    sta fcnt
!:  ldx frow
    jsr sim_row
    inc frow
    dec fcnt
    bne !-
    lda fslice                  // draw the same rows
    asl
    tax
    lda frend_tab,x
    sta jv
    lda frend_tab+1,x
    sta jv+1
    jsr call_jv
    inc fslice
    lda fslice
    cmp #$03
    bcc !+
    lda #$00
    sta fslice
!:  rts

// sim_row - X = heat row 0..11, computed from row X+1
sim_row:
    lda ft_hi,x                 // pick this row's cooling table
    sta sr_tab+2
    lda heat_lo+1,x
    sta hn
    lda heat_hi+1,x
    sta hn+1
    lda heat_lo,x
    sec
    sbc #$01                    // hp = row base - 1 (store at y = c+2)
    sta hp
    lda heat_hi,x
    sbc #$00
    sta hp+1
    ldy #$00
sr_loop:
    lda (hn),y                  // left  (index c)
    iny
    clc
    adc (hn),y                  // mid   (index c+1)
    adc (hn),y                  // mid again (sum <= 60, no carry)
    iny
    adc (hn),y                  // right (index c+2)
    tax
sr_tab:
    lda ftab_hot,x              // operand's high byte is set per row (cooling band)
    sta (hp),y                  // index (c+2)-1 = c+1
    dey                         // y = c+1: the next column's c
    cpy #20
    bne sr_loop
    rts

// Draw routines: one per slice, 4 heat rows each, fully unrolled.
.macro FireDraw(slice) {
    .for (var hr = slice*4; hr < slice*4 + 4; hr++) {
        .for (var c = 0; c < 20; c++) {
            ldx heat + hr*24 + 1 + c
            lda chT,x
            sta SCREEN + (hr*2)*40 + c*2
            sta SCREEN + (hr*2)*40 + c*2 + 1
            lda chB,x
            sta SCREEN + (hr*2+1)*40 + c*2
            sta SCREEN + (hr*2+1)*40 + c*2 + 1
            lda coT,x
            sta COLOR + (hr*2)*40 + c*2
            sta COLOR + (hr*2)*40 + c*2 + 1
            lda coB,x
            sta COLOR + (hr*2+1)*40 + c*2
            sta COLOR + (hr*2+1)*40 + c*2 + 1
        }
    }
    rts
}
fire_draw0:
    FireDraw(0)
fire_draw1:
    FireDraw(1)
fire_draw2:
    FireDraw(2)

frend_tab:
    .word fire_draw0, fire_draw1, fire_draw2

//==================================================================
// PART 3 - PLASMA
// colour = pal[ xs[c] + rowv[r] ]; xs and rowv are each half the sum of
// two sines that drift at different speeds. Character: the checkerboard
// $66 everywhere (dither). Built every frame (~2.5K cycles), drawn on
// alternating row parity like part 1.
//==================================================================
init_plasma:
    lda #$66
    jsr fill_screen
    lda #<pal_plasma
    sta sptr
    lda #>pal_plasma
    sta sptr+1
    jsr copy_pal
    lda #$00
    sta t1
    sta t2
    sta t3
    sta t4
    ldx #3
    jsr draw_label
    SetTimer(840)
    rts

plasma_frame:
    // xs[c] = (sin(6c + t1) + sin(3c + t2)) / 2
    lda t1
    sta a1
    lda t2
    sta a2
    ldx #$00
!:  ldy a1
    lda sin128,y
    ldy a2
    clc
    adc sin128,y
    lsr
    sta xs,x
    lda a1
    clc
    adc #$06
    sta a1
    lda a2
    clc
    adc #$03
    sta a2
    inx
    cpx #40
    bne !-
    // rowv[r] = (sin(7r + t3) + sin(4r + t4)) / 2
    lda t3
    sta a1
    lda t4
    sta a2
    ldx #$00
!:  ldy a1
    lda sin128,y
    ldy a2
    clc
    adc sin128,y
    lsr
    sta rowv,x
    lda a1
    clc
    adc #$07
    sta a1
    lda a2
    clc
    adc #$04
    sta a2
    inx
    cpx #24
    bne !-
    lda t1
    clc
    adc #$03
    sta t1
    lda t2
    sec
    sbc #$02
    sta t2
    inc t3
    lda t4
    clc
    adc #$02
    sta t4
    jmp cf_dispatch

//==================================================================
// PART 4 - RAIN + SCROLLER
// Per column: a head row (negative = waiting above the screen), a speed
// divider and a counter. When the counter hits 0 the head steps one row:
// new random character in white at the head, then the cells behind it
// are recoloured light green (-1), green (-3), dark grey (-6) and erased
// (-9). Row 24 is a hard scroller one character every 3rd frame with a
// colour ring rolling along it.
//==================================================================
init_rain:
    lda #$20
    jsr fill_screen
    lda #$00
    jsr fill_color
    ldx #39
!:  jsr rand
    and #$1f
    eor #$ff                    // -32..-1
    sta rhead,x
    jsr rand
    and #$03
    clc
    adc #$01                    // speed divider 1..4
    sta rspd,x
    jsr rand                    // random starting phase 1..4: columns must not
    and #$03                    // all step on the same frame (every 12th frame
    clc                         // would cost ~19K cycles and overrun NTSC's 17K)
    adc #$01
    sta rcnt,x
    dex
    bpl !-
    lda #$00
    sta spos
    sta scnt
    sta cyc
    ldy #39                     // bottom line starts blank
    lda #$20
!:  sta SCREEN+24*40,y
    dey
    bpl !-
    SetTimer(1500)
    rts

rain_frame:
    ldx #39
rf_col:
    stx rcol
    dec rcnt,x
    bne rf_next
    lda rspd,x
    sta rcnt,x
    inc rhead,x
    lda rhead,x
    sta rh
    bmi rf_next                 // still waiting above the screen
    cmp #34                     // trail fully gone: wait above the screen
    bcc rf_draw
    jsr rand
    and #$0f
    eor #$ff
    ldx rcol
    sta rhead,x
    jmp rf_next
rf_draw:
    jsr rand                    // head: random character, white
    and #$3f
    sta rch
    lda rh
    jsr rp_addr
    bcs !+
    ldy #$00
    lda rch
    sta (rptr),y
    lda #$01
    jsr rp_col
!:  lda rh                      // -1: light green
    sec
    sbc #$01
    jsr rp_addr
    bcs !+
    lda #$0d
    jsr rp_col
!:  lda rh                      // -3: green
    sec
    sbc #$03
    jsr rp_addr
    bcs !+
    lda #$05
    jsr rp_col
!:  lda rh                      // -6: dark grey
    sec
    sbc #$06
    jsr rp_addr
    bcs !+
    lda #$0b
    jsr rp_col
!:  lda rh                      // -9: erase
    sec
    sbc #$09
    jsr rp_addr
    bcs !+
    ldy #$00
    lda #$20
    sta (rptr),y
!:
rf_next:
    ldx rcol
    dex
    bmi rf_cols_done
    jmp rf_col
rf_cols_done:

    // scroller on row 24
    inc scnt
    lda scnt
    cmp #$03
    bcc rf_color
    lda #$00
    sta scnt
    ldx #$00
!:  lda SCREEN+24*40+1,x
    sta SCREEN+24*40,x
    inx
    cpx #39
    bne !-
    ldx spos
    lda scrolltext,x
    cmp #$ff
    bne !+
    ldx #$00
    stx spos
    lda scrolltext
!:  sta SCREEN+24*40+39
    inc spos
rf_color:
    inc cyc
    ldx #39
!:  txa
    clc
    adc cyc
    and #$0f
    tay
    lda ring16,y
    sta COLOR+24*40,x
    dex
    bpl !-
    rts

// rp_addr - A = row; C set if off the field, else rptr = screen cell
rp_addr:
    cmp #24
    bcs rpa_out
    tax
    lda scr_lo,x
    clc
    adc rcol
    sta rptr
    lda scr_hi,x
    adc #$00
    sta rptr+1
    clc
rpa_out:
    rts

// rp_col - A = colour for the cell rptr addresses (moves rptr to colour RAM)
rp_col:
    sta rtmp
    lda rptr+1
    clc
    adc #$d4
    sta rptr+1
    ldy #$00
    lda rtmp
    sta (rptr),y
    rts

//==================================================================
// DATA
//==================================================================
.align 256

// Row start tables (25 rows)
scr_lo:  .fill 25, <(SCREEN + i*40)
scr_hi:  .fill 25, >(SCREEN + i*40)
intro_lo: .fill 25, <(intro_screen + i*40)
intro_hi: .fill 25, >(intro_screen + i*40)
heat_lo: .fill 13, <(heat + i*24)
heat_hi: .fill 13, >(heat + i*24)
rowmul3: .fill 24, i*3

// Bottom-line labels (exactly 40 characters each)
.macro Label(s) {
    .text s
    .fill 40 - s.size(), $20
}
lab_lo: .byte <lab0, <lab1, <lab2, <lab3
lab_hi: .byte >lab0, >lab1, >lab2, >lab3
lab0:  Label("")
lab1:  Label(" 1/4  DIAGONAL WEAVE - COLOUR WAVES")
lab2:  Label(" 2/4  ASCII FIRE - DENSITY RAMP")
lab3:  Label(" 3/4  PLASMA - SINE-SUM COLOUR FIELD")

// Sine table 0..127, 256 steps
sin128: .fill 256, round(63.5 + 63.5*sin(toRadians(i*360/256)))

// Colour ring (16 entries) used by the intro wash and the scroller
.var ringl = List().add($06,$0e,$03,$01,$0d,$07,$01,$07,$0a,$02,$04,$06,$0b,$0c,$0f,$0e)
ring16: .fill 16, ringl.get(i)

// Plasma palette: 16-colour ring, 8 sum-units per colour, two laps
.var pring = List().add($0b,$06,$0e,$03,$0d,$07,$01,$07,$0a,$08,$02,$04,$06,$0e,$03,$0e)
pal_plasma: .fill 256, pring.get(floor(i/8) - 16*floor(i/128))

// Diagonal palette: the 13-colour gradient from demo_ascii.asm
.var grad = List().add($01,$07,$0f,$0a,$0c,$04,$0b,$06,$06,$04,$0c,$0a,$03)
pal_diag: .fill 256, grad.get(floor(i/4) - 13*floor(floor(i/4)/13))

// Fire: sum (0..60) -> new heat; 15 levels of ramp
// Cooling tables, one page each so only the high byte differs: the top
// rows cool hard (flame tips), the bottom ones barely at all.
.align 256
ftab_cool: .fill 64, floor(i*0.20)
.align 256
ftab_mid:  .fill 64, floor(i*0.235)
.align 256
ftab_hot:  .fill 64, floor(i*0.25 + 0.08)
ft_hi: .fill 12, (i < 4 ? >ftab_cool : (i < 8 ? >ftab_mid : >ftab_hot))
.var chramp = List().add($20,$2e,$2c,$3a,$3b,$2b,$3d,$2a,$25,$23,$26,$24,$66,$66,$a0,$a0)
.var coramp = List().add($00,$00,$09,$09,$02,$02,$02,$08,$08,$08,$07,$07,$07,$07,$01,$01)
chT: .fill 16, chramp.get(i)
chB: .fill 16, chramp.get(max(i-1, 0))
coT: .fill 16, coramp.get(i)
coB: .fill 16, coramp.get(max(i-1, 0))

// Diagonal weave screen: mirrored '\' '/' strokes, 24 rows + blank row
.var dscr = List()
.for (var r = 0; r < 25; r++) {
    .for (var c = 0; c < 40; c++) {
        .var m = c
        .if (c >= 20) .eval m = 39 - c
        .var v = floor((m + r) / 3)
        .eval dscr.add(r == 24 ? $20 : (v - 2*floor(v/2) == 0 ? $4d : $4e))
    }
}
diag_screen:
    .fill 1000, dscr.get(i)
    .fill 24, $20

// Intro screen: big block letters from a 5x5 font, drawn with '#'
.var gl = Hashtable()
.eval gl.put("A", List().add(".###.", "#...#", "#####", "#...#", "#...#"))
.eval gl.put("S", List().add(".####", "#....", ".###.", "....#", "####."))
.eval gl.put("C", List().add(".####", "#....", "#....", "#....", ".####"))
.eval gl.put("I", List().add("#####", "..#..", "..#..", "..#..", "#####"))
.eval gl.put("H", List().add("#...#", "#...#", "#####", "#...#", "#...#"))
.eval gl.put("Y", List().add("#...#", ".#.#.", "..#..", "..#..", "..#.."))
.eval gl.put("B", List().add("####.", "#...#", "####.", "#...#", "####."))
.eval gl.put("R", List().add("####.", "#...#", "####.", "#..#.", "#...#"))
.eval gl.put("D", List().add("####.", "#...#", "#...#", "#...#", "####."))
.var iscr = List()
.for (var i = 0; i < 1000; i++) .eval iscr.add($20)
.var t1s = "ASCII"
.var t2s = "HYBRID"
.for (var k = 0; k < t1s.size(); k++) {
    .for (var gr = 0; gr < 5; gr++) {
        .for (var gc = 0; gc < 5; gc++) {
            .if (gl.get(t1s.substring(k, k+1)).get(gr).substring(gc, gc+1) == "#") .eval iscr.set((4+gr)*40 + 5 + k*6 + gc, $23)
        }
    }
}
.for (var k = 0; k < t2s.size(); k++) {
    .for (var gr = 0; gr < 5; gr++) {
        .for (var gc = 0; gc < 5; gc++) {
            .if (gl.get(t2s.substring(k, k+1)).get(gr).substring(gc, gc+1) == "#") .eval iscr.set((11+gr)*40 + 2 + k*6 + gc, $23)
        }
    }
}
// frame of '=' and the credit lines
.for (var c = 0; c < 40; c++) {
    .eval iscr.set(1*40 + c, $3d)
    .eval iscr.set(18*40 + c, $3d)
}
intro_screen:
    .fill 20*40, iscr.get(i)
    .fill 12, $20                   // row 20
    .text "BY RETRODUBTRVA"
    .fill 13, $20
    .fill 40, $20                   // row 21
    .fill 12, $20                   // row 22
    .text "RUN/STOP TO EXIT"
    .fill 12, $20
    .fill 10, $20                   // row 23
    .text "NIGHTSHIFT SID MUSIC"
    .fill 10, $20
    .fill 40, $20                   // row 24

// Scroll text, $ff terminated
scrolltext:
    .text "                                        "
    .text "ASCII HYBRID BY RETRODUBTRVA ... FIVE TEXT MODE EFFECTS "
    .text "IN ONE DEMO: BLOCK LETTERS, A DIAGONAL WEAVE, ASCII FIRE, "
    .text "A SINE PLASMA AND THIS RAIN ... PRESS RUN/STOP TO LEAVE ... "
    .text "GREETINGS TO EVERYONE WHO STILL MAKES ART FROM 256 CHARACTERS ...   "
    .byte $ff

.errorif * > $c000, "code/data overruns the run-time tables at $c000"
.print "Code ends at $" + toHexString(*)
