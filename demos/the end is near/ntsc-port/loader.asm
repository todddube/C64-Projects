// Test loader: BASIC stub + relocator for the decrunched image (RetroDubTRVA)
.pc = $0801 "basic"
        .word nextl
        .word 2023
        .byte $9e
        .text "36864"      // $9000
        .byte 0
nextl:  .word 0
.pc = $2000 "image"
        .import binary "img.bin"
.pc = $9000 "stub"
        sei
        ldy #$6d
pg:     ldx #0
lp:     lda $2000,x
        sta $0200,x
        inx
        bne lp
        inc lp+2
        inc lp+5
        dey
        bne pg
        ldx #$f6
        txs
        lda #$03
        ldx #$11
        ldy #$ff
        sec
        jmp $69b9
