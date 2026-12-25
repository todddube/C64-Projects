//==============================================================================
//  C64 PROJECTS DISK BOOT   by RetroDubTRVA
//
//  First file on c64-projects.d81.  LOAD"*",8,1 and nothing else: the file loads
//  at $02a7 and runs on into the BASIC vectors at $0300-$0303.  When LOAD is
//  done BASIC prints READY and jumps through $0302, which now points here.  We
//  put the vector back, load "menu" and run it.
//==============================================================================
.const SETMSG = $ff90
.const SETNAM = $ffbd
.const SETLFS = $ffba
.const LOAD   = $ffd5
.const IMAIN  = $0302                   // BASIC main loop vector

.encoding "petscii_mixed"

* = $02a7 "Boot"                        // $02a7-$02ff is free RAM
boot:
    lda #$83                            // the stock vector, $a483
    sta IMAIN
    lda #$a4
    sta IMAIN+1
    lda #0
    jsr SETMSG                          // no SEARCHING/LOADING text, as after RUN
    lda #nameEnd-name
    ldx #<name
    ldy #>name
    jsr SETNAM
    lda #1
    ldx $ba                             // the drive we came from
    ldy #1
    jsr SETLFS
    lda #0
    jsr LOAD
    bcs failed
    stx $2d
    sty $2e
    jsr $a659                           // CLR, TXTPTR to the start
    jmp $a7ae                           // run it
failed:
    jmp $a474                           // READY.
name:
    .text "menu"
nameEnd:

    .errorif * > $0300, "boot code runs into the BASIC vectors"
    .fill $0300 - *, 0
    .word $e38b                         // $0300: BASIC error handler, unchanged
    .word boot                          // $0302: our autostart
