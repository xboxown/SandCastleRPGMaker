; Sandcastle RPG Maker - MEGA65 Ultima 6 player, overlay 30: solo mode (the IIgs's solo.s - U6GameWindow.U6Solo.cs, Nuvie's
; Player::set_actor). 1-9 puts that member under the keys - the two swap places as Windows does: their records (all but the
; party's map / place words) and what they carry change round, the one left stands where it was, no one follows. 0: party mode
; (the Avatar back, the party follows). Only the Avatar talks or rests ("Not in solo mode."). A map change or the moved member's
; death gives the Avatar back first. b995. (Combat modes - a member's Command mode: with combat mode's port; saving: with its.)
        jmp solokey             ; +0 A = '0'-'9'
        jmp notsolo             ; +3 "Not in solo mode."
        jmp notsolorest         ; +6 "Not in solo mode!" (Rest)
        jmp solooff             ; +9 the Avatar moved again, solo mode off
        jmp solodies            ; +12 the moved member dies: the Avatar back; WP = the member
        jmp togglecombat        ; +15 B
        jmp passturn            ; +18 Space
        jmp nextcommander       ; +21 after each turn in combat mode
        jmp xtcombaton          ; +24 EXT 66 COMBATON: combat mode on (Attack with the Avatar attacking - b1128)
        jmp xtteleother         ; +27 EXT 67 TELEOTHER: Teleport someone with a World (b1131)
W_SOLO      = 85
W_PARTYMODE = 86
W_NOTSOLO   = 87
W_RESTSOLO  = 88
MP32  = $b0                     ; (the member's record: far)
SQ32  = $b4                     ; (an object: far)

solokey:
        sec
        sbc #'0'
        bne .member
        lda SOLOON              ; 0: party mode
        ora SOLOCTL
        beq .view0
        lda #0
        sta SOLOON
        jsr soloback
        jsr newline
        lda #W_PARTYMODE
        ldx #0
        jsr format
        jsr newline
        jsr drawview
        jmp promptline
.view0: lda #'0'                ; (the portrait view: overlay 29)
        jmp viewm
.member:
        cmp PARTYN
        beq .ok
        bcc .ok
        rts
.ok:    sta SON
        jsr memberat
        ldz #6                  ; dead or knocked out: not possible
        lda [MP32],z
        and #4+32
        beq .go
        jsr newline
        lda #9
        ldx #0
        jsr format
        jsr newline
        jmp promptline
.go:    jsr soloback            ; the Avatar first, then that member
        lda SON
        jsr soloto
        lda #1
        sta SOLOON
        jsr newline
        lda AVREC+14            ; "Solo mode: Dupre." ({1}: the member's name - its record's name number)
        ldx AVREC+15
        ldy #1
        jsr strof
        ldx #3
.wn:    lda TP32,x
        sta WHONAME,x
        dex
        bpl .wn
        lda #W_SOLO
        ldx #0
        jsr tell
        lda SON
        clc
        adc #'0'
        jsr viewm               ; (its portrait view, if one shows)
        jsr drawview
        jmp promptline
; the portrait view of A ('0'-'9') if it shows: overlay 29 +6
viewm:  ldx PANELVIEW
        bne .v
        rts
.v:     sta OVA
        lda #<(OV+6)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #29
        jmp ovcall

; MP32 = member A's record (1-9: PARTYT + (A - 1) x 64)
memberat:
        sec
        sbc #1
        sta T3
        lda #0
        sta T4
        ldx #6
.x:     asl T3
        rol T4
        dex
        bne .x
        clc
        lda PARTYP
        adc T3
        sta MP32
        lda PARTYP+1
        adc T4
        sta MP32+1
        lda PARTYP+2
        adc #0
        sta MP32+2
        lda PARTYP+3
        sta MP32+3
        rts

; member A becomes the one moved; the Avatar is left standing in its place in the party's list
soloto: sta SOLOCTL
        jsr memberat
        lda LKAV                ; (the Avatar's look kept: the one moved is drawn with its record's sprite)
        sta SOLOLK
        bne .k
        lda AVFIRST             ; (its own look into its record, to be drawn as a member)
        sta AVREC+4
        lda AVFIRST+1
        sta AVREC+5
.k:     jsr soloswap
        lda #1
        sta LKAV
        rts

; the Avatar moved again (if a member is)
soloback:
        lda SOLOCTL
        beq .o
        jsr memberat
        jsr soloswap
        lda #0
        sta SOLOCTL
        lda SOLOLK
        sta LKAV
.o:     rts

; the one moved (AVREC, PX, PY, FACING) and the record at MP32 change round, with what each carries
soloswap:
        lda PX                  ; the one moved, as a record
        sta AVREC
        lda #0
        sta AVREC+1
        lda PY
        sta AVREC+2
        lda #0
        sta AVREC+3
        lda FACING
        sta AVREC+8
        ldz #0                  ; their 64 bytes change round - not the party's map and place (+58 .. +61)
        ldx #0
.x:     cpx #58
        bcc .sw
        cpx #62
        bcc .sk
.sw:    lda [MP32],z
        tay
        lda AVREC,x
        sta [MP32],z
        tya
        sta AVREC,x
.sk:    inz
        inx
        cpx #64
        bne .x
        lda AVREC
        sta PX
        lda AVREC+2
        sta PY
        lda AVREC+8
        and #3
        sta FACING
        ldz #58                 ; what they carry: the one moved's ($FFFF) <-> the slot's ($8000 | map x 64 | place)
        lda [MP32],z
        sta T3
        lda #0
        sta T4
        ldx #6
.c:     asl T3
        rol T4
        dex
        bne .c
        ldz #60
        lda [MP32],z
        ora T3
        sta SOCODE
        lda T4
        ora #$80
        sta SOCODE+1
        ldx #3
.p:     lda OBJS,x
        sta SQ32,x
        dex
        bpl .p
        lda OBJN
        sta SOI
        lda OBJN+1
        sta SOI+1
.o:     lda SOI
        ora SOI+1
        beq .od
        ldz #6                  ; carried, not inside something (a thing in a bag keeps its bag)
        lda [SQ32],z
        and #64
        beq .on
        inz
        lda [SQ32],z
        and #1
        bne .on
        ldz #14
        lda [SQ32],z
        cmp #$ff
        bne .o2
        inz
        lda [SQ32],z
        cmp #$ff
        bne .o2b
        ldz #14
        lda SOCODE
        sta [SQ32],z
        inz
        lda SOCODE+1
        sta [SQ32],z
        bra .on
.o2b:   ldz #14
.o2:    lda [SQ32],z
        cmp SOCODE
        bne .on
        inz
        lda [SQ32],z
        cmp SOCODE+1
        bne .on
        ldz #14
        lda #$ff
        sta [SQ32],z
        inz
        sta [SQ32],z
.on:    clc
        lda SQ32
        adc #16
        sta SQ32
        bcc .n1
        inc SQ32+1
        bne .n1
        inc SQ32+2
.n1:    lda SOI
        bne .n2
        dec SOI+1
.n2:    dec SOI
        bra .o
.od:    jmp livedraw            ; (the grid: whose things now)

; "Not in solo mode." - talking is the Avatar's
notsolo:
        jsr newline
        lda #W_NOTSOLO
        ldx #0
        jsr format
        jsr newline
        jmp promptline
notsolorest:
        jsr newline
        lda #W_RESTSOLO
        ldx #0
        jsr format
        jsr newline
        jmp promptline

; before a map change: the Avatar moved again, solo mode off
solooff:
        lda #0
        sta SOLOON
        jmp soloback

; the moved member dies: the Avatar back first; WP = the member (it dies as a member does)
solodies:
        lda SOLOCTL
        pha
        jsr soloback
        lda #0
        sta SOLOON
        pla
        jsr memberat
        ldx #3
.w:     lda MP32,x
        sta WP,x
        dex
        bpl .w
        rts

; ---- combat mode (combat.s ToggleCombat / PassTurn, solo.s NextCommander) ----
W_BEGIN = 33
W_BREAK = 34
W_PASS  = 35
C_MODE  = 56
MODE_COMMAND = 6
togglecombat:
        jsr newline
        lda CBOFF               ; forbidden (Allow / Forbid Controls): Not possible.
        beq .ok
        lda #9
        ldx #0
        jsr format
        jsr newline
        jmp promptline
.ok:    lda COMBATON
        eor #1
        sta COMBATON
        jsr nextcommander       ; (combat over: the Avatar moved again)
        lda #<(OV+3)
        sta OVTGT
        lda #>(OV+3)
        sta OVTGT+1
        lda #55
        jsr ovcall          ; run away: combat left with a foe close (overlay 55 - music.s CombatChanged)
        lda COMBATON
        beq .off
        lda #W_BEGIN
        bra .say
.off:   lda #W_BREAK
.say:   ldx #0
        jsr printsaid
        jsr newline
        jmp promptline
passturn:
        jsr newline
        lda #W_PASS
        ldx #0
        jsr printsaid
        jsr newline
        jmp promptline
; after each turn in combat mode: the next Command member (in the party's order, the Avatar among them) is moved; out of combat
; mode (or in solo mode): the Avatar again
nextcommander:
        lda SOLOON
        bne .o
        lda COMBATON
        bne .c
        jmp soloback
.c:     lda SOLOCTL             ; from the one moved now, round the party (0 = the Avatar)
        sta SOK
        ldx PARTYN
        inx
        stx SOLEFT
.l:     dec SOLEFT
        beq .o
        inc SOK
        lda SOK
        cmp PARTYN
        beq .k
        bcc .k
        lda #0                  ; past the last member: the Avatar
        sta SOK
        lda SOLOCTL
        beq .o
        jsr soloback
        jmp drawview
.k:     lda SOK
        cmp SOLOCTL
        beq .o
        jsr memberat
        lda SOLOCTL             ; (the slot holding the Avatar holds the Avatar's mode: Command)
        beq .m
        cmp SOK
        beq .o
.m:     ldz #6
        lda [MP32],z
        and #4+32
        bne .l
        ldz #C_MODE
        lda [MP32],z
        cmp #MODE_COMMAND
        bne .l
        jsr soloback
        lda SOK
        jsr soloto
        jmp drawview
.o:     rts
SOK:    .byte 0
SOLEFT: .byte 0
SON:    .byte 0
SOLOLK: .byte 0
SOCODE: .word 0
SOI:    .word 0
; EXT 67 TELEOTHER u16 world, then a PLACE (who, 1, x, y) - Windows' TeleportEventCommand (b1131): a world not the Avatar's
; map takes the Avatar (and the party) there, as Change Map; this map: the PLACE, if they are on it (else nothing). 14 bytes.
xtteleother:
        ldz #2
        jsr tword
        cmp CURMAP
        beq .here
        sta GOMAP
        stx GOMAP+1
        ldz #10
        jsr tword
        sta GOX
        stx GOX+1
        ldz #12
        jsr tword
        sta GOY
        stx GOY+1
        jsr changemap           ; another map: what comes after doesn't run (t_map's way)
        jsr drawview
        jsr newmapevents
        jmp endtalk
.here:  ldz #5                  ; the PLACE's who: on this map?
        jsr tword
        cmp CURMAP
        beq .on
        lda #14
        bra .add
.on:    lda #4                  ; on to the PLACE
.add:   jsr tpcadd
        jmp runtalk
xtcombaton:
        lda COMBATON
        bne .o
        jsr togglecombat
.o:     lda #2
        jsr tpcadd
        jmp runtalk
