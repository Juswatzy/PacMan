; ============================================================================
;  PAC-MAN: MAZE ESCAPE
;  8086 Assembly (TASM) - VGA mode 13h (320x200x256) - DOSBox
;
;  Build:   tasm /zi pacman.asm
;           tlink /v pacman.obj
;           pacman
;
;  Maze     : a shortened Pac-Man maze, 23 x 24 tiles (6x6 px tiles).
;             Mode 13h has only 200 pixel rows, so a tile is 6x6 pixels
;             (168 x 186 px) instead of 8x8 (which would need 248 rows).
;  Screen   : maze on the left (x=27,y=28), status panel on the right.
;  Dirs     : 0=Right 1=Down 2=Left 3=Up     (reverse = dir XOR 2)
;
;  To pass a level: eat EVERY pellet (. and o), collect the 3 keys (K),
;  then walk into the exit (E) below the ghost house.
; ============================================================================
.MODEL SMALL
.STACK 200h
JUMPS                       ; let TASM auto-extend out-of-range jumps

MAPW    EQU 23
MAPH    EQU 24
MAPSZ   EQU 552
TS      EQU 6               ; tile size in pixels
XOFF    EQU 27              ; maze origin on screen
YOFF    EQU 28
VSEG    EQU 0A000h
GTICK   EQU 3               ; BIOS ticks (55 ms) per game tick
FRZT    EQU 30              ; freeze duration in game ticks (~5 s)
REST    EQU 1               ; music: silent note
MEND    EQU 0FFFFh          ; music: end of tune (loops)
                            ; a 0 divisor ends a ONE-SHOT tune (musIntro) and chains to mnext
; PIT divisors (1193180 / frequency)
N_E4  EQU 7232
N_F4  EQU 6838
N_G4  EQU 6088
N_GS4 EQU 5750
N_A4  EQU 5424
N_AS4 EQU 5120
N_B4  EQU 4830
N_C5  EQU 4562
N_CS5 EQU 4308
N_D5  EQU 4066
N_DS5 EQU 3836
N_E5  EQU 3620
N_F5  EQU 3418
N_G5  EQU 3044
N_GS5 EQU 2872
N_A5  EQU 2712
N_C6  EQU 2280

; ============================================================================
.DATA
; ---- game state -----------------------------------------------------------
score   dw 0
hiscore dw 0
lives   db 3
level   db 1
keys    db 0
pelletsleft dw 0
exitopen db 0
wallcol db 9
px      db 0
py      db 0
pdir    db 0
wdir    db 0
moving  db 0
startx  db 0
starty  db 0
exitx   db 0
exity   db 0
p1x     db 0
p1y     db 0
p2x     db 0
p2y     db 0
nport   db 0
doorx   db 0FFh
doory   db 0
gcount  db 0
gx      db 3 dup(0)
gy      db 3 dup(0)
gdir    db 3 dup(0)
gtype   db 3 dup(0)         ; 0=Red chaser 1=Pink wanderer 2=Blue guardian
gsx     db 3 dup(0)         ; spawn position
gsy     db 3 dup(0)
gcol    db 12,13,9
frozen  db 0
gspeed  db 2
gphase  db 0
lvlspeed db 3,2,2,1         ; ghost move divisor per level (1 = fastest)
lvlwall  db 9,10,13,11      ; wall colour per level
sndcnt  db 0                ; sound-effect length left, in BIOS ticks (music is muted)
musicon db 0
mdur    db 1                ; BIOS ticks left on the current music note
mptr    dw 0
mstart  dw 0
mnext   dw 0                ; tune to chain to when a one-shot tune ends (0 = none)
lasttick dw 0
hudflag db 0
pausereq db 0
quitreq db 0
levdone db 0
seed    dw 1234h
; ---- drawing parameters ---------------------------------------------------
rx      dw 0
ry      dw 0
rw      dw 0
rh      dw 0
rc      db 0
msc     dw 1                ; sprite pixel scale (1 in game, 3 in menu)
sx0     dw 0
sy0     dw 0
; ---- ghost AI scratch -----------------------------------------------------
tx      db 0
ty      db 0
gmode   db 0
curd    db 0
bestd   db 0
bestsc  dw 0
dxt     db 1,0,-1,0
dyt     db 0,1,0,-1
pow10   dw 10000,1000,100,10,1

curmap  db MAPSZ dup(0)

; ---- text -----------------------------------------------------------------
sTitle  db "PAC-MAN: MAZE ESCAPE",0
sBy     db "By: Group ni Janpol",0
sStart  db "ENTER - START GAME",0
sInstr  db "I     - INSTRUCTIONS",0
sQuit   db "ESC   - QUIT",0
sHigh   db "HIGH SCORE ",0
sYour   db "YOUR SCORE ",0
sLevel  db "LEVEL ",0
sPaused db "PAUSED",0
sReady  db "READY!",0
sClear  db "LEVEL CLEAR! +500",0
sWin    db "YOU ESCAPED!",0
sOver   db "GAME  OVER",0
sEnter  db "PRESS ENTER FOR MENU",0
hScore  db "SCORE",0
hHigh   db "HIGH SCORE",0
hLevel  db "LEVEL ",0
hLives  db "LIVES ",0
hKeys   db "KEYS ",0
hOf3    db "/3",0
hBalls  db "BALLS LEFT",0
hFrozen db "FROZEN!",0
hCtl1   db "WASD/ARROWS",0
hCtl2   db "P = PAUSE",0
hCtl3   db "ESC = QUIT",0
lvlnames dw n1,n2,n3,n4
n1      db "THE BEGINNING",0
n2      db "PORTAL PURSUIT",0
n3      db "GHOST LOCKDOWN",0
n4      db "THE FINAL ESCAPE",0

insText db "HOW TO PLAY",0
        db " ",0
        db "EAT ALL THE PELLETS AND COLLECT",0
        db "THE 3 KEYS (K) TO UNLOCK THE EXIT",0
        db "(E) BELOW THE GHOST HOUSE. THEN",0
        db "REACH IT TO CLEAR THE LEVEL.",0
        db " ",0
        db "MOVE: W A S D OR ARROW KEYS",0
        db "P = PAUSE      ESC = QUIT",0
        db " ",0
        db "PELLET +10   FREEZE PELLET +50",0
        db "KEY +100     LEVEL CLEAR +500",0
        db " ",0
        db "RED CHASES  PINK WANDERS",0
        db "BLUE GUARDS THE KEYS AND EXIT",0
        db " ",0
        db "BIG BLUE BALLS FREEZE GHOSTS 5 SEC",0
        db "T = PORTAL     SIDE TUNNELS WRAP",0
        db " ",0
        db "3 LIVES. GHOST CONTACT COSTS 1 LIFE.",0
        db " ",0
        db "PRESS ANY KEY",0
        db 0

; ---- sound sequences: divisor, bios-ticks ... 0 ----------------------------
sndDeath dw 1900,3, 2400,3, 3000,3, 3800,6, 0
sndWin   dw 3000,2, 2600,2, 2200,2, 1800,2, 1500,6, 0

; ---- background music (original tunes, kept in a low, ear-friendly range) ----
; divisor,length(BIOS ticks = 55 ms) ... MEND
musMenu dw N_C5,2,N_E5,2,N_G5,2,N_E5,2
        dw N_A4,2,N_C5,2,N_E5,2,N_C5,2
        dw N_F4,2,N_A4,2,N_C5,2,N_A4,2
        dw N_G4,2,N_B4,2,N_D5,2,N_B4,2
        dw N_E5,2,N_G5,2,N_C6,2,N_G5,2
        dw N_C5,2,N_E5,2,N_A5,2,N_E5,2
        dw N_A4,2,N_C5,2,N_F5,2,N_C5,2
        dw N_B4,2,N_D5,2,N_G5,2,N_D5,2
        dw N_C6,6,REST,2
        dw MEND

; ---- Intro jingle: plays ONCE at the start of every round, then musGame loops --
; Rhythm follows the reference sample: 3 phrases (~1.06 s each = 19.2 BIOS ticks),
; fast 16th/8th-note hops, answer notes in the rests, 3-note runs at the end.
; 1 duration unit = 1 BIOS tick = 54.925 ms.  Divisor = 1193182 / frequency.
; The tune is monophonic (PC speaker): the reference's bass voice is played as short
; 'answer' notes in the melody's rests.  Total 59 ticks = 3.24 s.  Ends with 0.
; ---- Phrase 1 - A minor: rising arpeggio, bass answer in the rests
musIntro dw  2712,2   ; A4    440.0 Hz  (2 ticks = 109.9 ms)
         dw  1810,3   ; E5    659.3 Hz  (3 ticks = 164.8 ms)
         dw  1356,2   ; A5    880.0 Hz  (2 ticks = 109.9 ms)
         dw  1140,3   ; C6   1046.5 Hz  (3 ticks = 164.8 ms)
         dw  1208,1   ; B5    987.8 Hz  (1 tick =  54.9 ms)
         dw  1437,1   ; G#5   830.6 Hz  (1 tick =  54.9 ms)
         dw  5424,2   ; A3    220.0 Hz  (2 ticks = 109.9 ms)
         dw  1810,3   ; E5    659.3 Hz  (3 ticks = 164.8 ms)
         dw  3620,2   ; E4    329.6 Hz  (2 ticks = 109.9 ms)
; ---- Phrase 2 - answer a minor third up (C major), same rhythm
         dw  2280,2   ; C5    523.3 Hz  (2 ticks = 109.9 ms)
         dw  1522,3   ; G5    784.0 Hz  (3 ticks = 164.8 ms)
         dw  1140,2   ; C6   1046.5 Hz  (2 ticks = 109.9 ms)
         dw  1016,3   ; D6   1174.7 Hz  (3 ticks = 164.8 ms)
         dw  1140,1   ; C6   1046.5 Hz  (1 tick =  54.9 ms)
         dw  1356,1   ; A5    880.0 Hz  (1 tick =  54.9 ms)
         dw  4561,2   ; C4    261.6 Hz  (2 ticks = 109.9 ms)
         dw  1522,3   ; G5    784.0 Hz  (3 ticks = 164.8 ms)
         dw  3044,2   ; G4    392.0 Hz  (2 ticks = 109.9 ms)
; ---- Phrase 3 - three 16th-note runs (note,note,note,rest), then cadence
         dw  2712,1   ; A4    440.0 Hz  (1 tick =  54.9 ms)
         dw  2416,1   ; B4    493.9 Hz  (1 tick =  54.9 ms)
         dw  2280,1   ; C5    523.3 Hz  (1 tick =  54.9 ms)
         dw  REST,2   ; rest              (2 ticks = 109.9 ms)
         dw  2032,1   ; D5    587.3 Hz  (1 tick =  54.9 ms)
         dw  1810,1   ; E5    659.3 Hz  (1 tick =  54.9 ms)
         dw  1708,1   ; F5    698.5 Hz  (1 tick =  54.9 ms)
         dw  REST,2   ; rest              (2 ticks = 109.9 ms)
         dw  1810,1   ; E5    659.3 Hz  (1 tick =  54.9 ms)
         dw  1708,1   ; F5    698.5 Hz  (1 tick =  54.9 ms)
         dw  1437,1   ; G#5   830.6 Hz  (1 tick =  54.9 ms)
         dw  REST,1   ; rest              (1 tick =  54.9 ms)
         dw  1356,3   ; A5    880.0 Hz  (3 ticks = 164.8 ms)
         dw  2712,3   ; A4    440.0 Hz  (3 ticks = 164.8 ms)
         dw  REST,1   ; rest              (1 tick =  54.9 ms)
         dw 0                 ; end of one-shot tune: engine chains to musGame

; ---- Retro Pac-Man-style gameplay music ----
musGame dw N_C5,1,N_G5,1,N_E5,1,N_G5,1
        dw N_C5,1,N_G5,1,N_E5,1,REST,1

        dw N_B4,1,N_F5,1,N_D5,1,N_F5,1
        dw N_B4,1,N_F5,1,N_D5,1,REST,1

        dw N_A4,1,N_E5,1,N_C5,1,N_E5,1
        dw N_A4,1,N_E5,1,N_C5,1,REST,1

        dw N_GS4,1,N_E5,1,N_B4,1,N_E5,1
        dw N_GS4,1,N_E5,1,N_B4,1,REST,1

        dw N_C5,1,N_E5,1,N_G5,1,N_A5,1
        dw N_G5,1,N_E5,1,N_D5,1,N_C5,1

        dw N_D5,1,N_F5,1,N_A5,1,N_G5,1
        dw N_F5,1,N_D5,1,N_C5,1,N_B4,1

        dw N_C5,1,N_G5,1,N_C5,1,N_A5,1
        dw N_C5,1,N_G5,1,N_E5,1,N_D5,1
        dw MEND


; ---- 6x6 sprite masks (bit5 = leftmost pixel) ------------------------------
pacmasks LABEL BYTE
pacR db 011110b,111100b,111000b,111000b,111100b,011110b
pacD db 011110b,111111b,111111b,110011b,100001b,000000b
pacL db 011110b,001111b,000111b,000111b,001111b,011110b
pacU db 000000b,100001b,110011b,111111b,111111b,011110b
gmask  db 011110b,111111b,111111b,111111b,111111b,101101b
geyes  db 000000b,010010b,000000b,000000b,000000b,000000b
gpupil db 000000b,000000b,010010b,000000b,000000b,000000b
kmask  db 011100b,010100b,011100b,001000b,001100b,001000b
pmask  db 011110b,100001b,100001b,100001b,100001b,011110b
omask  db 000000b,001100b,011110b,011110b,001100b,000000b
emask  db 111111b,100001b,100001b,100001b,100001b,111111b

; ---- the Pac-Man maze, shortened to 23 x 24 (same 6x6 tiles) ------------------------------------
; # wall  . pellet  o freeze pellet  (space) empty path
; H ghost-house floor (ghosts only)  - ghost-house door (ghosts only)
basemap db "#######################"
        db "#..........#..........#"
        db "#.###.####.#.####.###.#"
        db "#o###.####.#.####.###o#"
        db "#.....................#"
        db "#.###.#.#######.#.###.#"
        db "#.....#....#....#.....#"
        db "#####.#### # ####.#####"
        db "#####.#         #.#####"
        db "#####.# ###-### #.#####"
        db "#####.# #HHHHH# #.#####"
        db "     .  #HHHHH#  .     "
        db "#####.# #HHHHH# #.#####"
        db "#####.# ####### #.#####"
        db "#####.#         #.#####"
        db "#####.# ####### #.#####"
        db "#..........#..........#"
        db "#.###.####.#.####.###.#"
        db "#o..#...... ......#..o#"
        db "###.#.#.#######.#.#.###"
        db "#.....#....#....#.....#"
        db "#.########.#.########.#"
        db "#.....................#"
        db "#######################"

; ---- per-level items: x,y,char ... 0FFh -------------------------------------
; P start  R/W/B ghost (corridor)  w/b ghost inside house  K key  E exit
; T portal pair  .  (turns a freeze pellet into a normal pellet)
itemtab dw items1,items2,items3,items4
items1  db 11,18,'P', 11,8,'R'
        db 10,7,'K', 7,15,'K', 15,12,'K', 11,14,'E', 0FFh
items2  db 11,18,'P', 11,8,'R', 10,11,'w'
        db 10,7,'K', 7,15,'K', 15,12,'K', 11,14,'E'
        db 7,8,'T', 15,15,'T', 0FFh
items3  db 11,18,'P', 11,8,'R', 10,11,'w', 12,11,'b'
        db 10,7,'K', 7,15,'K', 15,12,'K', 11,14,'E'
        db 7,8,'T', 15,15,'T', 0FFh
items4  db 11,18,'P', 11,8,'R', 10,11,'w', 12,11,'b'
        db 10,7,'K', 7,15,'K', 15,12,'K', 11,14,'E'
        db 7,8,'T', 15,15,'T', 1,3,'.', 21,3,'.', 0FFh

; ============================================================================
.CODE
start:
        mov ax,@data
        mov ds,ax
        mov ax,VSEG
        mov es,ax
        cld
        mov ax,0013h            ; VGA mode 13h
        int 10h
        xor ah,ah
        int 1Ah
        mov seed,dx             ; randomize from timer

main_loop:
        mov ax,offset musMenu
        call startmusic
        call menu
        cmp al,1
        je  quit
        call playgame           ; AL = 0 game over, 1 won, 2 quit
        call stopmusic
        push ax
        mov ax,score
        cmp ax,hiscore
        jbe nohi
        mov hiscore,ax
nohi:   pop ax
        cmp al,2
        je  main_loop
        call endscreen
        jmp main_loop

quit:   call nosound
        mov ax,0003h            ; back to text mode
        int 10h
        mov ax,4C00h
        int 21h

; ============================================================================
;  LOW-LEVEL HELPERS
; ============================================================================
cls proc
        push ax
        push cx
        push di
        xor di,di
        mov cx,32000
        xor ax,ax
        rep stosw
        pop di
        pop cx
        pop ax
        ret
cls endp

; fill rectangle: rx,ry,rw,rh,rc
fillrect proc
        push ax
        push bx
        push cx
        push dx
        push di
        mov ax,ry
        mov bx,320
        mul bx
        add ax,rx
        mov di,ax
        mov dx,rh
fr1:    mov cx,rw
        mov al,rc
        rep stosb
        add di,320
        sub di,rw
        dec dx
        jnz fr1
        pop di
        pop dx
        pop cx
        pop bx
        pop ax
        ret
fillrect endp

; draw 6x6 mask at DS:SI, colour rc, origin rx,ry, pixel scale msc
drawmask proc
        push ax
        push bx
        push cx
        push dx
        push si
        mov ax,rx
        mov sx0,ax
        mov ax,ry
        mov sy0,ax
        mov ax,msc
        mov rw,ax
        mov rh,ax
        xor dh,dh
dk_r:   lodsb
        mov bl,al
        mov ax,sx0
        mov rx,ax
        mov cx,6
dk_c:   test bl,20h
        jz  dk_n
        call fillrect
dk_n:   mov ax,msc
        add rx,ax
        shl bl,1
        loop dk_c
        mov ax,msc
        add ry,ax
        inc dh
        cmp dh,6
        jb  dk_r
        mov ax,sx0
        mov rx,ax
        mov ax,sy0
        mov ry,ax
        pop si
        pop dx
        pop cx
        pop bx
        pop ax
        ret
drawmask endp

; ghost body+eyes at rx,ry with colour rc
ghostsprite proc
        push si
        mov si,offset gmask
        call drawmask
        mov rc,15
        mov si,offset geyes
        call drawmask
        mov rc,1
        mov si,offset gpupil
        call drawmask
        pop si
        ret
ghostsprite endp

; ---- text -----------------------------------------------------------------
gotoxy proc                     ; DH=row DL=col
        push ax
        push bx
        mov ah,2
        xor bh,bh
        int 10h
        pop bx
        pop ax
        ret
gotoxy endp

putch proc                      ; AL=char BL=colour
        push ax
        push bx
        mov ah,0Eh
        xor bh,bh
        int 10h
        pop bx
        pop ax
        ret
putch endp

puts proc                       ; DS:SI zero-terminated, BL=colour
        push ax
        push bx
        xor bh,bh
ps_l:   lodsb
        or al,al
        jz ps_d
        mov ah,0Eh
        int 10h
        jmp ps_l
ps_d:   pop bx
        pop ax
        ret
puts endp

printat proc                    ; DH,DL position, SI string, BL colour
        call gotoxy
        call puts
        ret
printat endp

printcenter proc                ; DH row, SI string, BL colour: centred on 40 cols
        push cx
        push dx
        push si
        push di
        mov di,si
        xor cl,cl
pc1:    cmp byte ptr [di],0
        je  pc2
        inc di
        inc cl
        jmp pc1
pc2:    mov dl,40
        sub dl,cl
        shr dl,1
        call gotoxy
        call puts
        pop di
        pop si
        pop dx
        pop cx
        ret
printcenter endp

printnum5 proc                  ; AX = value, BL = colour (5 digits)
        push ax
        push bx
        push cx
        push dx
        push si
        mov si,offset pow10
        mov cx,5
pn1:    xor dx,dx
        div word ptr [si]
        push dx
        add al,'0'
        mov ah,0Eh
        xor bh,bh
        int 10h
        pop ax
        add si,2
        loop pn1
        pop si
        pop dx
        pop cx
        pop bx
        pop ax
        ret
printnum5 endp

; ---- timing / input ---------------------------------------------------------
waitticks proc                  ; CX = BIOS ticks
        push ax
        push bx
        push cx
        push dx
        push di
        mov di,cx
        xor ah,ah
        int 1Ah
        mov bx,dx
wt1:    xor ah,ah
        int 1Ah
        mov ax,dx
        sub ax,bx
        cmp ax,di
        jb wt1
        pop di
        pop dx
        pop cx
        pop bx
        pop ax
        ret
waitticks endp

flushkb proc
        push ax
fk1:    mov ah,1
        int 16h
        jz fk2
        xor ah,ah
        int 16h
        jmp fk1
fk2:    pop ax
        ret
flushkb endp

pollkey proc                    ; drain keyboard buffer, update wdir/flags
        push ax
pk1:    mov ah,1
        int 16h
        jnz pk2
        pop ax
        ret
pk2:    xor ah,ah
        int 16h
        cmp ah,4Dh
        jne pk3
        mov wdir,0
        jmp pk_mv
pk3:    cmp ah,50h
        jne pk4
        mov wdir,1
        jmp pk_mv
pk4:    cmp ah,4Bh
        jne pk5
        mov wdir,2
        jmp pk_mv
pk5:    cmp ah,48h
        jne pk6
        mov wdir,3
        jmp pk_mv
pk6:    cmp al,1Bh
        jne pk7
        mov quitreq,1
        jmp pk1
pk7:    cmp al,'a'
        jb pk8
        cmp al,'z'
        ja pk8
        sub al,20h
pk8:    cmp al,'D'
        jne pk9
        mov wdir,0
        jmp pk_mv
pk9:    cmp al,'S'
        jne pk10
        mov wdir,1
        jmp pk_mv
pk10:   cmp al,'A'
        jne pk11
        mov wdir,2
        jmp pk_mv
pk11:   cmp al,'W'
        jne pk12
        mov wdir,3
        jmp pk_mv
pk12:   cmp al,'P'
        jne pk1
        mov pausereq,1
        jmp pk1
pk_mv:  mov moving,1
        jmp pk1
pollkey endp

waitgame proc                   ; one game tick, polling keys meanwhile
        push ax
        push bx
        push cx
        push dx
        xor ah,ah
        int 1Ah
        mov bx,dx
wg1:    call pollkey
        call musicpoll
        xor ah,ah
        int 1Ah
        mov ax,dx
        sub ax,bx
        cmp ax,GTICK
        jb wg1
        pop dx
        pop cx
        pop bx
        pop ax
        ret
waitgame endp

rand proc                       ; AL = pseudo-random byte (AH=0)
        push dx
        mov ax,seed
        mov dx,25173
        mul dx
        add ax,13849
        mov seed,ax
        mov al,ah
        xor ah,ah
        pop dx
        ret
rand endp

; ---- background music engine ------------------------------------------------
; musictick runs once per BIOS tick (55 ms). A sound effect (sndcnt>0) mutes the
; music until it is over; the music then carries on with its next note.
musictick proc
        push ax
        push bx
        push si
        cmp sndcnt,0
        je  mt_m
        dec sndcnt
        jnz mt_d
        call nosound
        mov mdur,1
        jmp mt_d
mt_m:   cmp musicon,0
        je  mt_d
        dec mdur
        jnz mt_d
        mov si,mptr
mt_f:   lodsw                   ; next divisor
        cmp ax,MEND
        je  mt_lp               ; MEND = loop this tune
        or  ax,ax
        jnz mt_n                ; ordinary note, or REST
        mov si,mnext            ; 0 = one-shot tune finished -> chain
        or  si,si
        jz  mt_lp               ; nothing chained: behave like MEND
        mov mstart,si           ; chained tune becomes the looping tune
        mov mnext,0
        jmp mt_f                ; fetch its first note on this same tick
mt_lp:  mov si,mstart           ; loop the tune
        lodsw
mt_n:   mov bx,ax
        lodsw
        mov mdur,al
        mov mptr,si
        cmp bx,REST
        je  mt_r
        mov ax,bx
        call tone
        jmp mt_d
mt_r:   call nosound
mt_d:   pop si
        pop bx
        pop ax
        ret
musictick endp

musicpoll proc                  ; call as often as possible
        push ax
        push cx
        push dx
        xor ah,ah
        int 1Ah
        cmp dx,lasttick
        je  mpoll_x
        mov lasttick,dx
        call musictick
mpoll_x:pop dx
        pop cx
        pop ax
        ret
musicpoll endp

startmusic proc                 ; AX -> tune (loops until stopmusic)
        mov mstart,ax
        mov mnext,0
        mov mptr,ax
        mov mdur,1
        mov sndcnt,0
        mov musicon,1
        ret
startmusic endp

playintro proc                  ; one-shot intro jingle, then musGame loops
        push ax
        push bx
        push dx
        push si
        mov dh,14               ; "READY!" under the ghost house
        mov dl,9
        mov bl,14
        mov si,offset sReady
        call printat
        call flushkb
        mov ax,offset musIntro
        call startmusic         ; mnext = 0 here
        mov mnext,offset musGame ; when musIntro hits its 0, musGame takes over
pi_w:   call musicpoll          ; the game waits while the jingle plays
        cmp mnext,0             ; engine clears mnext at the hand-over
        jne pi_w
        call flushkb            ; drop keys typed during the jingle
        call redrawscreen       ; erase READY!
        pop si
        pop dx
        pop bx
        pop ax
        ret
playintro endp

stopmusic proc
        push ax
        mov musicon,0
        mov sndcnt,0
        call nosound
        pop ax
        ret
stopmusic endp

waitkey proc                    ; wait for a key (music keeps playing) -> AX
wk1:    call musicpoll
        mov ah,1
        int 16h
        jz  wk1
        xor ah,ah
        int 16h
        ret
waitkey endp

; ---- PC speaker -------------------------------------------------------------
tone proc                       ; AX = PIT divisor
        push ax
        mov al,0B6h
        out 43h,al
        pop ax
        out 42h,al
        mov al,ah
        out 42h,al
        in al,61h
        or al,3
        out 61h,al
        ret
tone endp

nosound proc
        push ax
        in al,61h
        and al,0FCh
        out 61h,al
        pop ax
        ret
nosound endp

playseq proc                    ; SI -> list of (divisor,ticks), 0 ends
        push ax
        push cx
q1:     lodsw
        or ax,ax
        jz q2
        call tone
        lodsw
        mov cx,ax
        call waitticks
        call nosound
        jmp q1
q2:     pop cx
        pop ax
        ret
playseq endp

; ============================================================================
;  MAP ACCESS
; ============================================================================
getcell proc                    ; BL=x BH=y -> AL=char
        push bx
        push cx
        mov al,bh
        mov cl,MAPW
        mul cl
        xor bh,bh
        add bx,ax
        mov al,curmap[bx]
        pop cx
        pop bx
        ret
getcell endp

setcell proc                    ; BL=x BH=y AL=char
        push ax
        push bx
        push cx
        push dx
        mov dl,al
        mov al,bh
        mov cl,MAPW
        mul cl
        xor bh,bh
        add bx,ax
        mov curmap[bx],dl
        pop dx
        pop cx
        pop bx
        pop ax
        ret
setcell endp

stepdir proc                    ; AL=dir, BL,BH = pos -> moved (tunnel wraps in X)
        push ax
        push si
        xor ah,ah
        mov si,ax
        mov al,dxt[si]
        add bl,al
        cmp bl,0FFh
        jne sd1
        mov bl,MAPW-1
sd1:    cmp bl,MAPW
        jb  sd2
        xor bl,bl
sd2:    mov al,dyt[si]
        add bh,al
        pop si
        pop ax
        ret
stepdir endp

tilepix proc                    ; BL=col BH=row -> rx,ry (pixel origin of the tile)
        push ax
        push cx
        mov cl,TS
        mov al,bl
        mul cl
        add ax,XOFF
        mov rx,ax
        mov al,bh
        mul cl
        add ax,YOFF
        mov ry,ax
        pop cx
        pop ax
        ret
tilepix endp

; ============================================================================
;  DRAWING
; ============================================================================
isopen proc                     ; BL,BH -> CF=1 if inside map and not a wall
        cmp bl,MAPW
        jae io_no
        cmp bh,MAPH
        jae io_no
        push ax
        call getcell
        cmp al,'#'
        pop ax                  ; POP keeps the flags from CMP
        je  io_no
        stc
        ret
io_no:  clc
        ret
isopen endp

drawtile proc                   ; BL=col BH=row : redraw one map tile
        push ax
        push bx
        push cx
        push dx
        push si
        call tilepix
        call getcell
        mov ch,al
        mov rw,TS
        mov rh,TS
        mov rc,0
        call fillrect
        cmp ch,'#'
        je  dt_wall
        cmp ch,'.'
        je  dt_pel
        cmp ch,'o'
        je  dt_pow
        cmp ch,'K'
        je  dt_key
        cmp ch,'T'
        je  dt_port
        cmp ch,'E'
        je  dt_exit
        cmp ch,'-'
        je  dt_door
        jmp dt_done
dt_door:add ry,2                ; pink ghost-house door
        mov rw,TS
        mov rh,2
        mov rc,13
        call fillrect
        jmp dt_done
dt_wall:mov al,wallcol          ; 1px outline on sides that face open tiles
        mov rc,al
        dec bh                  ; --- top edge
        call isopen
        inc bh
        jnc dw1
        mov rw,TS
        mov rh,1
        call fillrect
dw1:    inc bh                  ; --- bottom edge
        call isopen
        dec bh
        jnc dw2
        add ry,TS-1
        mov rw,TS
        mov rh,1
        call fillrect
        sub ry,TS-1
dw2:    dec bl                  ; --- left edge
        call isopen
        inc bl
        jnc dw3
        mov rw,1
        mov rh,TS
        call fillrect
dw3:    inc bl                  ; --- right edge
        call isopen
        dec bl
        jnc dw4
        add rx,TS-1
        mov rw,1
        mov rh,TS
        call fillrect
        sub rx,TS-1
dw4:    mov rw,1                ; --- corner dots (diagonal neighbours)
        mov rh,1
        dec bl
        dec bh
        call isopen             ; up-left
        inc bl
        inc bh
        jnc dw5
        call fillrect
dw5:    inc bl
        dec bh
        call isopen             ; up-right
        dec bl
        inc bh
        jnc dw6
        add rx,TS-1
        call fillrect
        sub rx,TS-1
dw6:    dec bl
        inc bh
        call isopen             ; down-left
        inc bl
        dec bh
        jnc dw7
        add ry,TS-1
        call fillrect
        sub ry,TS-1
dw7:    inc bl
        inc bh
        call isopen             ; down-right
        dec bl
        dec bh
        jnc dt_done
        add rx,TS-1
        add ry,TS-1
        call fillrect
        jmp dt_done
dt_pel: add rx,2
        add ry,2
        mov rw,2
        mov rh,2
        mov rc,15
        call fillrect
        jmp dt_done
dt_pow: mov rc,11               ; freeze pellet (big ice-blue ball)
        mov si,offset omask
        call drawmask
        jmp dt_done
dt_key: mov rc,14
        mov si,offset kmask
        call drawmask
        jmp dt_done
dt_port:mov rc,13
        mov si,offset pmask
        call drawmask
        jmp dt_done
dt_exit:mov rc,4
        cmp exitopen,0
        je  dt_e1
        mov rc,10
dt_e1:  mov si,offset emask
        call drawmask
        add rx,2
        add ry,2
        mov rw,2
        mov rh,2
        mov rc,8
        cmp exitopen,0
        je  dt_e2
        mov rc,2
dt_e2:  call fillrect
dt_done:pop si
        pop dx
        pop cx
        pop bx
        pop ax
        ret
drawtile endp

drawmap proc
        push bx
        xor bh,bh
dmp_r:  xor bl,bl
dmp_c:  call drawtile
        inc bl
        cmp bl,MAPW
        jb  dmp_c
        inc bh
        cmp bh,MAPH
        jb  dmp_r
        pop bx
        ret
drawmap endp

drawpac proc
        push ax
        push bx
        push cx
        push si
        mov bl,px
        mov bh,py
        call drawtile           ; clear / redraw base tile
        call tilepix
        mov al,pdir
        mov cl,6
        mul cl
        mov si,offset pacmasks
        add si,ax
        mov rc,14
        call drawmask
        pop si
        pop cx
        pop bx
        pop ax
        ret
drawpac endp

drawghost proc                  ; DI = ghost index
        push ax
        push bx
        push si
        mov bl,gx[di]
        mov bh,gy[di]
        call drawtile
        call tilepix
        mov bl,gtype[di]
        xor bh,bh
        mov al,gcol[bx]
        cmp frozen,0
        je  dg1
        mov al,11               ; frozen = ice blue
dg1:    mov rc,al
        call ghostsprite
        pop si
        pop bx
        pop ax
        ret
drawghost endp

drawghosts proc
        push ax
        push di
        xor di,di
dgs1:   mov ax,di
        cmp al,gcount
        jae dgs2
        call drawghost
        inc di
        jmp dgs1
dgs2:   pop di
        pop ax
        ret
drawghosts endp

drawhud proc                    ; status panel on the right (text cols 24..39)
        push ax
        push bx
        push cx
        push dx
        push si
        mov rx,192
        mov ry,0
        mov rw,128
        mov rh,200
        mov rc,0
        call fillrect
        mov dl,24
        mov dh,1
        mov bl,14
        mov si,offset hScore
        call printat
        inc dh
        call gotoxy
        mov bl,15
        mov ax,score
        call printnum5
        mov dh,4
        mov bl,14
        mov si,offset hHigh
        call printat
        inc dh
        call gotoxy
        mov bl,15
        mov ax,hiscore
        cmp ax,score
        jae hd1
        mov ax,score
hd1:    call printnum5
        mov dh,7
        mov bl,11
        mov si,offset hLevel
        call printat
        mov al,level
        add al,'0'
        call putch
        mov dh,9
        mov bl,12
        mov si,offset hLives
        call printat
        mov al,lives
        add al,'0'
        call putch
        mov dh,11
        mov bl,14
        mov si,offset hKeys
        call printat
        mov al,keys
        add al,'0'
        call putch
        mov si,offset hOf3
        call puts
        mov dh,13
        mov bl,15
        mov si,offset hBalls
        call printat
        inc dh
        call gotoxy
        mov ax,pelletsleft
        call printnum5
        cmp frozen,0
        je  hd2
        mov dh,17
        mov bl,11
        mov si,offset hFrozen
        call printat
hd2:    mov dh,21
        mov bl,7
        mov si,offset hCtl1
        call printat
        inc dh
        mov si,offset hCtl2
        call printat
        inc dh
        mov si,offset hCtl3
        call printat
        pop si
        pop dx
        pop cx
        pop bx
        pop ax
        ret
drawhud endp

redrawscreen proc
        call cls
        call drawmap
        call drawhud
        call drawpac
        call drawghosts
        ret
redrawscreen endp

; ============================================================================
;  LEVEL LOADING
; ============================================================================
loadlevel proc
        push ax
        push bx
        push cx
        push dx
        push si
        ; copy the base maze
        xor bx,bx
        mov cx,MAPSZ
ll1:    mov al,basemap[bx]
        mov curmap[bx],al
        inc bx
        loop ll1
        ; apply this level's items
        mov al,level
        dec al
        xor ah,ah
        shl ax,1
        mov bx,offset itemtab
        add bx,ax
        mov si,[bx]
ll_i:   lodsb
        cmp al,0FFh
        je  ll_i2
        mov bl,al
        lodsb
        mov bh,al
        lodsb
        call setcell
        jmp ll_i
ll_i2:  mov gcount,0
        mov nport,0
        mov keys,0
        mov frozen,0
        mov levdone,0
        mov exitopen,0
        mov doorx,0FFh
        mov pelletsleft,0
        ; scan the maze
        xor bx,bx
        xor dh,dh
ll_r:   xor dl,dl
ll_c:   mov al,curmap[bx]
        cmp al,'.'
        je  ll_pel
        cmp al,'o'
        je  ll_pel
        cmp al,'P'
        jne ll3
        mov startx,dl
        mov starty,dh
        mov curmap[bx],' '
        jmp ll9
ll3:    cmp al,'E'
        jne ll4
        mov exitx,dl
        mov exity,dh
        jmp ll9
ll4:    cmp al,'T'
        jne ll5
        cmp nport,0
        jne ll4b
        mov p1x,dl
        mov p1y,dh
        jmp ll4c
ll4b:   mov p2x,dl
        mov p2y,dh
ll4c:   inc nport
        jmp ll9
ll5:    cmp al,'-'
        jne ll5b
        cmp doorx,0FFh
        jne ll9
        mov doorx,dl
        mov doory,dh
        jmp ll9
ll5b:   mov ch,' '
        cmp al,'a'
        jb  ll5c
        sub al,20h              ; lower-case = spawn inside the ghost house
        mov ch,'H'
ll5c:   cmp al,'R'
        jne ll6
        mov ah,0
        jmp ll8
ll6:    cmp al,'W'
        jne ll7
        mov ah,1
        jmp ll8
ll7:    cmp al,'B'
        jne ll9
        mov ah,2
ll8:    push bx
        mov bl,gcount
        xor bh,bh
        mov gsx[bx],dl
        mov gsy[bx],dh
        mov gtype[bx],ah
        pop bx
        inc gcount
        mov curmap[bx],ch
        jmp ll9
ll_pel: inc pelletsleft
ll9:    inc bx
        inc dl
        cmp dl,MAPW
        jb  ll_c
        inc dh
        cmp dh,MAPH
        jb  ll_r
        ; per-level settings
        mov al,level
        dec al
        xor ah,ah
        mov bx,ax
        mov al,lvlspeed[bx]
        mov gspeed,al
        mov al,lvlwall[bx]
        mov wallcol,al
        mov gphase,0
        call resetpos
        pop si
        pop dx
        pop cx
        pop bx
        pop ax
        ret
loadlevel endp

resetpos proc
        push ax
        push bx
        mov al,startx
        mov px,al
        mov al,starty
        mov py,al
        mov pdir,0
        mov wdir,0
        mov moving,0
        xor bx,bx
rp1:    cmp bl,gcount
        jae rp2
        mov al,gsx[bx]
        mov gx[bx],al
        mov al,gsy[bx]
        mov gy[bx],al
        mov gdir[bx],0
        inc bl
        jmp rp1
rp2:    pop bx
        pop ax
        ret
resetpos endp

; ============================================================================
;  PAC-MAN LOGIC
; ============================================================================
pacpass proc                    ; BL,BH -> CF=1 if blocked
        push ax
        call getcell
        cmp al,'#'
        je  pp_b
        cmp al,'-'
        je  pp_b
        cmp al,'H'
        je  pp_b
        cmp al,'E'
        jne pp_ok
        cmp exitopen,0
        je  pp_b
pp_ok:  pop ax
        clc
        ret
pp_b:   pop ax
        stc
        ret
pacpass endp

updexit proc                    ; unlock the exit once all pellets and keys are taken
        push ax
        push bx
        cmp exitopen,0
        jne ue_d
        cmp keys,3
        jb  ue_d
        cmp pelletsleft,0
        jne ue_d
        mov exitopen,1
        mov bl,exitx
        mov bh,exity
        call drawtile
        mov ax,2000
        call tone
        mov sndcnt,12
ue_d:   pop bx
        pop ax
        ret
updexit endp

movepac proc
        push ax
        push bx
        cmp moving,0
        je  mp_end
        mov al,wdir
        mov bl,px
        mov bh,py
        call stepdir
        call pacpass
        jc  mp_t2
        mov al,wdir
        mov pdir,al
        jmp mp_go
mp_t2:  mov al,pdir
        mov bl,px
        mov bh,py
        call stepdir
        call pacpass
        jc  mp_end
mp_go:  push bx
        mov bl,px
        mov bh,py
        call drawtile           ; erase old position
        pop bx
        mov px,bl
        mov py,bh
        call getcell
        cmp al,'.'
        jne mp_c0
        add score,10
        dec pelletsleft
        mov al,' '
        call setcell            ; (no sound for normal pellets)
        mov hudflag,1
        call updexit
        jmp mp_end
mp_c0:  cmp al,'o'
        jne mp_c1
        add score,50
        dec pelletsleft
        mov frozen,FRZT
        mov al,' '
        call setcell
        mov ax,3400
        call tone
        mov sndcnt,9
        mov hudflag,1
        call updexit
        jmp mp_end
mp_c1:  cmp al,'K'
        jne mp_c3
        add score,100
        inc keys
        mov al,' '
        call setcell
        mov ax,2400
        call tone
        mov sndcnt,6
        mov hudflag,1
        call updexit
        jmp mp_end
mp_c3:  cmp al,'T'
        jne mp_c4
        call drawtile           ; restore portal graphic
        mov al,px
        cmp al,p1x
        jne mp_tb
        mov al,py
        cmp al,p1y
        jne mp_tb
        mov al,p2x
        mov px,al
        mov al,p2y
        mov py,al
        jmp mp_ts
mp_tb:  mov al,p1x
        mov px,al
        mov al,p1y
        mov py,al
mp_ts:  mov ax,2600
        call tone
        mov sndcnt,6
        jmp mp_end
mp_c4:  cmp al,'E'
        jne mp_end
        mov levdone,1
mp_end: pop bx
        pop ax
        ret
movepac endp

checkhit proc                   ; CF=1 if pac touches an active ghost
        push ax
        push bx
        cmp frozen,0
        jne ch_no
        xor bx,bx
ch1:    cmp bl,gcount
        jae ch_no
        mov al,gx[bx]
        cmp al,px
        jne ch2
        mov al,gy[bx]
        cmp al,py
        je  ch_yes
ch2:    inc bl
        jmp ch1
ch_yes: pop bx
        pop ax
        stc
        ret
ch_no:  pop bx
        pop ax
        clc
        ret
checkhit endp

; ============================================================================
;  GHOST AI
; ============================================================================
absdiff proc                    ; AL = |AL - BL|
        sub al,bl
        jns ad1
        neg al
ad1:    ret
absdiff endp

manh proc                       ; (CL,CH) to (BL,BH) -> AX = Manhattan distance
        push dx
        mov al,cl
        call absdiff
        mov dl,al
        mov al,ch
        push bx
        mov bl,bh
        call absdiff
        pop bx
        add al,dl
        xor ah,ah
        pop dx
        ret
manh endp

ghostcand proc                  ; SI=ghost, curd=dir -> BL,BH new pos, CF=1 blocked
        push ax
        push dx
        mov bl,gx[si]
        mov bh,gy[si]
        call getcell
        mov dl,al               ; DL = current tile
        mov al,curd
        call stepdir
        call getcell            ; AL = target tile
        cmp al,'#'
        je  gc_b
        cmp al,'H'
        je  gc_h
        cmp al,'-'
        jne gc_ok
gc_h:   cmp dl,'H'              ; house tiles only enterable from inside
        je  gc_ok
        cmp dl,'-'
        jne gc_b
gc_ok:  pop dx
        pop ax
        clc
        ret
gc_b:   pop dx
        pop ax
        stc
        ret
ghostcand endp

moveghost proc                  ; SI = ghost index
        push ax
        push bx
        push cx
        push dx
        push si
        mov bl,gx[si]
        mov bh,gy[si]
        call getcell
        cmp al,'H'
        je  mg_house
        cmp al,'-'
        jne mg_norm
mg_house:                       ; inside the house: head for the tile above the door
        mov al,doorx
        mov tx,al
        mov al,doory
        dec al
        mov ty,al
        mov gmode,0
        jmp mg_go
mg_norm:mov al,gtype[si]
        mov gmode,al
        mov al,px
        mov tx,al
        mov al,py
        mov ty,al
        cmp gmode,2
        jne mg_go
        ; Blue guardian: chase if pac close, else guard the exit, else wander
        mov cl,gx[si]
        mov ch,gy[si]
        mov bl,px
        mov bh,py
        call manh
        cmp ax,5
        jbe mg_chase
        mov bl,exitx
        mov bh,exity
        call manh
        cmp ax,4
        jbe mg_rand
        mov al,exitx
        mov tx,al
        mov al,exity
        mov ty,al
mg_chase:
        mov gmode,0
        jmp mg_go
mg_rand:mov gmode,1
mg_go:  mov bestd,0FFh
        mov bestsc,0FFFFh
        mov curd,0
mg_l:   mov al,gdir[si]
        xor al,2
        cmp al,curd
        je  mg_next             ; no instant reversing
        call ghostcand
        jc  mg_next
        cmp gmode,1
        je  mg_rnd
        mov cl,bl
        mov ch,bh
        mov bl,tx
        mov bh,ty
        call manh
        jmp mg_sc
mg_rnd: call rand
mg_sc:  cmp ax,bestsc
        jae mg_next
        mov bestsc,ax
        mov al,curd
        mov bestd,al
mg_next:inc curd
        cmp curd,4
        jb  mg_l
        cmp bestd,0FFh
        jne mg_apply
        mov al,gdir[si]         ; dead end: allow reverse
        xor al,2
        mov curd,al
        call ghostcand
        jc  mg_end
        mov al,curd
        mov bestd,al
mg_apply:
        mov al,bestd
        mov gdir[si],al
        mov bl,gx[si]
        mov bh,gy[si]
        call stepdir
        mov gx[si],bl
        mov gy[si],bh
mg_end: pop si
        pop dx
        pop cx
        pop bx
        pop ax
        ret
moveghost endp

; ============================================================================
;  GAME FLOW
; ============================================================================
onhit proc                      ; CF=1 -> game over
        dec lives
        mov hudflag,0
        mov sndcnt,0
        call nosound
        mov si,offset sndDeath
        call playseq
        mov mdur,1
        cmp lives,0
        jne oh1
        stc
        ret
oh1:    call resetpos
        mov frozen,0
        call flushkb
        call redrawscreen
        clc
        ret
onhit endp

dopause proc
        mov musicon,0
        mov sndcnt,0
        call nosound
        mov dh,14
        mov dl,9
        mov bl,15
        mov si,offset sPaused
        call printat
dp1:    xor ah,ah
        int 16h
        cmp al,'p'
        je  dp2
        cmp al,'P'
        je  dp2
        cmp al,1Bh
        jne dp1
        mov quitreq,1
dp2:    mov musicon,1
        mov mdur,1
        call redrawscreen
        ret
dopause endp

runlevel proc                   ; AL = 0 died, 1 level complete, 2 quit
        mov levdone,0
        mov gphase,0
        mov quitreq,0
        mov pausereq,0
        mov hudflag,0
        call flushkb
rl_loop:call waitgame
        cmp quitreq,0
        je  rl1
        mov al,2
        ret
rl1:    cmp pausereq,0
        je  rl2
        mov pausereq,0
        call dopause
        cmp quitreq,0
        je  rl2
        mov al,2
        ret
rl2:
rl3:    cmp frozen,0
        je  rl4
        dec frozen
        jnz rl4
        mov hudflag,1           ; freeze just ran out
rl4:    call movepac
        cmp levdone,0
        je  rl5
        call nosound
        mov al,1
        ret
rl5:    call checkhit
        jnc rl6
        call onhit
        jc  rl_dead
        jmp rl_loop
rl6:    cmp frozen,0
        jne rl_draw
        inc gphase
        mov al,gphase
        cmp al,gspeed
        jb  rl_draw
        mov gphase,0
        xor si,si
rl7:    mov ax,si
        cmp al,gcount
        jae rl8
        mov bl,gx[si]
        mov bh,gy[si]
        call drawtile
        call moveghost
        inc si
        jmp rl7
rl8:    call checkhit
        jnc rl_draw
        call onhit
        jc  rl_dead
        jmp rl_loop
rl_draw:call drawpac
        call drawghosts
        cmp hudflag,0
        je  rl_loop
        mov hudflag,0
        call drawhud
        jmp rl_loop
rl_dead:xor al,al
        ret
runlevel endp

levelintro proc
        call cls
        mov dh,9
        mov dl,16
        mov bl,14
        mov si,offset sLevel
        call printat
        mov al,level
        add al,'0'
        call putch
        mov al,level
        dec al
        xor ah,ah
        shl ax,1
        mov bx,offset lvlnames
        add bx,ax
        mov si,[bx]
        mov dh,12
        mov bl,11
        call printcenter
        mov cx,30
        call waitticks
        call flushkb
        ret
levelintro endp

playgame proc                   ; AL = 0 game over, 1 won, 2 quit
        mov msc,1
        mov score,0
        mov lives,3
        mov level,1
pg1:    call levelintro
        call loadlevel
        call redrawscreen
        call playintro          ; every round: intro once, then musGame loops
        call runlevel
        cmp al,1
        je  pg2
        ret
pg2:    call stopmusic
        add score,500
        call drawhud
        mov dh,15
        mov dl,4
        mov bl,10
        mov si,offset sClear
        call printat
        mov si,offset sndWin
        call playseq
        mov cx,15
        call waitticks
        inc level
        cmp level,5
        jb  pg1
        mov al,1
        ret
playgame endp

; ============================================================================
;  SCREENS
; ============================================================================
menu proc                       ; AL = 0 start, 1 quit
        call cls
        mov dh,2
        mov bl,14
        mov si,offset sTitle
        call printcenter
        mov dh,4
        mov bl,7
        mov si,offset sBy
        call printcenter
        mov msc,3               ; big sprites, centred as a row
        mov ry,56
        mov rx,109
        mov rc,14
        mov si,offset pacR
        call drawmask
        mov rx,137
        mov rc,12
        call ghostsprite
        mov rx,165
        mov rc,13
        call ghostsprite
        mov rx,193
        mov rc,9
        call ghostsprite
        mov msc,1
        mov bl,15
        mov dh,12
        mov dl,10
        mov si,offset sStart
        call printat
        mov dh,14
        mov si,offset sInstr
        call printat
        mov dh,16
        mov si,offset sQuit
        call printat
        mov dh,20
        mov dl,12
        mov bl,11
        mov si,offset sHigh
        call printat
        mov ax,hiscore
        call printnum5
mn_k:   call waitkey
        cmp al,13
        je  mn_go
        cmp al,1Bh
        je  mn_q
        cmp al,'i'
        je  mn_i
        cmp al,'I'
        je  mn_i
        jmp mn_k
mn_i:   call instructions
        jmp menu
mn_go:  xor al,al
        ret
mn_q:   mov al,1
        ret
menu endp

instructions proc
        call cls
        mov dh,1
        mov dl,2
        mov bl,15
        mov si,offset insText
in1:    cmp byte ptr [si],0
        je  in2
        call printat
        inc dh
        jmp in1
in2:    call waitkey
        ret
instructions endp

endscreen proc                  ; AL = 1 win, 0 lose  (all lines centred)
        push ax
        call cls
        pop ax
        mov dh,6
        cmp al,1
        jne es_lose
        mov bl,10
        mov si,offset sWin
        call printcenter
        jmp es_sc
es_lose:mov bl,12
        mov si,offset sOver
        call printcenter
es_sc:  mov dh,9                ; "YOUR SCORE " + 5 digits = 16 chars -> col 12
        mov dl,12
        mov bl,15
        mov si,offset sYour
        call printat
        mov ax,score
        call printnum5
        mov dh,11               ; "HIGH SCORE " + 5 digits = 16 chars -> col 12
        mov dl,12
        mov bl,11
        mov si,offset sHigh
        call printat
        mov ax,hiscore
        call printnum5
        mov dh,15
        mov bl,14
        mov si,offset sEnter
        call printcenter
es_k:   xor ah,ah
        int 16h
        cmp al,13
        je  es_d
        cmp al,1Bh
        jne es_k
es_d:   ret
endscreen endp

end start
