; Sandcastle RPG Maker - MEGA65 Ultima 6 player: overlay 7 - missiles and harm (the IIgs's cmds2.s XtFire, floor.s ShotLine
; HarmWho TrapWhoAt, missile.s Fly, ailments.s Hurt, combat.s TellWound Dies). b935: EXT 60 FIRE - the missile flies from who
; (or this object) toward a square, the first one in its 3-square band hurt; a tile that Blocks Missiles or something solid
; stops it. Death: a character dead and off the map, its history (Killed), its own By Death event; the Avatar: press a key.
; (Blood, bodies, getting back up, withstanding death, experience: with combat's port.)
W_BARELY = 28
W_KILLED = 32
H_KILLED = 11
        jmp xtfire              ; +0 EXT 60
        jmp hurt                ; +3 WP takes A hit points (told; it can kill)
        jmp strike              ; +6 ATKP strikes DEFP (the core's pointers): told, the die, the damage, the wound, death
        jmp mendrun             ; +9 every half minute: the knocked out may mend a point (bodies.s MendRun)
        jmp shootfrom           ; +12 a shot from SHX, SHY a step SHDX, SHDY at a time, SHK steps (SHSPR flies; SHMIN..SHMAX)
        jmp upcheck             ; +15 WP back on its feet (Heal Fully - b1046)
        jmp avdies              ; +18 the Avatar (WP) has died: lying in his Body look, the death music (b1073)
        jmp bodylook            ; +21 WP lies in its Body look (asleep - overlay 20, b1109)
        jmp standlook           ; +24 WP's own look again (awake - overlay 20, b1109)

; (issues.odt 2026-12-25: killed by the cannon he stood there - the IIgs's combat.s: AvDown, his body look, DeathMus)
avdies: lda #1
        sta AVDOWN
        lda #M_BODIES           ; the bodies part's first word: the Avatar's Body sprite ($FFFF none)
        jsr part
        ldz #1
        lda [P32],z
        tax
        dez
        lda [P32],z
        cpx #$ff
        bne .b
        cmp #$ff
        beq .m
.b:     sta AVBODYS             ; (the core draws it while he is down - avlook)
        stx AVBODYS+1
.m:     lda #<(OV+12)           ; the death music (overlay 55)
        sta OVTGT
        lda #>(OV+12)
        sta OVTGT+1
        lda #55
        jmp ovcall

shootfrom:
        lda SHSPR
        sta MSPR
        lda SHSPR+1
        sta MSPR+1
        lda SHMIN
        sta FZMIN
        lda SHMAX
        sta FZMAX
        lda SHX
        sta FX0
        sta FZEX
        lda SHY
        sta FY0
        sta FZEY
        lda SHDX
        sta FZDX
        lda SHDY
        sta FZDY
        lda SHK
        sta FZK
        jsr shotline
        lda #0
        rol a
        sta FMHIT
        lda MSPR+1
        cmp #$ff
        beq .nf
        jsr fly
.nf:    lda FMHIT
        beq .o
        jsr harmwho
.o:     jmp drawview

; EXT 60 FIRE sprite min max xvar yvar who range from aim (20 bytes)
xtfire: ldz #2
        jsr tword
        sta MSPR
        stx MSPR+1
        ldz #4
        lda [TALKW],z
        sta FZMIN
        ldz #6
        lda [TALKW],z
        sta FZMAX
        ldz #8                  ; the target square: two variables
        jsr tword
        sta T3
        stx T4
        jsr getvar
        lda EXA
        sta FMTOX
        ldz #10
        jsr tword
        sta T3
        stx T4
        jsr getvar
        lda EXA
        sta FMTOY
        ldz #12                 ; who (map, place at 12..15)
        jsr tword
        sta JMAP
        stx JMAP+1
        ldz #14
        jsr tword
        sta JIDX
        stx JIDX+1
        ldz #16
        lda [TALKW],z
        sta FZK                 ; range
        ldz #18
        lda [TALKW],z
        sta FMFROM
        ldz #19
        lda [TALKW],z
        sta FMAIM
        lda FMFROM              ; from this object
        beq .who
        lda SELFREC+2
        ora SELFREC+3
        bne .self
        jmp .done
.self:  ldx #3
.sc:    lda SELFREC,x
        sta FP32,x
        dex
        bpl .sc
        ldz #0
        lda [FP32],z
        sta FX0
        ldz #2
        lda [FP32],z
        sta FY0
        bra .start
.who:   jsr whorec
        bcc .from
        jsr avwp                ; no one there: from the Avatar
.from:  jsr wpisav
        bcc .wc
        lda PX
        sta FX0
        lda PY
        sta FY0
        bra .start
.wc:    ldz #0
        lda [WP],z
        sta FX0
        ldz #2
        lda [WP],z
        sta FY0
.start: lda FX0                 ; the way: from the start, or from the party (aim 1)
        ldx FY0
        ldy FMAIM
        beq .base
        lda PX
        ldx PY
.base:  sta T3
        stx T4
        lda FMTOX
        sec
        sbc T3
        jsr sign
        sta FZDX
        lda FMTOY
        sec
        sbc T4
        jsr sign
        sta FZDY
        ora FZDX
        bne .go
        jmp .done
.go:    lda FX0
        sta FZEX
        lda FY0
        sta FZEY
        jsr shotline            ; FZWHO, FZEX, FZEY
        lda #0
        rol a
        sta FMHIT
        jsr fly                 ; FX0, FY0 -> FZEX, FZEY
        lda FMHIT
        beq .done
        jsr harmwho
.done:  jsr drawview
        lda #20
        jsr tpcadd
        jmp runtalk

; A = a difference: -1, 0 or 1
sign:   cmp #0
        beq .z
        bmi .m
        lda #1
        rts
.m:     lda #$ff
.z:     rts
; WP = the Avatar's record
avwp:   lda #<AVREC
        sta WP
        lda #>AVREC
        sta WP+1
        lda #0
        sta WP+2
        sta WP+3
        lda PX
        sta AVREC
        lda PY
        sta AVREC+2
        rts

; from FZEX, FZEY a step FZDX, FZDY at a time, FZK steps: carry set and FZWHO (WP-like, 4 bytes) = the first one in its
; 3-square band; FZEX, FZEY where the shot ends
shotline:
.l:     lda FZK
        bne .step
        jmp .stop
.step:  dec FZK
        clc
        lda FZEX
        adc FZDX
        sta FZNX
        clc
        lda FZEY
        adc FZDY
        sta FZNY
        lda FZNX                ; who stands there - or on either side (a 3-square band, as Windows' line of fire)
        sta FZWX
        lda FZNY
        sta FZWY
        jsr whoat
        lbcs .gotw
        clc
        lda FZNX
        adc FZDY
        sta FZWX
        clc
        lda FZNY
        adc FZDX
        sta FZWY
        jsr whoat
        lbcs .gotw
        sec
        lda FZNX
        sbc FZDY
        sta FZWX
        sec
        lda FZNY
        sbc FZDX
        sta FZWY
        jsr whoat
        lbcs .gotw
        lda FZNX                ; something solid: it stops before it
        sta NX
        lda FZNY
        sta NY
        jsr solidat
        bcs .stop
        lda FZNX                ; off the map, or a tile that Blocks Missiles (flag 4)
        sta MX
        lda #0
        sta MX+1
        sta MY+1
        lda FZNY
        sta MY
        lda MAPW+1              ; (16-bit sizes: 256 has a 0 low byte)
        bne .wok
        lda MX
        cmp MAPW
        bcs .stop
.wok:   lda MAPH+1
        bne .hok
        lda MY
        cmp MAPH
        bcs .stop
.hok:
        jsr cellat              ; X low, A high: the tile
        and #$1f
        sta T4
        stx T3
        clc
        lda TFLAGS
        adc T3
        sta FP32
        lda TFLAGS+1
        adc T4
        sta FP32+1
        lda TFLAGS+2
        adc #0
        sta FP32+2
        lda TFLAGS+3
        adc #0
        sta FP32+3
        ldz #0
        lda [FP32],z
        and #4
        bne .stop
        lda FZNX
        sta FZEX
        lda FZNY
        sta FZEY
        jmp .l
.stop:  clc
        rts
.gotw:  lda FZWX
        sta FZEX
        lda FZWY
        sta FZEY
        sec
        rts

; carry set and FZWHO = whoever stands at FZWX, FZWY (the Avatar, a character not dead)
whoat:  lda FZWX
        cmp PX
        bne .c
        lda FZWY
        cmp PY
        bne .c
        jsr avwp
        bra .got
.c:     ldx #3
.p:     lda CHRS,x
        sta WP,x
        dex
        bpl .p
        lda CHRN
        sta CNT3
        lda CHRN+1
        sta CNT3+1
.l:     lda CNT3
        ora CNT3+1
        beq .no
        ldz #6
        lda [WP],z
        and #4+8
        bne .n
        ldz #0
        lda [WP],z
        cmp FZWX
        bne .n
        ldz #2
        lda [WP],z
        cmp FZWY
        beq .got
.n:     clc
        lda WP
        adc #64
        sta WP
        bcc .c2
        inc WP+1
        bne .c2
        inc WP+2
.c2:    lda CNT3
        bne .d
        dec CNT3+1
.d:     dec CNT3
        bra .l
.no:    clc
        rts
.got:   ldx #3
.g:     lda WP,x
        sta FZWHO,x
        dex
        bpl .g
        sec
        rts

; the missile (MSPR) flies from FX0, FY0 to FZEX, FZEY a square at a time: the view drawn, it over it
fly:    lda FX0
        sta FLX
        lda FY0
        sta FLY
.l:     lda FZEX                ; a step toward the target
        sec
        sbc FLX
        jsr sign
        clc
        adc FLX
        sta FLX
        lda FZEY
        sec
        sbc FLY
        jsr sign
        clc
        adc FLY
        sta FLY
        lda FLX                 ; there: done
        cmp FZEX
        bne .draw
        lda FLY
        cmp FZEY
        beq .end
.draw:  jsr drawview
        lda FLX
        sta MX
        lda #0
        sta MX+1
        sta MY+1
        lda FLY
        sta MY
        jsr inview
        bcc .w0
        lda MSPR
        sta SPR
        lda MSPR+1
        sta SPR+1
        jsr drawspr
.w0:    ldx #0                  ; a moment (about 3 ticks)
        ldy #0
        lda #2
        sta T5
.w:     dex
        bne .w
        dey
        bne .w
        dec T5
        bne .w
        bra .l
.end:   jmp drawview

; FZWHO takes FZMIN..FZMAX (told as a wound; it can kill)
harmwho:
        lda FZMAX
        beq .o
        cmp FZMIN
        bcs .k
        lda FZMIN
        sta FZMAX
.k:     lda FZMIN
        sta EXA
        lda #0
        sta EXA+1
        sta EXC+1
        lda FZMAX
        sta EXC
        jsr rand1
        lda EXA
        beq .o
        pha
        ldx #3
.c:     lda FZWHO,x
        sta WP,x
        dex
        bpl .c
        pla
        jmp hurt
.o:     rts

; WP takes A hit points: told as a wound ("{0} was ... hurt"); at 0 it dies (ailments.s Hurt)
hurt:   sta EAMT
        jsr defname             ; FMTNAME = its name
        jsr newline
        lda EAMT
        jsr hpafter
        bcc .alive
        jsr dies
.alive: lda MODE
        cmp #7
        beq .o
        jmp promptline
.o:     rts
; every half minute: the knocked out (the Avatar, this map's characters, the members) - 1 in 6 a point back; 1 or more: up
mendrun:
        lda AVDOWN
        beq .chars
        lda #<AVREC
        sta WP
        lda #>AVREC
        sta WP+1
        lda #0
        sta WP+2
        sta WP+3
        jsr mend1
.chars: ldx #3
.p:     lda CHRS,x
        sta WP,x
        dex
        bpl .p
        lda CHRN
        sta MN
        lda CHRN+1
        sta MN+1
.l:     lda MN
        ora MN+1
        beq .mem
        ldz #6
        lda [WP],z
        and #4+32
        cmp #32
        bne .n
        jsr mend1
.n:     clc
        lda WP
        adc #64
        sta WP
        bcc .c
        inc WP+1
        bne .c
        inc WP+2
.c:     lda MN
        bne .c2
        dec MN+1
.c2:    dec MN
        bra .l
.mem:   ldx #3
.mp:    lda PARTYP,x
        sta WP,x
        dex
        bpl .mp
        lda PARTYN
        sta MN
.m:     lda MN
        beq .d
        ldz #6
        lda [WP],z
        and #4+32
        cmp #32
        bne .mn
        jsr mend1
.mn:    clc
        lda WP
        adc #64
        sta WP
        bcc .m2
        inc WP+1
.m2:    dec MN
        bra .m
.d:     lda MODE
        bne .o
        jmp drawview
.o:     rts
mend1:  ldz #C_HP+1
        lda [WP],z
        bmi .roll
        dez
        ora [WP],z
        bne upcheck
.roll:  lda #0
        ldx #5
        jsr roll
        cmp #0
        bne .o
        ldz #C_HP
        lda [WP],z
        clc
        adc #1
        sta [WP],z
        inz
        lda [WP],z
        adc #0
        sta [WP],z
        bmi .o
        dez
        ora [WP],z
        bne upcheck
.o:     rts
; WP with 1 hit point or more: back on its feet
upcheck:
        jsr wpisav
        bcc .c
        lda #0
        sta AVDOWN
        rts
.c:     ldz #6
        lda [WP],z
        and #$ff-32
        sta [WP],z
        jmp standlook           ; its own look again
MN:     .word 0
; WP knocked out: its look (+4) kept and set to its Body sprite (GAME.DAT's bodies by its name), facing 0 - 16 at most
bodylook:
        lda #M_BODIES
        jsr part
        ldz #4
        lda [P32],z
        sta BN
        clc
        lda P32
        adc #6
        sta P32
        bcc .l
        inc P32+1
        bne .l
        inc P32+2
.l:     lda BN
        beq .o
        ldz #0
        lda [P32],z
        ldz #C_NAME
        cmp [WP],z
        bne .n
        ldz #1
        lda [P32],z
        ldz #C_NAME+1
        cmp [WP],z
        beq .f
.n:     clc
        lda P32
        adc #6
        sta P32
        bcc .c
        inc P32+1
        bne .c
        inc P32+2
.c:     dec BN
        bra .l
.o:     rts
.f:     ldz #3                  ; its Body sprite ($FFFF none)
        lda [P32],z
        cmp #$ff
        beq .o
        ldx #0                  ; a free place in KOTAB (6 bytes: the record's place 4, its own look 2)
.k:     cpx #16*6
        bcs .o
        lda KOTAB+3,x
        beq .put
        txa
        clc
        adc #6
        tax
        bra .k
.put:   ldy #0
.cp:    lda WP,y
        sta KOTAB,x
        inx
        iny
        cpy #4
        bne .cp
        lda #$80                ; (in use: its fourth byte - a place's own is always 0)
        sta KOTAB-1,x
        ldz #4
        lda [WP],z
        sta KOTAB,x
        inz
        lda [WP],z
        sta KOTAB+1,x
        ldz #2
        lda [P32],z
        ldz #4
        sta [WP],z
        ldz #3
        lda [P32],z
        ldz #5
        sta [WP],z
        ldz #8
        lda #0
        sta [WP],z
        rts
; WP up again: its own look back (KOTAB)
standlook:
        ldx #0
.l:     cpx #16*6
        bcs .o
        lda KOTAB,x
        cmp WP
        bne .n
        lda KOTAB+1,x
        cmp WP+1
        bne .n
        lda KOTAB+2,x
        cmp WP+2
        bne .n
        lda KOTAB+3,x
        beq .n
        ldz #4
        lda KOTAB+4,x
        sta [WP],z
        inz
        lda KOTAB+5,x
        sta [WP],z
        lda #0
        sta KOTAB+3,x
.o:     rts
.n:     txa
        clc
        adc #6
        tax
        bra .l
BN:     .byte 0
KOTAB:  .fill 16*6
risemaybe:
        jsr wpisav              ; (not the Avatar)
        bcc .r
        rts
.r:     lda BIDX                ; its body (the core's RBODY)
        sta RBODY
        lda BIDX+1
        sta RBODY+1
        lda #<(OV+9)
        sta OVTGT
        lda #>(OV+9)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #43
        jmp ovcall

; WP loses A hit points (signed: 0 or below knocked out, dead only below -(Strength / 3) - bodies.s DefState): told; carry
; set - dead (its hit points 0; the caller makes it die)
hpafter:
        sta EAMT
        jsr wpisav              ; a blow on the Avatar or a member: the battle music after the danger's (overlay 55)
        bcs .ph
        lda WP+2
        cmp #5
        bne .nph
.ph:
        lda #<(OV+6)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #55
        jsr ovcall
.nph:
        ldz #C_HP
        sec
        lda [WP],z
        sbc EAMT
        sta T3
        inz
        lda [WP],z
        sbc #0
        sta T4
        sta [WP],z
        dez
        lda T3
        sta [WP],z
        lda T4
        bmi .low
        ora T3
        beq .low
        jsr tellwound           ; still standing
        clc
        rts
.low:   ldz #C_STR
        lda [WP],z
        ldx #0
.d3:    cmp #3
        bcc .q
        sbc #3
        inx
        bra .d3
.q:     txa
        clc
        adc T3
        lda T4
        adc #0
        bpl .out
        ldz #C_HP               ; dead
        lda #0
        sta [WP],z
        inz
        sta [WP],z
        jsr wpisav              ; the music: the Avatar's death, a foe's (overlay 55)
        bcc .kf
        lda #<(OV+12)
        sta OVTGT
        lda #>(OV+12)
        sta OVTGT+1
        lda #55
        jsr ovcall
        bra .km
.kf:    ldz #6
        lda [WP],z
        and #2
        beq .km
        lda #<(OV+9)
        sta OVTGT
        lda #>(OV+9)
        sta OVTGT+1
        lda #55
        jsr ovcall
.km:    jsr tellwound
        sec
        rts
.out:   jsr wpisav
        bcc .chr
        lda AVDOWN
        bne .told
        lda #1
        sta AVDOWN
        bra .say
.chr:   ldz #6
        lda [WP],z
        and #32
        bne .told
        lda [WP],z
        ora #32
        sta [WP],z
        jsr bodylook            ; lying in its Body look while down (bodies.s)
.say:   lda #38                 ; "Rat is knocked out!"
        ldx #0
        jsr tell
.told:  jsr drawview
        clc
        rts

; FMTNAME = WP's name
defname:
        jsr wpisav
        bcc .c
        jsr avname
        ldx #3
.a:     lda FP32,x
        sta FMTNAME,x
        dex
        bpl .a
        rts
.c:     ldz #C_NAME
        lda [WP],z
        pha
        inz
        lda [WP],z
        tax
        pla
        ldy #1
        jsr strof
        ldx #3
.t:     lda TP32,x
        sta FMTNAME,x
        dex
        bpl .t
        rts
; how badly WP is hurt, by what is left: killed, critically, heavily, lightly, barely
tellwound:
        ldz #C_HP
        lda [WP],z
        sta T3
        inz
        lda [WP],z
        sta T4
        ora T3
        bne .some
        lda #W_KILLED
        bra .tell
.some:  asl T3                  ; 4 x hp
        rol T4
        asl T3
        rol T4
        ldz #C_MAXHP
        lda [WP],z
        sta T5
        inz
        lda [WP],z
        sta T6
        lda T5                  ; 3 x most
        asl a
        sta T7
        lda T6
        rol a
        sta TW
        clc
        lda T7
        adc T5
        sta T7
        lda TW
        adc T6
        sta TW
        jsr .cmp                ; 3 x most <= 4 x hp: barely
        bcs .barely
        asl T5                  ; 2 x most
        rol T6
        lda T5
        sta T7
        lda T6
        sta TW
        jsr .cmp
        bcs .lightly
        lsr T6                  ; most
        ror T5
        lda T5
        sta T7
        lda T6
        sta TW
        jsr .cmp
        bcs .heavily
        lda #W_BARELY+3         ; critically
        bra .tell
.barely: lda #W_BARELY
        bra .tell
.lightly: lda #W_BARELY+1
        bra .tell
.heavily: lda #W_BARELY+2
.tell:  ldx #0
        jmp tell
; carry set if T7, TW <= T3, T4
.cmp:   lda T4
        cmp TW
        bcc .lt
        bne .ge
        lda T3
        cmp T7
        bcc .lt
.ge:    sec
        rts
.lt:    clc
        rts

; WP is dead: a character - dead, off the map, Killed in the history, its own By Death event; the Avatar - press a key
dies:   jsr wpisav
        bcc .npc
        lda SOLOCTL             ; a member moved: the Avatar back first - the member dies (overlay 30: WP it)
        beq .av
        lda #<(OV+12)
        sta OVTGT
        lda #>(OV+12)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #30
        jsr ovcall
        bra .npc
.av:    jsr avdies
        lda #1
        sta AVDEAD
        jsr drawview
        lda #<AVREC             ; (WP the Avatar again: avdies' music overlay may have used it)
        sta WP
        lda #>AVREC
        sta WP+1
        lda #0
        sta WP+2
        sta WP+3
        lda #10                 ; his own By Death events decide what happens, as Windows (no message then - b1125)
        jsr charevqueue
        bcc .pk
        rts
.pk:    lda #W_PRESSKEY
        ldx #0
        jsr printsaid
        lda #7
        sta MODE
        rts
.npc:   sec                     ; its code: $8000 | map x 64 | place ((WP - CHRS) / 64)
        lda WP
        sbc CHRS
        sta T3
        lda WP+1
        sbc CHRS+1
        sta T4
        ldx #6
.dv:    lsr T4
        ror T3
        dex
        bne .dv
        lda CURMAP
        asl a
        asl a
        asl a
        asl a
        asl a
        asl a
        ora T3
        sta HSA
        lda CURMAP
        lsr a
        lsr a
        ora #$80
        sta HSA+1
        lda HSA                 ; (its things' owner code, for its body)
        sta BCODE
        lda HSA+1
        sta BCODE+1
        lda #0
        sta HSB
        sta HSB+1
        lda #H_KILLED
        sta HSK
        jsr histrec
        lda #T_DEATH            ; its own By Death event
        jsr charevqueue
        ldz #C_FLAGS
        lda [WP],z
        ora #4
        and #$ff-32
        sta [WP],z
        ldz #0                  ; blood where it fell (overlay 57 - floor.s DeathBlood, b1050)
        lda [WP],z
        sta MX
        ldz #2
        lda [WP],z
        sta MY
        lda #<(OV+9)
        sta OVTGT
        lda #>(OV+9)
        sta OVTGT+1
        lda #57
        jsr ovcall
        jsr makebody
        jmp drawview

; ---- its body (bodies.s MakeBody): a container where it fell (its Body pose, else its own look) holding all it carried;
; one that leaves no body (flag 1) drops it all there. The bodies part: the Avatar's, the body's name, a count, then
; name, picture, flags (1 no body, 2 too heavy) each. WP = the dead.
makebody:
        ldz #0
        lda [WP],z
        sta BX
        inz
        lda [WP],z
        sta BX+1
        inz
        lda [WP],z
        sta BY
        inz
        lda [WP],z
        sta BY+1
        ldz #4                  ; its own look, flags 0 - unless the table has its name
        lda [WP],z
        sta BSPR
        inz
        lda [WP],z
        sta BSPR+1
        lda #0
        sta BFL
        ldz #C_NAME
        lda [WP],z
        sta T3
        inz
        lda [WP],z
        sta T4
        lda #M_BODIES
        jsr part
        ldz #2
        lda [P32],z
        sta BNAME
        inz
        lda [P32],z
        sta BNAME+1
        inz
        lda [P32],z
        sta T5
        inz
        lda [P32],z
        sta T6
        clc                     ; past the 6
        lda P32
        adc #6
        sta P32
        bcc .t
        inc P32+1
        bne .t
        inc P32+2
.t:     lda T5
        ora T6
        beq .look
        ldz #0
        lda [P32],z
        cmp T3
        bne .tn
        inz
        lda [P32],z
        cmp T4
        bne .tn
        ldz #4
        lda [P32],z
        sta BFL
        ldz #2
        lda [P32],z
        tax
        inz
        lda [P32],z
        cpx #$ff
        bne .ts
        cmp #$ff
        beq .look               ; no Body pose: its own look
.ts:    stx BSPR
        sta BSPR+1
        bra .look
.tn:    clc
        lda P32
        adc #6
        sta P32
        bcc .tc
        inc P32+1
        bne .tc
        inc P32+2
.tc:    lda T5
        bne .td
        dec T6
.td:    dec T5
        bra .t
.look:  lda #$ff                ; no body yet
        sta BIDX
        sta BIDX+1
        lda BFL
        and #1
        lbne .things
        jsr spareobj            ; the body: a spare slot (gone, no name)
        lbcc .things
        ldz #0
        lda BX
        sta [Q32],z
        inz
        lda BX+1
        sta [Q32],z
        inz
        lda BY
        sta [Q32],z
        inz
        lda BY+1
        sta [Q32],z
        inz
        lda BSPR
        sta [Q32],z
        inz
        lda BSPR+1
        sta [Q32],z
        inz
        lda BFL                 ; a container; portable unless too heavy
        and #2
        eor #2
        ora #128
        sta [Q32],z
        inz
        lda CURBITS
        sta [Q32],z
        inz
        lda BNAME
        sta [Q32],z
        inz
        lda BNAME+1
        sta [Q32],z
        inz
        lda #$ff                ; other
        sta [Q32],z
        inz
        sta [Q32],z
        inz
        lda BSPR                ; icon
        sta [Q32],z
        inz
        lda BSPR+1
        sta [Q32],z
        inz
        lda #$ff                ; in nothing
        sta [Q32],z
        inz
        sta [Q32],z
        sec                     ; its number: (Q32 - OBJS) / 16
        lda Q32
        sbc OBJS
        sta BIDX
        lda Q32+1
        sbc OBJS+1
        sta BIDX+1
        ldx #4
.dv:    lsr BIDX+1
        ror BIDX
        dex
        bne .dv
.things:
        jsr objfirst            ; all it carried: into the body, or on the ground there
.l:     lda CNT
        ora CNT+1
        bne .one
        rts
.one:   ldz #6
        lda [Q32],z
        and #32+64
        cmp #64
        lbne .n
        ldz #14
        lda [Q32],z
        cmp BCODE
        lbne .n
        inz
        lda [Q32],z
        cmp BCODE+1
        bne .n
        lda BIDX+1
        cmp #$ff
        beq .ground
        ldz #6                  ; into the body
        lda [Q32],z
        and #$ff-64
        sta [Q32],z
        inz
        lda [Q32],z
        and #$0f
        ora #1                  ; (256: inside)
        sta [Q32],z
        lda #$ff
        ldz #0
        sta [Q32],z
        inz
        sta [Q32],z
        inz
        sta [Q32],z
        inz
        sta [Q32],z
        ldz #14
        lda BIDX
        sta [Q32],z
        inz
        lda BIDX+1
        sta [Q32],z
        bra .n
.ground: ldz #6                 ; on the ground where it fell
        lda [Q32],z
        and #$ff-64
        sta [Q32],z
        inz
        lda [Q32],z
        and #$0e
        ora CURBITS
        sta [Q32],z
        ldz #0
        lda BX
        sta [Q32],z
        inz
        lda BX+1
        sta [Q32],z
        inz
        lda BY
        sta [Q32],z
        inz
        lda BY+1
        sta [Q32],z
        ldz #14
        lda #$ff
        sta [Q32],z
        inz
        sta [Q32],z
.n:     jsr objnext
        lbra .l

; carry set: Q32 = a spare object slot (gone, no name)
spareobj:
        jsr objfirst
.l:     lda CNT
        ora CNT+1
        beq .no
        ldz #6
        lda [Q32],z
        and #32
        beq .n
        ldz #8
        lda [Q32],z
        inz
        and [Q32],z
        cmp #$ff
        bne .n
        sec
        rts
.n:     jsr objnext
        bra .l
.no:    clc
        rts
objfirst:
        ldx #3
.p:     lda OBJS,x
        sta Q32,x
        dex
        bpl .p
        lda OBJN
        sta CNT
        lda OBJN+1
        sta CNT+1
        rts
objnext:
        clc
        lda Q32
        adc #16
        sta Q32
        bcc .c
        inc Q32+1
        bne .c
        inc Q32+2
.c:     lda CNT
        bne .d
        dec CNT+1
.d:     dec CNT
        rts
BX:     .word 0
BY:     .word 0
BSPR:   .word 0
BFL:    .byte 0
BNAME:  .word 0
BCODE:  .word 0
BIDX:   .word 0

; ---- a blow (combat.s Strike) ----
C_COMBAT = 26
C_EXP = 36
C_WEAPON = 40
C_ARMOUR = 38
W_ATTACKS = 26
W_MISSED = 27
strike: lda #<OV                ; from afar: ammo, the missile's flight (overlay 43); carry set - it can't be done
        sta OVTGT
        lda #>OV
        sta OVTGT+1
        lda #0
        sta OVA
        lda #43
        jsr ovcall
        bcc .sh
        rts
.sh:    ldx $10E0               ; a Character Kit creature's leader strikes: its bite picture a moment, as Windows (overlay 63 - b1187)
        beq .sh2
        ldy #0
.kb:    lda $10E1,y
        cmp ATKP
        bne .kn
        lda $10E2,y
        cmp ATKP+1
        bne .kn
        lda $10E3,y
        cmp ATKP+2
        bne .kn
        lda ATKP                ; $10D8-$10DA its record, $10DB the frame it ends (22 frames: 450 ms at 50 Hz)
        sta $10D8
        lda ATKP+1
        sta $10D9
        lda ATKP+2
        sta $10DA
        lda FRAMES
        clc
        adc #22
        sta $10DB
        bra .sh2
.kn:    iny
        iny
        iny
        dex
        bne .kb
.sh2:   ldx #3                  ; {1} the one who strikes, {0} the one struck
.a:     lda ATKP,x
        sta WP,x
        dex
        bpl .a
        jsr wpname
        ldx #3
.d:     lda DEFP,x
        sta WP,x
        dex
        bpl .d
        jsr defname
        jsr newline
        lda #W_ATTACKS          ; {1} attacks {0}.
        ldx #0
        jsr tell
        lda #0                  ; the die: 0..29 (0 a miss, 29 a hit)
        ldx #29
        jsr roll
        cmp #0
        beq .miss
        cmp #29
        beq .hit
        sta T3                  ; + its combat - the other's combat - 14: at least 0 a hit
        ldx #3
.c1:    lda ATKP,x
        sta WP,x
        dex
        bpl .c1
        ldz #C_COMBAT
        clc
        lda T3
        adc [WP],z
        sta T3
        ldx #3
.c2:    lda DEFP,x
        sta WP,x
        dex
        bpl .c2
        ldz #C_COMBAT
        sec
        lda T3
        sbc [WP],z
        bcc .miss
        sbc #14
        bcs .hit
.miss:  lda #W_MISSED
        ldx #0
        jmp tell
.hit:   lda #0                  ; damage: 1..strength / 3, 1..weapon (bare hands 1), less 1..armour
        sta DMG
        ldx #3
.h1:    lda ATKP,x
        sta WP,x
        dex
        bpl .h1
        ldz #C_STR
        lda [WP],z
        ldx #0
.d3:    cmp #3
        bcc .s
        sbc #3
        inx
        bra .d3
.s:     txa
        beq .w
        jsr roll1
        sta DMG
.w:     ldz #C_WEAPON
        lda [WP],z
        bne .wp
        lda #1
.wp:    jsr roll1
        clc
        adc DMG
        sta DMG
        ldx #3
.h2:    lda DEFP,x
        sta WP,x
        dex
        bpl .h2
        ldz #C_ARMOUR
        lda [WP],z
        beq .arm
        jsr roll1
        sta T3
        sec
        lda DMG
        sbc T3
        bcs .pos
        lda #0
.pos:   sta DMG
.arm:   ldz #C_FLAGS            ; the one struck turns on them (hostile now - not the Avatar)
        jsr wpisav
        bcs .fb
        lda [WP],z
        and #2                  ; the Avatar's first blow on it: it calls for help (b1134 - overlay 62, Windows)
        bne .hh
        lda ATKP
        cmp #<AVREC
        bne .hh
        lda ATKP+1
        cmp #>AVREC
        bne .hh
        lda ATKP+2
        ora ATKP+3
        bne .hh
        lda #5
        sta OVA
        lda #<(OV+0)
        sta OVTGT
        lda #>(OV+0)
        sta OVTGT+1
        lda #62
        jsr ovcall
        ldz #C_FLAGS
.hh:    lda [WP],z
        ora #2
        sta [WP],z
.fb:    lda DMG                 ; its damage type, and the struck one's rule for it (overlay 43 - tough.s BlowType)
        sta OVA
        lda #<(OV+6)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #43
        jsr ovcall
        sta DMG
        lda DMG
        bne .hurt
        rts                     ; no damage: nothing more told (as Windows)
.hurt:  lda #<(OV+6)            ; the spark on whoever is struck (overlay 50 - fight2.s HitSpark)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #50
        jsr ovcall
        ldx #3                  ; (WP: the one struck again)
.wq:    lda DEFP,x
        sta WP,x
        dex
        bpl .wq
        lda #T_HIT              ; its own By Hit event
        jsr charevq
        ldz #C_HP               ; "Ouch!" maybe (b1134 - overlay 62 hurtwp): its hit points less the damage
        sec
        lda [WP],z
        sbc DMG
        sta $1150
        inz
        lda [WP],z
        sbc #0
        sta $1151
        lda #0
        sta OVA
        lda #<(OV+9)
        sta OVTGT
        lda #>(OV+9)
        sta OVTGT+1
        lda #62
        jsr ovcall
        lda DMG                 ; its hit points less the damage (knocked out, or killed - hpafter)
        jsr hpafter
        bcs .dead
        lda #<(OV+0)
        sta OVTGT
        lda #>(OV+0)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #52
        jsr ovcall          ; survived: a monster that splits (overlay 52 - join.s MaybeSplit)
        jmp .alive
.dead:
        jsr dies
        jsr risemaybe           ; one that gets back up: its time starts (overlay 43 - tough.s MaybeRise)
        jsr wpisav              ; the Avatar killed: nothing more
        bcs .alive
        ldz #C_EXP              ; Exult: the killer gets the victim's experience
        lda [WP],z
        sta T3
        inz
        lda [WP],z
        sta T4
        ldx #3
.k:     lda ATKP,x
        sta WP,x
        dex
        bpl .k
        ldz #C_EXP
        clc
        lda [WP],z
        adc T3
        sta T5
        inz
        lda [WP],z
        adc T4
        bcc .e
        lda #$ff
        sta T5
.e:     sta [WP],z
        dez
        lda T5
        sta [WP],z
        jsr wpisav              ; the Avatar (the party: with its port): a level earned? (overlay 1)
        bcc .alive
        lda #<(OV+6)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #1
        jsr ovcall
        jsr drawview
.alive: rts
; its own event (a map's character only)
charevq:
        pha
        jsr wpisav
        pla
        bcs .o
        jmp charevqueue
.o:     rts
; A = a random number 0..X
roll:   sta EXA
        stx EXC
        lda #0
        sta EXA+1
        sta EXC+1
        jsr rand1
        lda EXA
        rts
; A = a random number 1..A
roll1:  tax
        lda #1
        jmp roll

MSPR:   .word 0
FZMIN:  .byte 0
FZMAX:  .byte 0
FMTOX:  .byte 0
FMTOY:  .byte 0
FZK:    .byte 0
FMFROM: .byte 0
FMAIM:  .byte 0
FMHIT:  .byte 0
FX0:    .byte 0
FY0:    .byte 0
FZDX:   .byte 0
FZDY:   .byte 0
FZEX:   .byte 0
FZEY:   .byte 0
FZNX:   .byte 0
FZNY:   .byte 0
FZWX:   .byte 0
FZWY:   .byte 0
FZWHO:  .fill 4
FLX:    .byte 0
FLY:    .byte 0
CNT3:   .word 0
EAMT:   .byte 0
TW:     .byte 0
DMG:    .byte 0
