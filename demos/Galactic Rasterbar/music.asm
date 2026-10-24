// $1000-$1fff: the tune (init $1000, play $1003) with its data, credits_initial (the first
// credits row) and credits_text, the 0-terminated scroll text that start-up patches with
// the detected SID model and video standard. Player code is listed as found; not annotated.

* = $1000
music_init:
    jmp music_init_body          // --- tune: a stand-alone player with init/play jumps (Obliterator918/STRATE) ---
music_play:
    jmp music_play_body
music_tune:
    .byte $00
music_init_body:
    asl
    asl
    asl
    tay
    ldx #$00
    stx music_tune
L_1010:
    lda D_183b,y
    sta D_1656,x
    iny
    lda D_183b,y
    sta D_1659,x
    iny
    inx
    cpx #$03
    bne L_1010
    lda D_183b,y
    sta D_165c
    ldx #$02
L_102b:
    lda D_183c,y
    and D_1648,x
    sta D_1644,x
    lda D_1656,x
    sta D_1650,x
    lda D_1659,x
    sta D_1653,x
    lda #$01
    sta D_165f,x
    dex
    bpl L_102b
    lda #$01
    sta D_1647
    rts
music_play_body:
    lda D_1647
    beq L_1089
    lda #$02
    sta D_165d
    ldx #$7a
    lda #$00
L_105c:
    dex
    sta D_1666,x
    bne L_105c
    ldx #$02
L_1064:
    lda #$02
    sta D_1678,x
    lda #$fe
    sta D_1675,x
    dex
    bpl L_1064
    lda #$0f
    sta D_1662
    lda #$00
    sta D_16af
    sta D_16ae
    lda #$f0
    sta SID_FILTER_CTRL
    lda #$00
    sta D_1647
    rts
L_1089:
    dec D_165d
    bpl L_1094
    lda D_165c
    sta D_165d
L_1094:
    ldx #$02
L_1096:
    lda D_1644,x
    bne L_109e
    jmp L_14e8
L_109e:
    inc D_1678,x
    lda D_165d
    beq L_10ad
    cmp #$01
    beq L_10b0
    jmp L_1190
L_10ad:
    jmp L_110f
L_10b0:
    lda D_165f,x
    beq L_110c
    sec
    sbc #$01
    sta D_16ab,x
    lda #$00
    sta D_165f,x
    tay
    lda D_1650,x
    sta tmp_colour
    lda D_1653,x
    sta tmp_bank
    lda (tmp_colour),y
    bpl L_10e3
    cmp #$80
    beq L_10d8
    sbc #$a0
    sta D_1663,x
L_10d8:
    inc D_1650,x
    bne L_10e0
    inc D_1653,x
L_10e0:
    iny
    lda (tmp_colour),y
L_10e3:
    sta D_16a8,x
    iny
    lda (tmp_colour),y
    cmp #$f0
    bcc L_1104
    pha
    iny
    lda (tmp_colour),y
    clc
    adc D_1656,x
    sta D_1650,x
    pla
    and #$07
    adc D_1659,x
    sta D_1653,x
    jmp L_1190
L_1104:
    inc D_1650,x
    bne L_110c
    inc D_1653,x
L_110c:
    jmp L_1190
L_110f:
    dec D_1672,x
    bmi L_1117
    jmp L_1190
L_1117:
    ldy D_16a8,x
    lda D_17c8,y
    sta tmp_colour
    lda D_17ee,y
    sta tmp_bank
    lda #$02
    sta D_1675,x
    ldy D_16ab,x
L_112c:
    lda (tmp_colour),y
    cmp #$c0
    bcs L_115b
    cmp #$5f
    bcc L_114e
    sbc #$60
    bpl L_1141
    inc D_167b,x
    iny
    jmp L_112c
L_1141:
    pha
    iny
    lda (tmp_colour),y
    beq L_114d
    sta D_168d,x
    inc D_1669,x
L_114d:
    pla
L_114e:
    sta D_1687,x
    cmp #$03
    bcs L_1174
    inc D_167b,x
    jmp L_117a
L_115b:
    cmp #$f0
    bmi L_1168
    and #$0f
    sta D_166f,x
    iny
    jmp L_112c
L_1168:
    sbc #$bf
    sta D_168a,x
    inc D_1666,x
    iny
    jmp L_112c
L_1174:
    lda D_1663,x
    sta D_1684,x
L_117a:
    iny
    beq L_1187
    tya
    sta D_16ab,x
    lda (tmp_colour),y
    cmp #$bf
    bne L_118a
L_1187:
    inc D_165f,x
L_118a:
    lda D_166f,x
    sta D_1672,x
L_1190:
    lda #$00
    sta D_166c,x
    lda D_1675,x
    bpl L_119d
    jmp L_1296
L_119d:
    dec D_1675,x
    lda D_167b,x
    beq L_11a8
    jmp L_1296
L_11a8:
    lda D_1675,x
    cmp #$01
    bne L_11d6
    lda D_1678,x
    cmp #$02
    bmi L_11ce
    ldy D_168a,x
    lda D_1786,y
    bpl L_11ce
    and #$20
    bne L_11c8
    lda D_1821
    sta D_16cb,x
L_11c8:
    lda D_17b2,y
    sta D_16ce,x
L_11ce:
    lda #$fe
    sta D_16a5,x
    jmp L_1343
L_11d6:
    cmp #$ff
    beq L_11dd
    jmp L_1296
L_11dd:
    lda D_1666,x
    beq L_11fb
    ldy D_168a,x
    lda D_1770,y
    sta D_1690,x
    lda D_177b,y
    sta D_1693,x
    lda D_1681,x
    bmi L_11fb
    lda #$00
    sta D_1681,x
L_11fb:
    lda D_1684,x
    sta D_16a2,x
    lda D_1687,x
    clc
    adc D_16a2,x
    sta D_167e,x
    ldy D_1681,x
    bmi L_1219
    txa
    sta D_1696,x
    lda #$00
    sta D_1699,x
L_1219:
    ldy D_168a,x
    lda D_17bd,y
    sta D_16da,x
    lda D_1690,x
    sta D_16cb,x
    lda D_1693,x
    sta D_16ce,x
    lda D_17a7,y
    beq L_124c
    bpl L_1242
    and #$0f
    sta D_16c8,x
    lda #$00
    sta D_16c5,x
    jmp L_1244
L_1242:
    asl
    asl
L_1244:
    sta D_16bf,x
    lda #$00
    sta D_16c2,x
L_124c:
    lda D_179c,y
    beq L_125b
    asl
    asl
    sta D_16b2
    lda #$00
    sta D_16b0
L_125b:
    lda #$00
    sta D_1666,x
    lda D_1786,y
    and #$0f
    sta D_16dd,x
    lda #$00
    sta D_16d7,x
    lda D_1786,y
    and #$c0
    cmp #$40
    beq L_1281
    lda D_1791,y
    ora #$01
    sta D_16d1,x
    inc D_166c,x
L_1281:
    lda #$ff
    sta D_16a5,x
    lda #$00
    sta D_1678,x
    ldy D_1681,x
    bmi L_1293
    sta D_1681,x
L_1293:
    jmp L_13be
L_1296:
    ldy D_16bc,x
    dec D_16c2,x
    bpl L_12de
    lda D_16bf,x
    sta D_16bc,x
    tay
    lda D_174b,y
    cmp #$ff
    beq L_12ba
    sta tmp_colour
    and #$f0
    sta D_16c5,x
    lda tmp_colour
    and #$0f
    sta D_16c8,x
L_12ba:
    lda D_1749,y
    and #$7f
    sta D_16c2,x
    lda D_174c,y
    bne L_12d0
    lda D_16bf,x
    clc
    adc #$04
    jmp L_12db
L_12d0:
    cmp #$7f
    bne L_12d9
    lda #$00
    jmp L_12db
L_12d9:
    asl
    asl
L_12db:
    sta D_16bf,x
L_12de:
    lda D_1749,y
    bmi L_12f5
    lda D_16c5,x
    clc
    adc D_174a,y
    sta D_16c5,x
    bcc L_1304
    inc D_16c8,x
    jmp L_1304
L_12f5:
    lda D_16c5,x
    sec
    sbc D_174a,y
    sta D_16c5,x
    bcs L_1304
    dec D_16c8,x
L_1304:
    lda D_1681,x
    bne L_130c
    jmp L_1343
L_130c:
    cmp #$01
    bne L_1326
    lda D_1696,x
    clc
    adc D_16b6,x
    sta D_1696,x
    lda D_1699,x
    adc D_16b9,x
    sta D_1699,x
    jmp L_1343
L_1326:
    cmp #$02
    bne L_1340
    lda D_1696,x
    sec
    sbc D_16b6,x
    sta D_1696,x
    lda D_1699,x
    sbc D_16b9,x
    sta D_1699,x
    jmp L_1343
L_1340:
    jmp L_1343
L_1343:
    lda D_166c,x
    beq L_134b
    jmp L_13be
L_134b:
    dec D_16d7,x
    bpl L_138f
    lda D_16dd,x
    sta D_16d7,x
    ldy D_16da,x
    lda D_16e0,y
    sta D_16d4,x
    lda D_1703,y
    cmp #$10
    bcc L_136f
    cmp #$e0
    bcc L_136c
    and #$0f
L_136c:
    sta D_16d1,x
L_136f:
    lda D_16e1,y
    cmp #$7e
    beq L_138b
    iny
    cmp #$7f
    bne L_137f
    lda D_1703,y
    tay
L_137f:
    lda D_1703,y
    beq L_138b
    cmp #$10
    bcs L_138b
    sta D_16d7,x
L_138b:
    tya
    sta D_16da,x
L_138f:
    lda D_16d4,x
    bpl L_13a6
    and #$7f
    tay
    lda D_1584,y
    sta D_169c,x
    lda D_15e4,y
    sta D_169f,x
    jmp L_13be
L_13a6:
    clc
    adc D_167e,x
    tay
    lda D_1584,y
    clc
    adc D_1696,x
    sta D_169c,x
    lda D_15e4,y
    adc D_1699,x
    sta D_169f,x
L_13be:
    lda D_1675,x
    cmp #$ff
    beq L_13c8
    jmp L_146e
L_13c8:
    lda D_1669,x
    bne L_13d0
    jmp L_146e
L_13d0:
    lda #$00
    sta D_1669,x
    ldy D_168d,x
    cpy #$40
    bcs L_13df
    jmp L_142c
L_13df:
    tya
    cmp #$60
    bcs L_13f3
    and #$1f
    asl
    asl
    sta D_16bf,x
    lda #$00
    sta D_16c2,x
    jmp L_146e
L_13f3:
    cmp #$80
    bcs L_1406
    and #$1f
    asl
    asl
    sta D_16b2
    lda #$00
    sta D_16b0
    jmp L_146e
L_1406:
    cmp #$b0
    bcs L_141d
    asl
    asl
    asl
    asl
    sta tmp_colour
    lda D_16cb,x
    and #$0f
    ora tmp_colour
    sta D_16cb,x
    jmp L_146e
L_141d:
    cmp #$f0
    bcs L_1429
    and #$0f
    sta D_1662
    jmp L_146e
L_1429:
    jmp L_146e
L_142c:
    lda D_1821,y
    sta tmp_colour
    lda D_1814,y
    sta tmp_bank
    cmp #$03
    bcc L_143d
    jmp L_146e
L_143d:
    cmp #$00
    bne L_1454
    lda tmp_colour
    sta D_16b9,x
    lda D_182e,y
    sta D_16b6,x
    lda #$01
    sta D_1681,x
    jmp L_146e
L_1454:
    cmp #$01
    bne L_146b
    lda tmp_colour
    sta D_16b9,x
    lda D_182e,y
    sta D_16b6,x
    lda #$02
    sta D_1681,x
    jmp L_146e
L_146b:
    jmp L_146e
L_146e:
    ldy D_164d,x
    lda D_169c,x
    sta SID_V1_FREQ_LO,y
    lda D_169f,x
    sta SID_V1_FREQ_HI,y
    lda D_16ce,x
    sta SID_V1_SR,y
    lda D_16cb,x
    sta SID_V1_AD,y
    lda D_16c5,x
    sta SID_V1_PW_LO,y
    lda D_16c8,x
    sta SID_V1_PW_HI,y
    lda D_16d1,x
    and D_16a5,x
    sta SID_V1_CTRL,y
    lda D_1675,x
    cmp #$ff
    beq L_14a8
    jmp L_14e8
L_14a8:
    dec D_1675,x
    lda D_167b,x
    bne L_14b3
    jmp L_14e8
L_14b3:
    lda D_1684,x
    sta D_16a2,x
    lda D_1687,x
    beq L_14e5
    cmp #$03
    bcc L_14dc
    clc
    adc D_16a2,x
    sta D_167e,x
    ldy D_1681,x
    bmi L_14e3
    lda #$00
    sta D_1696,x
    sta D_1699,x
    sta D_1681,x
    jmp L_14e5
L_14dc:
    tay
    lda D_164a,y
    sta D_16a5,x
L_14e3:
    lda #$00
L_14e5:
    sta D_167b,x
L_14e8:
    dex
    bmi L_14ee
    jmp L_1096
L_14ee:
    lda #$00
    sta D_1647
    dec D_16b0
    bpl L_1557
    lda D_16b2
    sta D_16b1
    tay
    lda D_1726,y
    bpl L_1511
    and #$70
    sta D_16ae
    lda D_1727,y
    sta SID_FILTER_CTRL
    lda #$00
L_1511:
    sta D_16b0
    lda D_1727,y
    and #$03
    asl
    sta D_16b4
    lda D_1727,y
    cmp #$80
    ror
    cmp #$80
    ror
    sta D_16b3
    lda D_1729,y
    bne L_1537
    lda D_16b2
    clc
    adc #$04
    jmp L_1542
L_1537:
    cmp #$7f
    bne L_1540
    lda #$00
    jmp L_1542
L_1540:
    asl
    asl
L_1542:
    sta D_16b2
    lda D_1728,y
    cmp #$ff
    beq L_1554
    sta D_16af
    lda #$00
    sta D_16b5
L_1554:
    jmp L_156e
L_1557:
    lda D_16b4
    clc
    adc D_16b5
    cmp #$08
    and #$07
    sta D_16b5
    lda D_16af
    adc D_16b3
    sta D_16af
L_156e:
    lda D_16b5
    sta SID_FILTER_LO
    lda D_16af
    sta SID_FILTER_HI
    lda D_1662
    ora D_16ae
    sta SID_VOLUME
    rts
D_1584:
    .byte $16,$27,$38,$4b,$5f,$73,$8a,$a1,$ba,$d4,$f0,$0e,$2d,$4e,$71,$96
    .byte $bd,$e7,$13,$42,$74,$a9,$e0,$1b,$5a,$9b,$e2,$2c,$7b,$ce,$27,$85
    .byte $e8,$51,$c1,$37,$b4,$37,$c4,$57,$f5,$9c,$4e,$09,$d0,$a3,$82,$6e
    .byte $68,$6e,$88,$af,$eb,$39,$9c,$13,$a1,$46,$04,$dc,$d0,$dc,$10,$5e
    .byte $d6,$72,$38,$26,$42,$8c,$08,$b8,$a0,$b8,$20,$bc,$ac,$e4,$70,$4c
    .byte $84,$18,$10,$70,$40,$70,$40,$78,$58,$c8,$e0,$98,$08,$30,$20,$2e
D_15e4:
    .byte $01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$02,$02,$02,$02,$02
    .byte $02,$02,$03,$03,$03,$03,$03,$04,$04,$04,$04,$05,$05,$05,$06,$06
    .byte $06,$07,$07,$08,$08,$09,$09,$0a,$0a,$0b,$0c,$0d,$0d,$0e,$0f,$10
    .byte $11,$12,$13,$14,$15,$17,$18,$1a,$1b,$1d,$1f,$20,$22,$24,$27,$29
    .byte $2b,$2e,$31,$34,$37,$3a,$3e,$41,$45,$49,$4e,$52,$57,$5c,$62,$68
    .byte $6e,$75,$7c,$83,$8b,$93,$9c,$a5,$af,$b9,$c4,$d0,$dd,$ea,$f8,$fd
D_1644:
    .byte $01,$01,$01
D_1647:
    .byte $00
D_1648:
    .byte $01,$02
D_164a:
    .byte $04,$fe,$ff
D_164d:
    .byte $00,$07,$0e
D_1650:
    .byte $00,$00,$00
D_1653:
    .byte $00,$00,$00
D_1656:
    .byte $00,$00,$00
D_1659:
    .byte $00,$00,$00
D_165c:
    .byte $00
D_165d:
    .byte $00,$00
D_165f:
    .byte $00,$00,$00
D_1662:
    .byte $0f
D_1663:
    .byte $00,$00,$00
D_1666:
    .byte $00,$00,$00
D_1669:
    .byte $00,$00,$00
D_166c:
    .byte $00,$00,$00
D_166f:
    .byte $00,$00,$00
D_1672:
    .byte $00,$00,$00
D_1675:
    .byte $00,$00,$00
D_1678:
    .byte $00,$00,$00
D_167b:
    .byte $00,$00,$00
D_167e:
    .byte $00,$00,$00
D_1681:
    .byte $00,$00,$00
D_1684:
    .byte $00,$00,$00
D_1687:
    .byte $00,$00,$00
D_168a:
    .byte $00,$00,$00
D_168d:
    .byte $00,$00,$00
D_1690:
    .byte $00,$00,$00
D_1693:
    .byte $00,$00,$00
D_1696:
    .byte $00,$00,$00
D_1699:
    .byte $00,$00,$00
D_169c:
    .byte $00,$00,$00
D_169f:
    .byte $00,$00,$00
D_16a2:
    .byte $00,$00,$00
D_16a5:
    .byte $00,$00,$00
D_16a8:
    .byte $00,$00,$00
D_16ab:
    .byte $00,$00,$00
D_16ae:
    .byte $00
D_16af:
    .byte $00
D_16b0:
    .byte $00
D_16b1:
    .byte $00
D_16b2:
    .byte $00
D_16b3:
    .byte $00
D_16b4:
    .byte $00
D_16b5:
    .byte $00
D_16b6:
    .byte $00,$00,$00
D_16b9:
    .byte $00,$00,$00
D_16bc:
    .byte $00,$00,$00
D_16bf:
    .byte $00,$00,$00
D_16c2:
    .byte $00,$00,$00
D_16c5:
    .byte $00,$00,$00
D_16c8:
    .byte $00,$00,$00
D_16cb:
    .byte $00,$00,$00
D_16ce:
    .byte $00,$00,$00
D_16d1:
    .byte $00,$00,$00
D_16d4:
    .byte $00,$00,$00
D_16d7:
    .byte $00,$00,$00
D_16da:
    .byte $00,$00,$00
D_16dd:
    .byte $00,$00,$00
D_16e0:
    .byte $00
D_16e1:
    .byte $7e,$ef,$a7,$a2,$9a,$96,$92,$85,$7e,$cb,$ae,$d0,$7f,$00,$24,$00
    .byte $24,$00,$00,$00,$7f,$00,$0c,$18,$00,$7f,$df,$df,$7e,$00,$00,$5f
    .byte $00,$7f
D_1703:
    .byte $41,$00,$11,$41,$40,$00,$00,$00,$10,$00,$81,$41,$80,$0c,$00,$41
    .byte $00,$00,$00,$41,$03,$14,$11,$00,$00,$00,$16,$81,$80,$00,$41,$00
    .byte $21,$00,$1e
D_1726:
    .byte $7f
D_1727:
    .byte $00
D_1728:
    .byte $ff
D_1729:
    .byte $7f,$b0,$13,$06,$00,$0f,$04,$ff,$00,$0f,$ff,$ff,$02,$b0,$13,$06
    .byte $7f,$90,$00,$00,$7f,$d0,$f7,$10,$00,$50,$05,$ff,$7f,$00,$00,$00
D_1749:
    .byte $7f
D_174a:
    .byte $00
D_174b:
    .byte $ff
D_174c:
    .byte $7f,$1b,$30,$08,$00,$72,$30,$ff,$01,$1c,$30,$88,$00,$71,$30,$fc
    .byte $03,$0a,$f0,$04,$00,$7f,$40,$ff,$04,$1b,$20,$38,$00,$7f,$25,$ff
    .byte $07,$00,$00,$00
D_1770:
    .byte $04,$4b,$93,$00,$0c,$0f,$0a,$0a,$0f,$0f,$0f
D_177b:
    .byte $0f,$2b,$11,$f6,$24,$a0,$2f,$2f,$af,$af,$af
D_1786:
    .byte $40,$40,$40,$00,$80,$80,$80,$80,$80,$80,$80
D_1791:
    .byte $00,$00,$00,$00,$09,$09,$00,$00,$00,$00,$00
D_179c:
    .byte $00,$00,$00,$00,$00,$00,$00,$00,$00,$06,$00
D_17a7:
    .byte $05,$00,$05,$88,$88,$00,$01,$03,$01,$07,$01
D_17b2:
    .byte $0f,$0f,$0f,$00,$80,$0f,$0f,$0f,$0f,$0f,$0f
D_17bd:
    .byte $00,$16,$00,$02,$0a,$1b,$13,$0f,$13,$13,$1e
D_17c8:
    .byte $f9,$ff,$22,$46,$67,$72,$9d,$b5,$ce,$fc,$1f,$42,$78,$92,$d5,$f3
    .byte $21,$28,$5a,$61,$84,$c7,$05,$30,$4e,$65,$6b,$72,$75,$98,$a4,$b0
    .byte $d2,$d9,$ec,$f8,$2a,$55
D_17ee:
    .byte $18,$18,$19,$19,$19,$19,$19,$19,$19,$19,$1a,$1a,$1a,$1a,$1a,$1a
    .byte $1b,$1b,$1b,$1b,$1b,$1b,$1c,$1c,$1c,$1c,$1c,$1c,$1c,$1c,$1c,$1c
    .byte $1c,$1c,$1c,$1c,$1d,$1d
D_1814:
    .byte $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$01,$00
D_1821:
    .byte $0f,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
D_182e:
    .byte $00,$00,$06,$07,$08,$09,$0a,$0b,$0c,$0d,$0e,$92,$8f
D_183b:
    .byte $43
D_183c:
    .byte $18,$77,$18,$ba,$18,$03,$07,$a0,$1b,$a0,$0e,$0e,$0e,$04,$09,$09
    .byte $01,$ac,$03,$a0,$09,$09,$0b,$11,$0e,$08,$15,$ac,$15,$15,$a0,$15
    .byte $15,$15,$09,$09,$07,$00,$1e,$23,$23,$23,$23,$23,$23,$23,$23,$23
    .byte $23,$23,$23,$23,$23,$23,$04,$04,$00,$f0,$02,$a0,$1b,$a0,$00,$0f
    .byte $0f,$03,$0f,$03,$0f,$0f,$06,$06,$06,$ac,$06,$a0,$0f,$03,$13,$ac
    .byte $25,$a0,$16,$ac,$24,$a0,$14,$ac,$14,$a0,$00,$21,$1d,$a5,$00,$a0
    .byte $22,$22,$17,$17,$a5,$17,$ac,$17,$a0,$17,$17,$a5,$17,$17,$a0,$17
    .byte $17,$17,$17,$9b,$17,$94,$17,$9b,$17,$a0,$17,$02,$f0,$02,$a0,$1a
    .byte $a0,$19,$00,$10,$12,$0a,$13,$0a,$13,$0c,$0c,$0c,$0c,$0d,$0d,$14
    .byte $14,$ac,$14,$a0,$14,$1c,$9b,$1c,$a0,$21,$00,$1f,$ac,$00,$a0,$20
    .byte $a5,$22,$a0,$18,$18,$a5,$18,$a0,$18,$a5,$18,$a0,$18,$a5,$18,$a0
    .byte $18,$18,$18,$09,$09,$05,$05,$05,$05,$94,$05,$f0,$02,$ff,$00,$00
    .byte $00,$00,$bf,$c3,$f7,$18,$18,$c4,$f3,$24,$c3,$f1,$18,$18,$f3,$18
    .byte $c4,$f7,$24,$f1,$24,$f3,$24,$f1,$24,$24,$24,$f3,$24,$f1,$24,$24
    .byte $c3,$18,$18,$18,$18,$bf,$c6,$f1,$79,$64,$21,$21,$23,$24,$20,$21
    .byte $21,$12,$1e,$1e,$20,$24,$21,$21,$19,$0d,$21,$21,$23,$24,$20,$21
    .byte $21,$12,$1e,$25,$08,$24,$0d,$09,$06,$bf,$c6,$f3,$13,$1b,$f1,$1d
    .byte $f3,$1a,$f5,$1b,$f3,$18,$f5,$1a,$f1,$1b,$f3,$13,$1b,$f1,$1d,$f3
    .byte $1a,$f5,$1b,$f1,$18,$1f,$1a,$1d,$1f,$1b,$bf,$c3,$f7,$18,$18,$18
    .byte $18,$18,$18,$18,$18,$bf,$c0,$f1,$3d,$45,$45,$47,$c4,$48,$c0,$44
    .byte $45,$45,$36,$42,$42,$44,$c4,$48,$c0,$45,$45,$3d,$31,$45,$45,$47
    .byte $c4,$48,$c0,$44,$45,$45,$36,$42,$49,$2c,$c4,$48,$c0,$31,$2d,$2a
    .byte $bf,$c7,$f7,$13,$f5,$18,$1d,$f9,$1b,$f5,$18,$f3,$18,$f1,$1b,$f3
    .byte $1a,$f5,$1b,$1b,$f1,$27,$2b,$29,$bf,$ca,$f5,$72,$03,$60,$04,$60
    .byte $05,$60,$06,$60,$07,$60,$08,$60,$08,$60,$09,$f8,$60,$0a,$c8,$f6
    .byte $0c,$bf,$c6,$f3,$13,$1b,$f1,$1d,$f3,$1a,$f5,$1b,$f3,$18,$f5,$1a
    .byte $f1,$1b,$13,$c5,$24,$c6,$1b,$c5,$24,$c6,$1d,$1a,$c5,$24,$c6,$1b
    .byte $c5,$24,$24,$c6,$18,$c5,$24,$c6,$1a,$c5,$24,$c6,$1f,$c5,$24,$bf
    .byte $c3,$f7,$18,$f5,$18,$c4,$f1,$18,$c3,$f7,$18,$f3,$18,$c4,$f1,$18
    .byte $18,$c3,$f7,$18,$f5,$18,$c4,$f1,$18,$c3,$f7,$18,$f3,$18,$c4,$f1
    .byte $18,$18,$bf,$c0,$f1,$43,$4b,$4b,$4d,$3e,$4a,$4b,$4b,$3c,$48,$48
    .byte $4a,$3e,$4b,$4b,$43,$37,$4b,$4b,$4d,$3e,$4a,$4b,$4b,$3c,$48,$4f
    .byte $4a,$41,$4f,$4b,$48,$bf,$c3,$f1,$18,$c5,$24,$24,$24,$c3,$18,$c5
    .byte $24,$24,$c4,$18,$c3,$18,$c5,$24,$24,$24,$c3,$18,$c5,$24,$c4,$18
    .byte $18,$c3,$18,$c5,$24,$24,$24,$c3,$18,$c5,$24,$24,$c4,$18,$c3,$18
    .byte $c5,$24,$24,$24,$c3,$18,$c5,$24,$c4,$18,$18,$bf,$c1,$f1,$4f,$f9
    .byte $01,$f1,$4a,$f5,$01,$f1,$48,$f9,$01,$f1,$4f,$fd,$01,$f1,$3f,$f5
    .byte $01,$f1,$54,$f5,$01,$bf,$c2,$f0,$43,$01,$4b,$01,$4b,$01,$4d,$01
    .byte $3e,$01,$4a,$01,$4b,$01,$4b,$01,$3c,$01,$48,$01,$48,$01,$4a,$01
    .byte $3e,$01,$4b,$01,$4b,$01,$43,$01,$37,$01,$4b,$01,$4b,$01,$4d,$01
    .byte $3e,$01,$4a,$01,$4b,$01,$4b,$01,$3c,$01,$48,$01,$4f,$01,$4a,$01
    .byte $41,$01,$4f,$01,$4b,$01,$48,$01,$bf,$c6,$f3,$13,$1b,$f1,$1d,$f3
    .byte $1a,$f5,$1b,$f3,$18,$f5,$1a,$f1,$1b,$f3,$13,$1b,$f1,$1d,$f3,$1a
    .byte $f5,$1b,$f3,$18,$1a,$1f,$bf,$c6,$f3,$73,$01,$7b,$01,$f1,$7d,$01
    .byte $f3,$7a,$01,$f5,$7b,$01,$f3,$78,$01,$f5,$7a,$01,$f1,$7b,$01,$f3
    .byte $73,$01,$7b,$01,$f1,$7d,$01,$f3,$7a,$01,$f5,$7b,$01,$f3,$78,$01
    .byte $7a,$01,$7f,$01,$bf,$ff,$60,$61,$00,$00,$00,$bf,$c3,$f1,$18,$c5
    .byte $24,$24,$24,$c3,$18,$c5,$24,$24,$24,$c4,$24,$c5,$24,$c3,$18,$18
    .byte $18,$c5,$24,$c4,$24,$c5,$24,$24,$24,$c4,$24,$24,$c5,$24,$c4,$24
    .byte $24,$24,$24,$c5,$24,$c4,$24,$24,$c3,$18,$18,$18,$18,$bf,$ff,$60
    .byte $65,$00,$00,$00,$bf,$c0,$f1,$43,$4b,$4b,$4d,$3e,$4a,$4b,$4b,$3c
    .byte $48,$48,$4a,$3e,$4b,$4b,$43,$37,$4b,$4b,$4d,$3e,$4a,$4b,$4b,$3c
    .byte $48,$4f,$56,$4d,$5b,$57,$54,$bf,$c2,$f0,$2b,$01,$33,$01,$33,$01
    .byte $35,$01,$26,$01,$32,$01,$33,$01,$33,$01,$24,$01,$30,$01,$30,$01
    .byte $32,$01,$26,$01,$33,$01,$33,$01,$2b,$01,$1f,$01,$33,$01,$33,$01
    .byte $35,$01,$26,$01,$32,$01,$33,$01,$33,$01,$24,$01,$30,$01,$37,$01
    .byte $32,$01,$29,$01,$37,$01,$33,$01,$30,$01,$bf,$c3,$f1,$0c,$c5,$30
    .byte $c6,$1b,$c5,$30,$c3,$0c,$c6,$1a,$c5,$30,$c6,$1b,$c3,$0c,$c5,$30
    .byte $c6,$18,$c5,$30,$c3,$0c,$c5,$30,$30,$c6,$1b,$c3,$0c,$c5,$30,$c6
    .byte $1b,$c5,$30,$c3,$0c,$c6,$1a,$c5,$30,$c6,$1b,$c3,$0c,$c5,$30,$c6
    .byte $18,$1f,$c3,$0c,$c6,$1d,$1f,$1b,$bf,$c0,$f1,$43,$4b,$4b,$4d,$c4
    .byte $0c,$c0,$4a,$4b,$4b,$3c,$48,$48,$4a,$c4,$0c,$c0,$4b,$4b,$43,$37
    .byte $4b,$4b,$4d,$c4,$0c,$c0,$4a,$4b,$4b,$3c,$48,$4f,$56,$c4,$0c,$c0
    .byte $5b,$57,$54,$bf,$c9,$f7,$1f,$c4,$18,$c9,$f3,$1f,$1e,$c4,$f1,$18
    .byte $c9,$fd,$1e,$c4,$f1,$18,$c9,$fd,$7e,$a5,$c4,$f1,$18,$c9,$f5,$7e
    .byte $a5,$bf,$c9,$f3,$1f,$2b,$1e,$2a,$f1,$1f,$1e,$f7,$1e,$f3,$1e,$f7
    .byte $12,$f3,$28,$26,$fb,$19,$f3,$28,$bf,$ff,$00,$00,$00,$00,$bf,$f0
    .byte $60,$ef,$fe,$60,$64,$bf,$ff,$00,$bf,$c0,$f1,$5b,$57,$57,$59,$4a
    .byte $4a,$4b,$4b,$3c,$3c,$3c,$3e,$32,$33,$33,$37,$5b,$57,$57,$59,$4a
    .byte $4a,$4b,$4b,$3c,$3c,$3c,$3e,$32,$33,$33,$37,$bf,$ff,$60,$0c,$00
    .byte $00,$f8,$60,$0b,$c8,$f6,$0d,$bf,$c3,$f7,$0c,$0c,$f3,$0c,$fb,$0c
    .byte $ff,$0c,$00,$bf,$ff,$00,$00,$00,$f1,$60,$0b,$f0,$60,$eb,$60,$ea
    .byte $60,$e8,$60,$e6,$60,$e4,$f1,$60,$e0,$c8,$18,$f0,$60,$e4,$60,$e6
    .byte $60,$eb,$f1,$60,$ed,$bf,$c3,$ff,$0c,$00,$00,$00,$bf,$ca,$f7,$72
    .byte $02,$60,$03,$60,$04,$60,$05,$60,$06,$60,$07,$60,$08,$60,$09,$bf
    .byte $c9,$f7,$1f,$1e,$f3,$1f,$fb,$1e,$ff,$12,$00,$bf,$c3,$f1,$0c,$c5
    .byte $0c,$0c,$0c,$c3,$0c,$c5,$0c,$0c,$0c,$c3,$0c,$c5,$0c,$0c,$0c,$c3
    .byte $0c,$c5,$0c,$0c,$0c,$c3,$0c,$c5,$0c,$0c,$0c,$c3,$0c,$c5,$0c,$0c
    .byte $0c,$c3,$0c,$c5,$0c,$0c,$0c,$c3,$0c,$c5,$0c,$0c,$0c,$bf,$c0,$f1
    .byte $43,$4b,$4b,$4d,$c4,$0c,$c0,$4a,$4b,$4b,$3c,$48,$48,$4a,$c4,$0c
    .byte $c0,$4b,$4b,$43,$37,$4b,$4b,$4d,$c4,$0c,$c0,$4a,$4b,$4b,$3c,$48
    .byte $4f,$32,$c4,$0c,$c0,$37,$33,$30,$bf,$c0,$f1,$43,$4b,$4b,$4d,$3e
    .byte $4a,$4b,$4b,$3c,$48,$48,$4a,$3e,$4b,$4b,$43,$37,$4b,$4b,$4d,$3e
    .byte $4a,$4b,$4b,$3c,$48,$4f,$32,$4d,$37,$33,$30,$bf,$00,$00,$00,$00
    .byte $00,$00,$00,$00
credits_initial:
    .byte $20,$03,$0f,$04,$05,$2b,$07,$06,$18,$2b,$0d,$15,$13,$09,$03,$3a
    .byte $20,$20,$4f,$02,$0c,$09,$14,$05,$12,$01,$14,$0f,$12,$39,$31,$38
    .byte $2f,$53,$54,$52,$41,$54,$45
credits_text:
    .byte $20,$2a,$20,$2a,$20,$2a,$20,$44,$05,$14,$05,$03,$14,$05,$04,$20
    .byte $01,$0e,$04,$20,$0f,$10,$14,$09,$0d,$09,$1a,$05,$04,$20,$06,$0f
    .byte $12,$3a,$20,$4e,$54,$53,$43,$20,$2f,$20
credits_sid_model:
    .byte $38,$35,$38,$30,$20,$2a,$20,$2a,$20,$2a,$20,$43,$09,$16,$09,$0c
    .byte $09,$1a,$05,$04,$20,$10,$05,$0f,$10,$0c,$05,$20,$17,$09,$0c,$0c
    .byte $20,$01,$07,$12,$05,$05,$2c,$20,$12,$01,$13,$14,$05,$12,$20,$02
    .byte $01,$12,$13,$20,$0c,$0f,$0f,$0b,$20,$02,$05,$13,$14,$20,$0f,$0e
    .byte $20,$01,$20,$43,$52,$54,$2e,$2e,$2e,$20,$41,$0e,$04,$20,$0d,$01
    .byte $0b,$09,$0e,$07,$20,$14,$08,$05,$13,$05,$20,$12,$01,$13,$14,$05
    .byte $12,$20,$02,$01,$12,$13,$20,$0c,$0f,$0f,$0b,$20,$10,$05,$12,$06
    .byte $05,$03,$14,$20,$09,$0e,$20,$56,$49,$43,$45,$20,$04,$05,$02,$15
    .byte $07,$20,$02,$0f,$12,$04,$05,$12,$13,$2c,$20,$06,$0f,$12,$20,$02
    .byte $0f,$14,$08,$20,$4e,$54,$53,$43,$20,$01,$0e,$04,$20,$50,$41,$4c
    .byte $2c,$20,$09,$13,$20,$17,$08,$01,$14,$20,$12,$01,$03,$09,$0e,$07
    .byte $20,$14,$08,$05,$20,$02,$05,$01,$0d,$20,$09,$13,$20,$01,$0c,$0c
    .byte $20,$01,$02,$0f,$15,$14,$2e,$20,$41,$0e,$04,$20,$4e,$54,$53,$43
    .byte $20,$0e,$05,$05,$04,$13,$20,$0d,$0f,$12,$05,$20,$0c,$0f,$16,$05
    .byte $21,$20,$41,$0e,$19,$17,$01,$19,$2c,$20,$49,$20,$04,$0f,$0e,$27
    .byte $14,$20,$08,$01,$16,$05,$20,$01,$0e,$19,$20,$01,$0d,$01,$1a,$09
    .byte $0e,$07,$20,$0e,$05,$17,$20,$07,$12,$01,$10,$08,$09,$03,$13,$20
    .byte $0d,$0f,$04,$05,$13,$20,$14,$0f,$20,$13,$08,$0f,$17,$20,$19,$0f
    .byte $15,$2e,$20,$41,$0c,$0c,$20,$49,$20,$02,$12,$09,$0e,$07,$20,$09
    .byte $0e,$20,$14,$08,$09,$13,$20,$04,$05,$0d,$0f,$20,$09,$13,$20,$0d
    .byte $19,$20,$0c,$0f,$16,$05,$20,$06,$0f,$12,$20,$12,$01,$13,$14,$05
    .byte $12,$20,$02,$01,$12,$13,$20,$01,$0e,$04,$20,$01,$0e,$20,$0f,$12
    .byte $09,$07,$09,$0e,$01,$0c,$20,$14,$15,$0e,$05,$20,$49,$20,$03,$0f
    .byte $0d,$10,$0f,$13,$05,$04,$20,$14,$0f,$20,$07,$0f,$20,$01,$0c,$0f
    .byte $0e,$07,$20,$17,$09,$14,$08,$20,$14,$08,$05,$20,$03,$01,$0d,$10
    .byte $19,$20,$09,$0e,$14,$12,$0f,$20,$13,$14,$0f,$12,$19,$2e,$20,$54
    .byte $08,$09,$13,$20,$09,$13,$20,$14,$08,$05,$20,$d3,$d4,$d2,$c1,$d4
    .byte $c5,$20,$04,$05,$02,$15,$14,$20,$09,$0e,$20,$32,$30,$31,$37,$2e
    .byte $20,$28,$4e,$0f,$14,$08,$09,$0e,$07,$20,$13,$10,$05,$03,$09,$01
    .byte $0c,$2c,$20,$0a,$15,$13,$14,$20,$01,$20,$0f,$0e,$05,$20,$0d,$01
    .byte $0e,$20,$07,$12,$0f,$15,$10,$2e,$2e,$2e,$29,$20,$4b,$05,$05,$10
    .byte $20,$14,$08,$05,$20,$01,$12,$14,$20,$0f,$06,$20,$04,$05,$0d,$0f
    .byte $13,$20,$01,$0c,$09,$16,$05,$21,$20,$2e,$2e,$2e,$20,$08,$14,$14
    .byte $10,$3a,$2f,$2f,$17,$17,$17,$2e,$0f,$02,$0c,$09,$14,$05,$12,$01
    .byte $14,$0f,$12,$39,$31,$38,$2e,$03,$0f,$0d,$20,$2e,$2e,$2e,$00
