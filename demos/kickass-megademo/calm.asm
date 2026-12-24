//==============================================================================
//  DRIFT - an original calm ambient SID tune by RetroDubTRVA
//
//  Four slow chords (Am9 - Fmaj7 - Cmaj7 - G6/9, 32 steps each, one step = 20
//  frames, about 2.5 notes a second) and about 50 seconds before the loop:
//    voice 1  soft pulse pad on the chord root, PWM, 1.5 s release
//    voice 2  plucked pulse arpeggio through the chord tones (pentatonic-ish,
//             with rests so it breathes)
//    voice 3  triangle echo of voice 2, three steps late
//    filter   low-pass on the pad and the echo, cutoff drifting on a slow sine
//
//  Relocatable: the macro is assembled once at $1000 (live) and once, with
//  .pseudopc, into the stash from which it is copied back to $1000.
//  entry points:  init = TUNE      play = TUNE+3 (call once per frame)
//==============================================================================

// SID frequency register for a MIDI note. Tuned for the NTSC clock (1022727 Hz): the
// owner runs NTSC. On PAL (985248 Hz) it plays about 65 cents flat, uniformly.
.const SID_CLOCK = 1022727
.function midiFreq(n) { .return round(440*pow(2,(n-69)/12) * 16777216/SID_CLOCK) }

.var calmChords = List()
    .eval calmChords.add(List().add(64,69,71,72,76,79))     // Am9
    .eval calmChords.add(List().add(65,69,72,76,77,81))     // Fmaj7
    .eval calmChords.add(List().add(64,67,71,72,76,79))     // Cmaj7
    .eval calmChords.add(List().add(62,67,69,71,74,79))     // G6/9
.var calmPad   = List().add(57, 53, 60, 55)                  // roots: A3 F3 C4 G3
.var calmPat   = List().add(0,-1,2,4, -1,3,5,-1, 4,2,-1,1, 3,-1,2,5)

.function calmNote(i) {                                      // MIDI note of arp step i, 0 = rest
    .var chord = calmChords.get(floor(i/32))
    .var p = calmPat.get((i + 5*floor(i/32)) & 15)
    .if (p < 0) .return 0
    .return chord.get(p)
}

.macro CalmTune() {
    .var begin = *
    jmp init
    jmp play

init:
    lda #0
    ldx #$18
!:  sta $d400,x
    dex
    bpl !-
    lda #$b9                    // pad: attack 800 ms, decay 750 ms
    sta $d405
    lda #$aa                    // sustain 10, release 1.5 s
    sta $d406
    lda #$08                    // pluck: attack 2 ms, decay 300 ms
    sta $d40c
    lda #$08                    // sustain 0, release 300 ms
    sta $d40d
    lda #$28                    // echo: attack 16 ms, decay 300 ms
    sta $d413
    lda #$08
    sta $d414
    lda #$08
    sta $d40a                   // pluck pulse width $0800 (square)
    lda #$07
    sta $d411                   // echo pulse width (triangle ignores it)
    lda #$45                    // resonance 4, filter voices 1 and 3
    sta $d417
    lda #$1f                    // low-pass, volume 15
    sta $d418
    lda #1
    sta stepcnt                 // first step happens on the first call
    lda #0
    sta step
    sta lfo
    sta gate2
    sta gate3
    rts

play:
    // slow LFOs: filter cutoff and pad pulse width
    inc lfo
    lda lfo
    lsr
    tax
    lda cutTab,x
    sta $d416
    lda pwTab,x
    sta $d403

    dec stepcnt
    bne gates
    lda #20
    sta stepcnt
    ldx step

    txa                         // pad: new chord every 32 steps
    and #31
    bne padOff
    txa
    lsr
    lsr
    lsr
    lsr
    lsr
    tay
    lda padLo,y
    sta $d400
    lda padHi,y
    sta $d401
    lda #$41
    sta $d404
    jmp arp
padOff:
    cmp #28                     // let the pad ring out before the next chord
    bne arp
    lda #$40
    sta $d404

arp:
    lda arpHi,x                 // voice 2: pluck
    beq noArp
    sta $d408
    lda arpLo,x
    sta $d407
    lda #$41
    sta $d40b
    lda #12
    sta gate2
noArp:
    txa                         // voice 3: the same notes, three steps late
    sec
    sbc #3
    and #127
    tay
    lda arpHi,y
    beq noEcho
    sta $d40f
    lda arpLo,y
    sta $d40e
    lda #$11
    sta $d412
    lda #12
    sta gate3
noEcho:
    inx
    txa
    and #127
    sta step

gates:
    lda gate2                   // release the plucks so the next one retriggers
    beq g3
    dec gate2
    bne g3
    lda #$40
    sta $d40b
g3: lda gate3
    beq gdone
    dec gate3
    bne gdone
    lda #$10
    sta $d412
gdone:
    rts

stepcnt: .byte 1
step:    .byte 0
lfo:     .byte 0
gate2:   .byte 0
gate3:   .byte 0

padLo:   .for (var c = 0; c < 4; c++) .byte <midiFreq(calmPad.get(c))
padHi:   .for (var c = 0; c < 4; c++) .byte >midiFreq(calmPad.get(c))
arpLo:   .for (var i = 0; i < 128; i++) .byte calmNote(i) == 0 ? 0 : <midiFreq(calmNote(i))
arpHi:   .for (var i = 0; i < 128; i++) .byte calmNote(i) == 0 ? 0 : >midiFreq(calmNote(i))
cutTab:  .fill 256, round(80 + 55*sin(toRadians(i*360/256)))
pwTab:   .fill 256, round(8 + 3*sin(toRadians(i*360/256 + 90)))

    .errorif (* - begin) > 2048, "Drift must fit the 2 KB stash slice"
}
