//==================================================================
// fx_dycp.asm - SINE BOUNCE (imported by ascii_hybrid.asm)
// by RetroDubTRVA
//
// A text scroller where every column of the message bounces on its own
// phase of a sine: each frame all 40 columns erase their old cell and
// draw at the new height (rows 2-21), the whole line sliding left one
// character every other frame, colours rolling through the ring.
// ~120 cycles per column, about 5K per frame.
//==================================================================
init_dycp:
    ldx #39
!:  lda #12
    sta dprev,x
    dex
    bpl !-
    lda #$00
    sta t1
    sta spos
    rts

dycp_frame:
    lda t1
    clc
    adc #$03
    sta t1
    sta a1                      // phase of column 0
    lda frame
    and #$01
    bne !+
    inc spos                    // scroll one character every other frame
!:  ldx #$00
dc_loop:
    stx rcol
    lda dprev,x                 // erase the old cell
    tax
    jsr setrow2
    ldy rcol
    lda #$20
    sta (rptr),y
    ldy a1                      // new height
    lda dsin,y
    ldx rcol
    sta dprev,x
    tax
    jsr setrow2
    lda spos                    // character: message position + column
    clc
    adc rcol
    tay
    lda dtext,y
    ldy rcol
    sta (rptr),y
    lda frame                   // colour rolls along the line
    lsr
    lsr
    clc
    adc rcol
    and #$0f
    tax
    lda ring16,x
    sta (cptr),y
    lda a1
    clc
    adc #$05
    sta a1
    ldx rcol
    inx
    cpx #40
    bne dc_loop
    rts

dsin:  .fill 256, round(11.5 + 9.5*sin(toRadians(i*360/256)))
.var dmsg = "          ASCII HYBRID  *  FORTY COLUMNS OF BOUNCING TEXT  *  TWENTY SID TUNES ON DISK  *  NINE DEMOS AND COUNTING  *  N NEXT  P PREVIOUS  T NEW TUNE  A AUTO  RUN/STOP MENU  *  BY RETRODUBTRVA  *          "
.errorif dmsg.size() > 256, "dycp message longer than 256"
dtext: .text pad(dmsg, 256)
