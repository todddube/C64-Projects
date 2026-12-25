//==============================================================================
//  Data: tables, texts, menu, graphics and tunes, packed around the VIC's blocks
//==============================================================================
.encoding "screencode_upper"

* = codeEnd "Engine data"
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
strBonus: .text "BONUS "
strBoNum: .text "0"
         .byte $ff
strEx:   .text "EXAMPLE "
strExNum: .text "00"
         .byte $ff

spritePtrs:  .byte SPR_PTR, SPR_PTR+2, SPR_PTR+1, SPR_PTR+2     // disc, lesson-11 ball, ring, ball
spriteCols:  .byte YELLOW, CYAN, LIGHT_RED, LIGHT_GREEN

.var scrollHue = List().add(WHITE, YELLOW, LIGHT_GREEN, CYAN, LIGHT_GREY, CYAN, LIGHT_GREEN, YELLOW)
scrollColors:                            // 80 bytes: two rows, colour slides along the columns
    .for (var r = 0; r < 2; r++)
        .for (var c = 0; c < 40; c++)
            .byte scrollHue.get(((c>>1)+r) & 7)

// tunes: 0 Drift (original), 1 Nightshift (example 09), 2 80's Ad (lesson 10)
tuneStashLo: .byte <CALM_STASH, <NS_STASH, <AD_STASH
tuneStashHi: .byte >CALM_STASH, >NS_STASH, >AD_STASH
tunePages:   .byte ceil((calmStashEnd-CALM_STASH)/256), ceil(music.size/256), ceil(adsid.size/256)
tuneInitLo:  .byte <TUNE, <music.init, <adsid.init
tuneInitHi:  .byte >TUNE, >music.init, >adsid.init
tunePlayLo:  .byte <(TUNE+3), <music.play, <adsid.play
tunePlayHi:  .byte >(TUNE+3), >music.play, >adsid.play
tuneA:       .byte 0, music.startSong-1, adsid.startSong-1

// keyboard: row select, keys that count (SHIFTs masked), 64 commands
rowSel: .fill 8, 255-(1<<i)
rowAnd: .byte $ff, $7f, $ff, $ff, $ff, $ff, $ef, $ff
keyMap:
    .byte 0, K_GO, 0, 0, 0, 0, 0, K_DOWN          // DEL RETURN CRSR-LR F7 F1 F3 F5 CRSR-UD
    .byte 3, 0, 0, 4, 0, 0, 0, 0                  // 3 W A 4 Z S E SHIFT
    .byte 5, 0, 0, 6, 13, 12, K_TOUR, 0           // 5 R D 6 C F T X
    .byte 7, 0, 0, 8, 0, 0, 0, 0                  // 7 Y G 8 B H U V
    .byte 9, 0, 0, 10, K_TUNE, 0, 0, 0            // 9 I J 0 M K O N
    .byte 0, 0, 0, 11, 0, 0, 0, 0                 // + P L - . : @ ,
    .byte 0, 0, 0, 0, 0, 0, 0, 0
    .byte 1, 0, 0, 2, K_SPACE, 0, 0, K_STOP       // 1 <- CTRL 2 SPACE C= Q STOP
bitMask: .fill 8, 128>>i

rowLo: .fill 25, <(TXT_SCR + i*40)
rowHi: .fill 25, >(TXT_SCR + i*40)
rainbow: .byte RED, ORANGE, YELLOW, LIGHT_GREEN, GREEN, CYAN, LIGHT_BLUE, BLUE, PURPLE, LIGHT_RED, ORANGE, YELLOW, WHITE, YELLOW, ORANGE, LIGHT_RED
cursorBar: .byte LIGHT_BLUE, BLUE, BLUE, BLUE, BLUE, BLUE, BLUE, BLUE, BLUE, LIGHT_BLUE

// the curtain easing: rows of picture visible for t = 0..24
ease:
    .fill EASE_STEPS+1, round(PIC_ROWS*(1-cos(PI*i/EASE_STEPS))/2)

// two raster bars (blue and orange), one every 64 lines
.function barcol(n) {
    .var i = n & 63
    .var blue = List().add(BLACK, BLUE, BLUE, LIGHT_BLUE, LIGHT_BLUE)
    .var red  = List().add(BLACK, BROWN, BROWN, RED, ORANGE)
    .var d1 = abs(i-32)
    .var d2 = abs(((i+32)&63)-32)
    .var l1 = max(0, 4 - floor(d1/2))
    .var l2 = max(0, 4 - floor(d2/2))
    .if (l1 >= l2) .return blue.get(l1)
    .return red.get(l2)
}
bartab:
    .fill 272, barcol(i)

//--- the scene table -------------------------------------------------------------
.var scInit = List().add(cpInit, tunInit, muxInit, giInit, dyInit, plInit, fiInit, teInit, eqInit, koInit, caInit, fwInit, cuInit)
.var scCol  = List().add(cpCol,  tunCol,  muxCol,  giCol2, dyCol,  plCol,  fiCol,  teCol,  eqCol,  koCol,  caCol, fwCol, cuCol)
.var scText = List().add(tx1, tx2, tx3, tx4, tx5, tx6, tx7, tx8, tx9, tx10, tx11, tx12, tx13)
.var scName = List().add(nm1, nm2, nm3, nm4, nm5, nm6, nm7, nm8, nm9, nm10, nm11, nm12, nm13)
scInitLo: .fill SCENES, <scInit.get(i)
scInitHi: .fill SCENES, >scInit.get(i)
scColLo:  .fill SCENES, <scCol.get(i)
scColHi:  .fill SCENES, >scCol.get(i)
scTextLo: .fill SCENES, <scText.get(i)
scTextHi: .fill SCENES, >scText.get(i)
scNameLo: .fill SCENES, <scName.get(i)
scNameHi: .fill SCENES, >scName.get(i)
scNum10:  .text "0000000001100"
scNum1:   .text "1234567890112"
scSpr:    .byte 0, 0, 0, 0, 0, 0, 0, 0, 0, $0f, $0f, 0, 0         // the bouncing sprites
scTune:   .byte 2, $ff, $ff, 0, $ff, $ff, 1, $ff, 1, 0, $ff, 2, 0 // tune to bring in, $ff = keep
.var names = List().add("MUSIC IRQ", "SCRIPTING", "FUNCTIONS", "GRAPHICS", "SCOPING", "PSEUDOCOMMANDS", "PREPROCESSOR", "LIBRARIES", "PSID IMPORT", "KOALA IMPORT", "FLOYD-STEINBERG", "FIREWORKS", "THE CUBE")
scNameCol: .fill SCENES, 20-names.get(i).size()
nm1:  .text names.get(0)
      .byte $ff
nm2:  .text names.get(1)
      .byte $ff
nm3:  .text names.get(2)
      .byte $ff
nm4:  .text names.get(3)
      .byte $ff
nm5:  .text names.get(4)
      .byte $ff
nm6:  .text names.get(5)
      .byte $ff
nm7:  .text names.get(6)
      .byte $ff
nm8:  .text names.get(7)
      .byte $ff
nm9:  .text names.get(8)
      .byte $ff
nm10: .text names.get(9)
      .byte $ff
nm11: .text names.get(10)
      .byte $ff
nm12: .text names.get(11)
      .byte $ff
nm13: .text names.get(12)
      .byte $ff

//--- scroll texts: what each scene shows, and how KickAssembler made it ----------
scrollIntro:
    .text "      ELEVEN KICKASSEMBLER EXAMPLES, TWO BONUS SCENES ... "
    .byte $ff
tx3:
    .text "     FORTY BALLS FROM EIGHT SPRITES. THE SINE TABLES COME FROM .FILL AND A FUNCTION, THE LOOPS USE MULTILABELS, AND FIVE IRQS PER FRAME REUSE THE SPRITES.   "
    .byte $ff
tx4:
    .text "     LOADPICTURE READS THE FONT FROM A GIF WHILE ASSEMBLING. HERE EVERY PIXEL OF IT LIGHTS ONE LAMP, 640 LAMPS IN ALL.   "
    .byte $ff
tx5:
    .text "     DIFFERENT Y CHARACTER POSITION, OR DYCP: THE LETTERS ARE DRAWN INTO THE CHARSET, EACH AT ITS OWN HEIGHT. ITS LABELS LIVE IN THEIR OWN SCOPE.   "
    .byte $ff
tx6:
    .text "     PLASMA: SINES ADDED UP, 49 DITHERED SHADES OF FOUR COLOURS. THE CODE IS FULL OF MOV AND MOV16, WHICH THE 6502 DOES NOT HAVE. PSEUDOCOMMANDS ADD THEM.   "
    .byte $ff
tx7:
    .text "     FIRE: EACH CELL IS THE AVERAGE OF THE FOUR BELOW IT. ONE #DEFINE AND THE PREPROCESSOR BUILDS A DEMO THAT BURNS BLUE INSTEAD.   "
    .byte $ff
tx8:
    .text "     TECH-TECH: FOUR CHARSETS, EACH WITH THE LOGO A BIT FURTHER RIGHT, AND A NEW ONE CHOSEN ON EVERY RASTER LINE. THE IRQ AND MOV HELPERS COME FROM IMPORTED LIBRARIES.   "
    .byte $ff
tx9:
    .text "     NIGHTSHIFT BY AGEMIXER, IMPORTED WITH LOADSID. THE PLAYER WRITES INTO RAM UNDER THE SID, SO THE ANALYSER SEES EVERY NOTE.   "
    .byte $ff
tx10:
    .text "     A KOALA PAINTER PICTURE, SPLIT INTO BITMAP, SCREEN AND COLOURS BY LOADBINARY. THE WATER IS ONE SCROLL REGISTER REWRITTEN ON EVERY LINE.   "
    .byte $ff
tx11:
    .text "     A JPG, DITHERED TO ONE BIT PER PIXEL BY A SCRIPT WHILE ASSEMBLING. THE BITMAP STANDS STILL: ONLY ITS COLOURS FLOW. ALL CODE BY RETRODUBTRVA.   "
    .byte $ff

//--- small scene tables ------------------------------------------------------------
strCp1: .text "THREE VOICES"
        .byte $ff
strCp2: .text "ONE RASTER"
        .byte $ff
strCp3: .text "INTERRUPT"
        .byte $ff
barOfs: .fill 7, i*13
.var barHues = List()                    // dark to light, per bar; no white: that is the text
.eval barHues.add(List().add(BROWN, BROWN, RED, RED, LIGHT_RED))
.eval barHues.add(List().add(BROWN, BROWN, RED, ORANGE, YELLOW))
.eval barHues.add(List().add(DARK_GREY, BROWN, GREEN, GREEN, LIGHT_GREEN))
.eval barHues.add(List().add(BLUE, BLUE, LIGHT_BLUE, LIGHT_BLUE, CYAN))
.eval barHues.add(List().add(BLUE, BLUE, BLUE, LIGHT_BLUE, LIGHT_BLUE))
.eval barHues.add(List().add(BLUE, BLUE, PURPLE, PURPLE, LIGHT_RED))
.eval barHues.add(List().add(DARK_GREY, DARK_GREY, GREY, GREY, LIGHT_GREY))
.function copperCol(bar, line, dim) {
    .var level = 5 - floor(abs(line-6)*5/6.01) - dim
    .if (level <= 0) .return barHues.get(bar).get(0)
    .return barHues.get(bar).get(min(4, level-0))
}
copper:
    .for (var b = 0; b < 7; b++) .for (var l = 0; l < 13; l++) .byte copperCol(b, l, 0)
    .fill 128-91, 0
    .for (var b = 0; b < 7; b++) .for (var l = 0; l < 13; l++) .byte copperCol(b, l, 3)
ditherChars:
    .var bayer = List().add(0,8,2,10, 12,4,14,6, 3,11,1,9, 15,7,13,5)
    .for (var l = 0; l <= 48; l++)
        .for (var y = 0; y < 8; y++) {
            .var b = 0
            .for (var x = 0; x < 4; x++) {
                .var v = floor(l/16)
                .if (mod(l,16) > bayer.get((y&3)*4+x)) .eval v = v+1
                .eval b = b*4 + v
            }
            .byte b
        }
rampSrc: .fill 128, round(48*abs(i-64)/64)
embers:  .for (var i = 0; i < 64; i++) .byte (i&3) != 0 ? 48 : (i>>1)
cool:    .fill 49, max(0, round(i*0.95-1.1))
.function hueCol(i) {
    .var light = List().add(WHITE, YELLOW, LIGHT_GREEN, CYAN, LIGHT_BLUE, PURPLE, LIGHT_RED, YELLOW)
    .var dark  = List().add(BROWN, BROWN, BLACK, BLUE, BLUE, BLACK, RED, RED)
    .var n = floor(i/16)
    .return light.get(n)*16 + dark.get(n)
}
hueSrc:  .fill 128, hueCol(i)
starChars:                               // nothing, and three sizes of star
    .fill 8, 0
    .byte 0, 0, 0, $10, 0, 0, 0, 0
    .byte 0, $04, 0, 0, 0, 0, $40, 0
    .byte 0, 0, $10, $38, $10, 0, 0, 0
starCols: .byte DARK_GREY, GREY, LIGHT_BLUE, WHITE
ballOrder: .byte 128, 96, -96, 64, -64, 32, -32, 0       // last entry = sprite 0
muxRowY:  .fill 5, 55 + i*MUX_STEP
muxLines: .fill 5, MUX_LINE + i*MUX_STEP
ballCol:                                 // by angle/16: near = bright, far = dark
    .byte YELLOW, YELLOW, ORANGE, LIGHT_RED, RED, BROWN, BLUE, BLUE
    .byte BLUE, BLUE, PURPLE, LIGHT_BLUE, CYAN, LIGHT_GREEN, YELLOW, YELLOW
ballShape:                               // multicolour: sprite colour, white glint, black shade
    .for (var y = 0; y < 21; y++)
        .for (var bx = 0; bx < 3; bx++) {
            .var b = 0
            .for (var p = 0; p < 4; p++) {
                .var x = (bx*4+p)*2 + 1 - 12
                .var yy = y - 10
                .var v = 0
                .if (sqrt(x*x+yy*yy) <= 10.4) .eval v = 2
                .if (v == 2 && sqrt((x+2)*(x+2)+(yy+2)*(yy+2)) > 9.6) .eval v = 3
                .if (v == 2 && sqrt((x+4)*(x+4)+(yy+4)*(yy+4)) < 2.6) .eval v = 1
                .eval b = b*4 + v
            }
            .byte b
        }
    .byte 0
ledChars:                                // lamp off, lamp on
    .byte 0, 0, 0, $18, $18, 0, 0, 0
    .byte $3c, $7e, $ff, $ff, $ff, $ff, $7e, $3c
ledHue:                                  // 16 colours, twice
    .for (var i = 0; i < 2; i++)
        .byte RED, ORANGE, YELLOW, WHITE, YELLOW, LIGHT_GREEN, GREEN, CYAN, WHITE, CYAN, LIGHT_BLUE, BLUE, PURPLE, LIGHT_RED, WHITE, LIGHT_RED
giText:  .text "KICKASSEMBLER ... EVERY PIXEL IS A LAMP ... RETRODUBTRVA "
         .byte $ff
dyText:  .text "                                        "
         .text "SCOPING ... EVERY LETTER RIDES ITS OWN WAVE ... LABELS IN HERE ARE NOT SEEN OUT THERE ... "
         .text "GREETINGS TO EVERYONE STILL CODING THE 6502 ..."
         .text "                                        "
dyTextEnd:
dyBaseLo: .fill 40, <(WORK + i*48)
dyBaseHi: .fill 40, >(WORK + i*48)
dyFx1:   .fill 8, round(i*5/8)
dyHueA:  .byte BLUE, LIGHT_BLUE, CYAN, WHITE, WHITE, CYAN, LIGHT_BLUE, BLUE, BLUE, LIGHT_BLUE, CYAN, WHITE, WHITE, CYAN, LIGHT_BLUE, BLUE
dyHueB:  .byte RED, ORANGE, YELLOW, WHITE, WHITE, YELLOW, ORANGE, RED, RED, LIGHT_RED, YELLOW, WHITE, WHITE, YELLOW, LIGHT_RED, RED
dyHueC:  .byte GREEN, LIGHT_GREEN, YELLOW, WHITE, WHITE, YELLOW, LIGHT_GREEN, GREEN, GREEN, LIGHT_GREEN, CYAN, WHITE, WHITE, CYAN, LIGHT_GREEN, GREEN
teD018:  .fill 4, toD018(S3, WORK + i*$800)
teRows:  .byte 0, 0, RED, LIGHT_RED, YELLOW, WHITE, 0, 0, BLUE, LIGHT_BLUE, CYAN, WHITE, 0, 0, GREEN, LIGHT_GREEN, YELLOW, WHITE, 0, 0, 0
eqRows:  .byte 0, WHITE, LIGHT_RED, LIGHT_RED, ORANGE, ORANGE, YELLOW, YELLOW, YELLOW, LIGHT_GREEN, LIGHT_GREEN, LIGHT_GREEN, GREEN, GREEN, GREEN
         .byte LIGHT_BLUE, LIGHT_BLUE, BLUE, BLUE, BLUE, 0
eqChars:
    .for (var h = 0; h <= 8; h++) .for (var y = 0; y < 8; y++) .byte (y >= 8-h && (y&3) != 3) ? $7e : 0
    .for (var h = 0; h <= 8; h++) .for (var y = 0; y < 8; y++) .byte (y < h && (y&1) == 0) ? $7e : 0
sinQ:    .fill 64, round(255*sin(toRadians(i*90/64)))
engineDataEnd:
.errorif engineDataEnd > TXT_SCR, "engine data runs into the text screen"

//--- page sized tables -------------------------------------------------------------
* = $0820 "Menu texts"
.macro Row(str) {
    .text str
    .fill 40 - str.size(), $20
}
.var descs = List()
.eval descs.add("  COPPER BARS, KICKED BY THE MUSIC")
.eval descs.add("  A TUNNEL COMPUTED BY THE ASSEMBLER")
.eval descs.add("  40 BALLS FROM 8 SPRITES")
.eval descs.add("  A GIF FONT ON A WALL OF LAMPS")
.eval descs.add("  DYCP: EVERY LETTER ON ITS OWN WAVE")
.eval descs.add("  PLASMA, 49 DITHERED SHADES")
.eval descs.add("  FIRE. ONE #DEFINE TURNS IT BLUE")
.eval descs.add("  TECH-TECH: A LOGO BENT LINE BY LINE")
.eval descs.add("  SPECTRUM ANALYSER ON THE LIVE SID")
.eval descs.add("  A KOALA PICTURE UNDER WATER")
.eval descs.add("  A DITHERED CAMEL IN FLOWING COLOURS")
.eval descs.add("  FIREWORKS OVER THE BAY, AND IN IT")
.eval descs.add("  REAL-TIME 3D, LIT AND MIRRORED")
// (two scroll texts that did not fit above)
tx1:
    .text "     THE EXAMPLE PLAYS A TUNE FROM A RASTER IRQ. SO DOES THIS ONE, AND THE SAME IRQ CHAIN PAINTS THE COPPER BARS LINE BY LINE. EVERY NEW NOTE KICKS THE RING.   "
    .byte $ff
tx2:
    .text "     A TUNNEL WITH NO MATHS IN IT: THE ASSEMBLER'S SCRIPTS WORKED OUT ANGLE AND DEPTH OF ALL 840 CELLS. THE 6502 JUST ADDS THE TIME AND LOOKS UP THE SHADE.   "
    .byte $ff
descLo:  .fill SCENES, <(desc + i*40)
descHi:  .fill SCENES, >(desc + i*40)
tuneNames: .text "DRIFT (RETRODUBTRVA)"
         .text "NIGHTSHIFT, AGEMIXER"
         .text "80'S AD (FEGOLHUZZ) "
tuneNameOfs: .byte 0, 20, 40
menuCols:
    .byte YELLOW, LIGHT_GREY, DARK_GREY
    .fill 11, WHITE
    .byte LIGHT_RED, LIGHT_RED, DARK_GREY, YELLOW, 0, CYAN, DARK_GREY, LIGHT_GREEN, LIGHT_GREEN, LIGHT_GREEN, LIGHT_GREEN

techSpace:

* = $8000 "Menu page"
MENUPAGE:
    Row("            KICKASS MEGADEMO")
    Row("            BY RETRODUBTRVA")
    Row("  ------------------------------------")
    Row("  1   MUSIC IRQ           COPPER BARS")
    Row("  2   SCRIPTING           TUNNEL")
    Row("  3   FUNCTIONS           40 BALLS")
    Row("  4   GRAPHICS            LED WALL")
    Row("  5   SCOPING             DYCP")
    Row("  6   PSEUDOCOMMANDS      PLASMA")
    Row("  7   PREPROCESSOR        FIRE")
    Row("  8   LIBRARIES           TECH-TECH")
    Row("  9   PSID IMPORT         ANALYSER")
    Row("  0   KOALA IMPORT        WATER")
    Row("  -   FLOYD-STEINBERG     COLOUR FLOW")
    Row("  F   FIREWORKS           ON THE WATER")
    Row("  C   THE CUBE            3D + MIRROR")
    Row("  ------------------------------------")
    Row("")
    Row("")
    Row("  NOW PLAYING:")
    Row("  ------------------------------------")
    Row("  CRSR/JOY 2  CHOOSE    RETURN  START")
    Row("  T  TOUR OF ALL 13     M   NEXT TUNE")
    Row("  RUN/STOP  EXIT")
    Row("  IN A DEMO: SPACE NEXT, RUN/STOP MENU")

//--- cell tables: one byte per screen cell (02: scripts at work) -------------------
.function cellAngle(n) { .return atan2(floor(n/40)-10+0.01, (mod(n,40)-19.5)*0.98) }
.function cellDist(n)  { .return sqrt(pow(floor(n/40)-10,2) + pow(mod(n,40)-19.5,2)) }
* = $4900 "Tunnel tables"
tunTab:  .fill CELLS, <floor(110*log(cellDist(i)+0.6) + 2*128*cellAngle(i)/(2*PI) + 1024)
rosTab:  .fill CELLS, <floor(900/(cellDist(i)+2.5) + 22*sin(5*cellAngle(i)) + 1024)

* = $7a40 "Logo and tables"
    // the font from the GIF, with its I straightened and the signs it lacks added
.var charsetPic = LoadPicture("assets/2x2char.gif", List().add($000000, $ffffff))
.function box(x, y, x1, y1, x2, y2) { .return (x >= x1 && x <= x2 && y >= y1 && y <= y2) ? 1 : 0 }
.function fontPixel(c, x, y) {
    .if (x < 0 || y < 0 || x > 15 || y > 14) .return 0
    .if (c == 9)  .return box(x,y,5,0,9,14)                                             // I
    .if (c == 33) .return box(x,y,5,0,9,8) | box(x,y,5,11,9,14)                         // !
    .if (c == 35) .return box(x,y,3,0,5,14) | box(x,y,9,0,11,14) | box(x,y,1,3,13,5) | box(x,y,1,9,13,11)  // #
    .if (c == 39) .return box(x,y,5,0,8,4)                                              // '
    .if (c == 45) .return box(x,y,2,6,12,8)                                             // -
    .if (c == 58) .return box(x,y,5,3,8,6) | box(x,y,5,11,8,14)                         // :
    .return (charsetPic.getSinglecolorByte(2*c + (x>>3), y) >> (7-(x&7))) & 1
}
.function fontByte(c, half, y) {
    .var b = 0
    .for (var x = 0; x < 8; x++) .eval b = b*2 + fontPixel(c, half*8+x, y)
    .return b
}
    // the logo: the same font, enlarged with scale2x (rounds the corners)
.function bigPixel(c, x, y) {
    .var px = x>>1
    .var py = y>>1
    .var p = fontPixel(c, px, py)
    .var h = fontPixel(c, px + (x&1)*2 - 1, py)
    .var v = fontPixel(c, px, py + (y&1)*2 - 1)
    .var h2 = fontPixel(c, px + 1 - (x&1)*2, py)
    .var v2 = fontPixel(c, px, py + 1 - (y&1)*2)
    .if (h == v && h != v2 && v != h2) .return h
    .return p
}
.var logoWord = List().add(11, 9, 3, 11, 1, 19, 19)          // KICKASS
.function logoByte(col, y) {
    .if (col >= 28) .return 0
    .var b = 0
    .for (var x = 0; x < 8; x++) .eval b = b*2 + bigPixel(logoWord.get(floor(col/4)), mod(col,4)*8+x, y)
    .return b
}
logo:    .for (var r = 0; r < 4; r++) .for (var c = 0; c < 31; c++) .for (var y = 0; y < 8; y++) .byte logoByte(c, r*8+y)
swing:   .fill 256, round(15.5 + 10*sin(toRadians(i*720/256)) + 5.4*sin(toRadians(i*1800/256)))
.function logc(i) {
    .if (i < 1) .return 0
    .return max(0, min(39, round(6.2*(log(i+0.4)/log(2)-0.6))))
}
logCol:  .fill 224, logc(i)
         .errorif * > $8000, "logo block too long"

* = $88c0 "Bouncing sprite sines"
xlo: .fill 256, <sinus(i, 138, 184, 256)
xhi: .fill 256, >sinus(i, 138, 184, 256)
ysin: .fill 256, sinus(i, 70, 125, 256)

* = $c840 "Water"
ripple:  .for (var a = 0; a < 4; a++) .for (var i = 0; i < 232; i++) .byte $d0 + round(3 + a*sin(toRadians(i*360/32)))

* = $d000 "Ring table (RAM under I/O)"
ringStash: .fill CELLS, <floor(5*cellDist(i) + 10*sin(3*cellAngle(i)) + 1024)

//==============================================================================
//  GRAPHICS AND TUNES, placed in their banks
//==============================================================================
* = D16BUF "Line and work buffers" virtual
    .fill $400, 0

* = TXT_SCR "Text screen" virtual
    .fill 1024, 0

// 03: the bouncing shapes, drawn by script: a disc and a ring; lesson 11: its ball
.macro SpriteData() {
    .for (var shape=0; shape<2; shape++) {
        .for (var y=0; y<21; y++) {
            .for (var bx=0; bx<3; bx++) {
                .var b = 0
                .for (var bit=0; bit<8; bit++) {
                    .var d = sqrt(pow(bx*8+bit-11.5,2)+pow(y-10,2))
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
    .byte   0,   0,   0,   0, 126,   0,   1, 255, 128,   3, 255, 192,   7, 249, 224
    .byte   7, 252, 224,  15, 254, 240,  15, 254, 240,  31, 255, 248,  31, 255, 248
    .byte  31, 255, 248,  31, 255, 248,  31, 255, 248,  15, 255, 240,  15, 255, 240
    .byte   7, 255, 224,   7, 255, 224,   3, 255, 192,   1, 255, 128,   0, 126,   0
    .byte   0,   0,   0,   0
}
* = SPR_B1 "Sprites bank 1"
    SpriteData()

* = CHARSET "2x2 charset"               // 04: LoadPicture turns the GIF into a charset
    .fill $200, fontByte(i>>3, 0, i&7)
    .fill $200, fontByte(i>>3, 0, 8+(i&7))
    .fill $200, fontByte(i>>3, 1, i&7)
    .fill $200, fontByte(i>>3, 1, 8+(i&7))

* = SPR_B2 "Sprites bank 2"
    SpriteData()

* = CAM_BMP "Camel (Floyd-Steinberg), 21 rows"
    .var pic1 = floydSteinberg("assets/camel.jpg")
    .fill CELLS*8, pic1.get(i)

* = CALM_STASH "Drift stash"
    .pseudopc TUNE {
        CalmTune()
    }
calmStashEnd:
* = NS_STASH "Nightshift stash"
    .fill music.size, music.getData(i)
* = AD_STASH "80's Ad stash (RAM under I/O)"
    .fill adsid.size, adsid.getData(i)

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

//--- the Koala picture, packed: 21 of its 25 rows (the top two and last two are empty) ---
.const KOA_SKIP = 2*40
.var kb = List()
.for (var i = 0; i < CELLS*8; i++) .eval kb.add(picture.getBitmap(i+8*KOA_SKIP))
.var ks = List()
.for (var i = 0; i < CELLS; i++) .eval ks.add(picture.getScreenRam(i+KOA_SKIP))
.var kc = List()
.for (var i = 0; i < CELLS; i++) .eval kc.add(picture.getColorRam(i+KOA_SKIP) & 15)
.var kbr = rle(kb)
.var ksr = rle(ks)
.var kcr = rle(kc)
* = $4400 "Texts of the bonus scenes, Koala colours"
tx12:
    .text "     SHELLS OF 48 SPARKS, THROWN FROM THE POINTS OF A SPHERE. EVERY SPARK IS DRAWN TWICE: IN THE SKY, AND MIRRORED IN THE BAY.   "
    .byte $ff
tx13:
    .text "     A SOLID CUBE IN REAL TIME: ROTATION, PERSPECTIVE, HIDDEN FACES, AND LIGHT IN 49 DITHERED SHADES. THE MIRROR IMAGE IS COPIED UPSIDE DOWN INTO THE WATER.   "
    .byte $ff
koaScreen: .fill ksr.size(), ksr.get(i)
koaColour: .fill kcr.size(), kcr.get(i)
.errorif * > $47f8, "too long for the hole at $4400"
* = bonusEnd "Koala bitmap, packed; menu descriptions"
koaBitmap: .fill kbr.size(), kbr.get(i)
desc:    .for (var n = 0; n < SCENES; n++) Row(descs.get(n))
.errorif * > $7a40, "bonus scenes run into the logo"
