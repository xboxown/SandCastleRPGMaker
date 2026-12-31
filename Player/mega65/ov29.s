; Sandcastle RPG Maker - MEGA65 Ultima 6 player, overlay 29: the HUD's panel and its two views (the IIgs's inventory.s ToggleView /
; DrawPanel, party.s ViewMember / MemberOver, stats.s DrawLiveStats, charspr.s XtPanelAct): the inventory (the HUD's own picture
; and the Carried Items grid) or the portrait view (its picture - the editor's, rows at $8000000, its place at INFO + 1128 - with
; the Avatar's or a member's portrait and name, and its words with their live values: "~A" hit points ... "~Z" the next level's
; experience). '*' the other view; 0-9 the portrait view of the Avatar or member n; EXT 46 6 HUD Panel. b994. (Solo mode's 1-9:
; with its port.)
        jmp drawpanel           ; +0 the panel as its view is
        jmp toggleview          ; +3 '*'
        jmp viewmember          ; +6 A = '0'-'9'
        jmp xtpanelact          ; +9 EXT 46 6 action (4 bytes)
        jmp statcheck           ; +12 the idle loop: the numbers shown changed - drawn again
IP32  = $b0                     ; (INFO's places: far)
PIC32 = $b4                     ; (the panel's picture: far)
VP32  = $b8                     ; (whose record: far)

; PX PY PW PH = the panel's place (PW 0: none)
panelrect:
        lda #<(INFO+1128)
        ldx #>(INFO+1128)
        jsr ipset
        ldz #0
        ldx #0
.c:     lda [IP32],z
        sta PRX,x
        inz
        inx
        cpx #8
        bne .c
        rts
ipset:  sta IP32
        stx IP32+1
        lda #((INFO >> 16) & 255)
        sta IP32+2
        lda #(INFO >> 24)
        sta IP32+3
        rts

toggleview:
        jsr panelrect
        lda PRW
        ora PRW+1
        beq .o
        lda PANELVIEW
        eor #1
        sta PANELVIEW
        jmp drawpanel
.o:     rts

; A = '0'-'9': the portrait view of the Avatar (0) or member n
viewmember:
        sec
        sbc #'0'
        beq .set
        cmp PARTYN
        beq .set
        bcs .o
.set:   sta VIEWIDX
        lda PANELVIEW           ; the inventory showing: theirs (overlay 8 - owner.s)
        bne .pv
        lda #<(OV+6)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #8
        jmp ovcall
.pv:    jsr panelrect
        lda PRW
        ora PRW+1
        beq .o
        lda #1
        sta PANELVIEW
        jmp drawpanel
.o:     rts

; EXT 46 6 action (4 bytes): 0 the open bag closed, else the other view; 1 the inventory; 2 the portrait and stats; 3 the other
; view; 4 the open bag closed (no open bag on the MEGA65 yet: as 0 / nothing)
xtpanelact:
        ldz #3
        lda [TALKW],z
        cmp #5                  ; (b1151) 5 a member shown, 6 a carried bag opened
        bcc .old
        jmp panelmore
.old:   cmp #0
        bne .n0
        lda #45                 ; 0: the open bag shut, else the other view (Windows' default)
        jsr ov8call
        bcs .done
        bra .flip
.n0:    cmp #4                  ; 4: the open bag shut
        bne .n4
        lda #45
        jsr ov8call
        bra .done
.n4:    lda [TALKW],z
        cmp #3
        beq .flip
        sec
        sbc #1
        cmp PANELVIEW
        beq .done
        sta PANELVIEW
        jsr drawpanel
        bra .done
.flip:  jsr toggleview
.done:  lda #4
        jsr tpcadd
        jmp runtalk

; the idle loop: the portrait view's numbers (whose record's +16..+47) changed since drawn - drawn again
statcheck:
        jsr vprec
        jsr vsum
        lda T3
        cmp PVSUM
        bne .d
        lda T4
        cmp PVSUM+1
        bne .d
        rts
.d:     jmp drawpanel
; T3 / T4 = a sum of VP32's +16..+47
vsum:   lda #0
        sta T3
        sta T4
        ldz #16
.l:     clc
        lda [VP32],z
        adc T3
        sta T3
        bcc .n
        inc T4
.n:     asl T3                  ; (a rolling sum: places count)
        rol T4
        bcc .n2
        inc T3
.n2:    inz
        cpz #48
        bne .l
        rts
; VP32 = whose record: the Avatar's (AVREC) or member VIEWIDX's (PARTYT)
vprec:  lda VIEWIDX
        beq .av
        cmp PARTYN
        beq .m
        bcc .m
        lda #0
        sta VIEWIDX
.av:    lda #<AVREC
        sta VP32
        lda #>AVREC
        sta VP32+1
        lda #0
        sta VP32+2
        sta VP32+3
        rts
.m:     sec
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
        sta VP32
        lda PARTYP+1
        adc T4
        sta VP32+1
        lda PARTYP+2
        adc #0
        sta VP32+2
        lda PARTYP+3
        sta VP32+3
        rts

; the panel as its view is
drawpanel:
        jsr panelrect
        lda PRW
        ora PRW+1
        bne .some
        jmp livedraw
.some:  lda PANELVIEW
        bne .portrait
        jsr copyrect            ; the inventory: the HUD's own picture there, the pieces, the grid
        jmp livedraw
.portrait:
        lda #1
        sta FROMPIC
        jsr copyrect            ; its picture
        lda #0
        sta FROMPIC
        jsr vprec
        jsr memberover
        jsr drawstats
        jsr vprec
        jsr vsum
        lda T3
        sta PVSUM
        lda T4
        sta PVSUM+1
        jmp livedraw

; PRX PRY PRW PRH from the HUD's picture (HUDNOW's) - or (FROMPIC) the portrait view's picture (rows PRW wide at $8000000)
copyrect:
        lda #0
        sta CX
        sta CX+1
.x:     lda CX+1
        cmp PRW+1
        bne .x1
        lda CX
        cmp PRW
.x1:    bcc .go
        rts
.go:    clc
        lda PRX
        adc CX
        sta FX
        lda PRX+1
        adc CX+1
        sta FX+1
        jsr colbase             ; L32 = the framebuffer at FX, PRY
        lda FROMPIC
        beq .hud
        lda CX                  ; the picture at CX, row 0
        sta PIC32
        lda CX+1
        sta PIC32+1
        lda #0
        sta PIC32+2
        lda #$08
        sta PIC32+3
        lda PRW
        sta STEP
        lda PRW+1
        sta STEP+1
        bra .rows
.hud:   lda L32                 ; the HUD's picture: the same place in it
        sta PIC32
        lda L32+1
        sta PIC32+1
        lda HUDNOW
        bne .alt
        lda #((HUDFB >> 16) & 255)
        sta PIC32+2
        lda #(HUDFB >> 24)
        sta PIC32+3
        bra .s8
.alt:   clc
        adc #$77
        sta PIC32+2
        lda #$08
        sta PIC32+3
.s8:    lda #8
        sta STEP
        lda #0
        sta STEP+1
.rows:  ldx PRH
        ldz #0
.r:     lda [PIC32],z
        ldy HASHUD
        bne .p
        ldy FROMPIC
        bne .p
        lda #0
.p:     sta [L32],z
        clc
        lda L32
        adc #8
        sta L32
        bcc .r1
        inc L32+1
.r1:    clc
        lda PIC32
        adc STEP
        sta PIC32
        lda PIC32+1
        adc STEP+1
        sta PIC32+1
        bcc .r2
        inc PIC32+2
.r2:    dex
        bne .r
        inc CX
        lbne .x
        inc CX+1
        lbra .x

; L32 = the framebuffer at FX, PRY: (FX >> 3) x 1600 + FX & 7 + PRY x 8
colbase:
        lda FX
        sta T3
        lda FX+1
        lsr a
        ror T3
        lsr a
        ror T3
        lsr a
        ror T3
        lda T3                  ; x 1600 = x 1024 + x 512 + x 64
        sta Q0
        lda #0
        sta Q1
        ldx #6
.m6:    asl Q0
        rol Q1
        dex
        bne .m6
        lda Q0
        sta L32
        lda Q1
        sta L32+1
        asl Q0
        rol Q1
        asl Q0
        rol Q1
        asl Q0
        rol Q1
        clc
        lda L32
        adc Q0
        sta L32
        lda L32+1
        adc Q1
        sta L32+1
        asl Q0
        rol Q1
        clc
        lda L32
        adc Q0
        sta L32
        lda L32+1
        adc Q1
        sta L32+1
        lda FX
        and #7
        clc
        adc L32
        sta L32
        bcc .c
        inc L32+1
.c:     lda PRY
        sta Q0
        lda #0
        sta Q1
        asl Q0
        rol Q1
        asl Q0
        rol Q1
        asl Q0
        rol Q1
        clc
        lda L32
        adc Q0
        sta L32
        lda L32+1
        adc Q1
        sta L32+1
        jsr ptrbank             ; (the screen, or the hidden view while it is drawn - b1049)
        rts

; whose portrait in the HUD's Portrait place (INFO + 1120): the Avatar's from Change Portrait (+12: +1, 0 none), a member's
; (+12, $FFFF none); a member's name in its place (INFO + 1136)
memberover:
        lda #<(INFO+1120)
        ldx #>(INFO+1120)
        jsr ipset
        ldz #4
        lda [IP32],z
        inz
        ora [IP32],z
        lbeq .name
        ldz #12
        lda [VP32],z
        sta SPR
        inz
        lda [VP32],z
        sta SPR+1
        lda VIEWIDX
        bne .m
        lda SPR                 ; the Avatar: +1
        ora SPR+1
        beq .name
        lda SPR
        bne .d
        dec SPR+1
.d:     dec SPR
        bra .draw
.m:     lda SPR+1
        cmp #$ff
        beq .name
.draw:  ldz #0
        lda [IP32],z
        sta X0
        sta XBEG
        inz
        lda [IP32],z
        sta X0+1
        sta XBEG+1
        inz
        lda [IP32],z
        sta Y0
        sta YBEG
        lda #0
        sta Y0+1
        clc
        ldz #4
        lda [IP32],z
        adc XBEG
        sta XEND
        inz
        lda [IP32],z
        adc XBEG+1
        sta XEND+1
        clc
        ldz #6
        lda [IP32],z
        adc YBEG
        bcc .y
        lda #200
.y:     sta YEND
        jsr sprsetup
        jsr blit
.name:  lda VIEWIDX             ; a member's name
        beq .o
        lda #<(INFO+1136)
        ldx #>(INFO+1136)
        jsr ipset
        ldz #4
        lda [IP32],z
        inz
        ora [IP32],z
        beq .o
        ldx #3
.w:     lda VP32,x
        sta WP,x
        dex
        bpl .w
        jsr wpname              ; WHONAME: its name
        jsr penkeep
        ldz #0
        lda [IP32],z
        sta PENX
        inz
        lda [IP32],z
        sta PENX+1
        inz
        lda [IP32],z
        clc
        adc #7
        sta PENY
        lda #16                 ; (the brightest)
        jsr setcolor
        ldx #3
.f:     lda WHONAME,x
        sta TP32,x
        dex
        bpl .f
        ldz #0
.c:     lda [TP32],z
        beq .e
        phz
        jsr drawch
        plz
        inz
        bra .c
.e:     jmp penback
.o:     rts
penkeep:
        lda PENX
        sta SVPX
        lda PENX+1
        sta SVPX+1
        lda PENY
        sta SVPY
        lda FGCOL
        sta SVFG
        rts
penback:
        lda SVPX
        sta PENX
        lda SVPX+1
        sta PENX+1
        lda SVPY
        sta PENY
        lda SVFG
        sta FGCOL
        rts

; the portrait view's words (GAME.DAT's panelwords: x y colour (words), length, the words, 0), each with its live values
drawstats:
        jsr penkeep
        lda #M_PANELWORDS
        jsr part
        ldz #0
        lda [P32],z
        sta SN
        lda #2
        jsr padd
.l:     lda SN
        bne .one
        jmp penback
.one:   ldz #0
        lda [P32],z
        sta PENX
        inz
        lda [P32],z
        sta PENX+1
        inz
        lda [P32],z
        clc
        adc #7
        sta PENY
        ldz #5
        lda [P32],z
        cmp #$ff
        bne .col
        lda #16
        bra .sc
.col:   ldz #4
        lda [P32],z
.sc:    jsr setcolor
        ldz #6
        lda [P32],z
        sta SLEN
        ldz #7                  ; the words, "~X": its value
.c:     lda SLEN
        beq .end
        lda [P32],z
        cmp #'~'
        bne .put
        inz
        dec SLEN
        lda [P32],z
        sec
        sbc #'A'
        phz
        jsr livevalue           ; EXA
        ldx #0
        jsr decimal             ; NUMBUF
        ldx #0
.d:     lda NUMBUF,x
        beq .dd
        phx
        jsr drawch
        plx
        inx
        bra .d
.dd:    plz
        bra .nx
.put:   phz
        jsr drawch
        plz
.nx:    inz
        dec SLEN
        bra .c
.end:   ldz #6                  ; the next: 8 + its length
        lda [P32],z
        clc
        adc #8
        jsr padd
        dec SN
        jmp .l
padd:   clc
        adc P32
        sta P32
        bcc .o
        inc P32+1
        bne .o
        inc P32+2
.o:     rts

; A = a stat's letter (0 hit points ... 23; 25 the next level's experience): EXA = its value now
livevalue:
        cmp #25
        beq .next
        cmp #24
        bcs .z
        asl a
        clc
        adc #16
        taz
        lda [VP32],z
        sta EXA
        inz
        lda [VP32],z
        sta EXA+1
        rts
.z:     lda #0
        sta EXA
        sta EXA+1
        rts
.next:  lda LVLON
        beq .z
        ldz #34                 ; its level
        lda [VP32],z
        beq .z
        cmp LVLCOUNT
        beq .n
        bcs .z
.n:     sec
        sbc #1
        asl a
        tax
        clc
        lda LVLNEEDS,x
        adc #1
        sta EXA
        lda LVLNEEDS+1,x
        adc #0
        sta EXA+1
        rts

PRX:    .word 0                 ; (the panel's place: x y w h)
PRY:    .word 0
PRW:    .word 0
PRH:    .word 0
FROMPIC: .byte 0
CX:     .word 0
FX:     .word 0
STEP:   .word 0
Q0:     .byte 0
Q1:     .byte 0
SVPX:   .word 0
SVPY:   .byte 0
SVFG:   .byte 0
SN:     .byte 0
SLEN:   .byte 0

; overlay 8's entry A (carry kept)
ov8call:
        sta OVTGT
        lda #>OV
        sta OVTGT+1
        lda #0
        sta OVA
        lda #8
        jmp ovcall
; ---- HUD Panel: Show a member (5), Open a carried bag (6) - b1151 (the IIgs's gcmore.s XtPanelMore): map, place ($FFFF the
; Avatar, $FFFE the member shown now), for 6 the bag's name ($FFFF any) ----
panelmore:
        ldz #4
        lda [TALKW],z
        sta PMMAP
        inz
        lda [TALKW],z
        sta PMMAP+1
        ldz #6
        lda [TALKW],z
        sta PMIDX
        lda PMMAP+1
        cmp #$ff
        bne .find
        lda PMMAP
        cmp #$fe
        beq .shown
        lda #0                  ; the Avatar
        bra .set
.find:  ldx #0
.l:     cpx PARTYN
        bcc .one
        jmp .done               ; (not a member: nothing - as Windows)
.one:   txa                     ; PARTYP + x * 64
        sta T3
        lda #0
        sta T4
        ldy #6
.m:     asl T3
        rol T4
        dey
        bne .m
        clc
        lda PARTYP
        adc T3
        sta PMP
        lda PARTYP+1
        adc T4
        sta PMP+1
        lda PARTYP+2
        adc #0
        sta PMP+2
        lda PARTYP+3
        sta PMP+3
        ldz #58
        lda [PMP],z
        cmp PMMAP
        bne .nx
        ldz #60
        lda [PMP],z
        cmp PMIDX
        bne .nx
        inx
        txa
        bra .set
.nx:    inx
        bra .l
.set:   sta VIEWIDX
.shown: ldz #3
        lda [TALKW],z
        cmp #6
        beq .bag
        jsr drawpanel
        lda #6                  ; (the grid: this member's - overlay 8 runs owner.s's ownerrec)
        jsr ov8call
        jmp .done
.bag:   lda PANELVIEW           ; the inventory view
        beq .inv
        jsr toggleview
.inv:   lda #6                  ; (CUROWNER: theirs)
        jsr ov8call
        jsr pmobjs0             ; their carried bag - by name, or any
.b:     lda CNT
        ora CNT+1
        beq .nb
        ldz #6
        lda [Q32],z
        and #64+128
        cmp #64+128
        bne .bn
        ldz #14
        lda [Q32],z
        cmp CUROWNER
        bne .bn
        inz
        lda [Q32],z
        cmp CUROWNER+1
        bne .bn
        ldz #9
        lda [TALKW],z
        cmp #$ff
        bne .nm
        dez
        lda [TALKW],z
        cmp #$ff
        beq .got
.nm:    ldz #8
        lda [TALKW],z
        ldz #8
        cmp [Q32],z
        bne .bn
        ldz #9
        lda [TALKW],z
        ldz #9
        cmp [Q32],z
        beq .got
.bn:    jsr pmobjnext
        bra .b
.got:   ldx #3
.g:     lda Q32,x
        sta DROPREC,x
        dex
        bpl .g
        lda #48
        jsr ov8call
.nb:
.done:  ldz #3
        lda [TALKW],z
        cmp #6
        beq .t10
        lda #8
        bra .t
.t10:   lda #10
.t:     jsr tpcadd
        jmp runtalk
PMMAP:  .word 0
PMIDX:  .byte 0
PMP     = $a4                   ; (free zero page)
pmobjs0: ldx #3
.p:     lda OBJS,x
        sta Q32,x
        dex
        bpl .p
        lda OBJN
        sta CNT
        lda OBJN+1
        sta CNT+1
        rts
pmobjnext:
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
