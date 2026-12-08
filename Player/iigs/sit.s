; Sandcastle RPG Maker - Apple IIgs player: chairs (issues.odt 2026-12-08), as the Windows Ultima 6 engine and Nuvie's
; U6Actor::sit_on_chair - a chair is walked onto; whoever stands still on it sits, facing the chair's way (their Sit look),
; and stands again stepping off. A chair: Other $FFF0 + the way it faces (0 south, 1 north, 2 east, 3 west), not solid.
; GAME.DAT version 76 (after the stacks): the Avatar's first Sit sprite ($FFFF none: he stands), u16 count, each (name,
; first Sit sprite: south, north, east, west) - as the Walking looks (walk.s).

ST_MAX = 32

ParseSit:
        lda [Ptr],y
        sta StAv
        iny
        iny
        lda [Ptr],y
        cmp #ST_MAX+1
        bcc .n
        lda #ST_MAX
.n:     asl a
        asl a
        sta StT
        iny
        iny
        ldx #0
.c:     cpx StT
        bcs .d
        lda [Ptr],y
        sta StTab,x
        iny
        iny
        inx
        inx
        bra .c
.d:     rts

; Is there a chair at X, Y (in a redraw: the objects near the view)? Carry set and A = the way it faces. ItemPtr kept.
ChairAt:
        stx StX
        sty StY
        lda ItemPtr
        sta StKeep
        lda ItemPtr+2
        sta StKeep+2
        ldx #0
.l:     stx SitI
        jsr ViewAt
        bcc .none
        ldy #10
        lda [ItemPtr],y
        and #$FFFC
        cmp #$FFF0
        bne .n
        ldy #6                  ; on this map, not carried or gone
        lda [ItemPtr],y
        and #$F000+96+256
        cmp CurBits
        bne .n
        lda [ItemPtr]
        cmp StX
        bne .n
        ldy #2
        lda [ItemPtr],y
        cmp StY
        bne .n
        ldy #10
        lda [ItemPtr],y
        and #3
        sta StF
        jsr .back
        lda StF
        sec
        rts
.n:     lda SitI
        clc
        adc #4
        tax
        bra .l
.none:  jsr .back
        clc
        rts
.back:  lda StKeep
        sta ItemPtr
        lda StKeep+2
        sta ItemPtr+2
        rts

; The Avatar standing on a chair (main.s DrawAvatar, not stepping): carry set, A = his Sit look its way.
AvSit:  lda StAv
        cmp #$FFFF
        beq .no
        ldx PX
        ldy PY
        jsr ChairAt
        bcc .no
        clc
        adc StAv
        sec
        rts
.no:    clc
        rts

; The character at ItemPtr standing on a chair (main.s, not stepping): carry set, A = its Sit look its way (by its name).
CharSit:
        ldy #C_NAME
        lda [ItemPtr],y
        ldx #0
.f:     cpx StT
        bcc .fl
        clc
        rts
.fl:    cmp StTab,x
        beq .has
        inx
        inx
        inx
        inx
        bra .f
.has:   lda StTab+2,x
        sta StBase
        lda [ItemPtr]
        tax
        ldy #2
        lda [ItemPtr],y
        tay
        jsr ChairAt
        bcc .no
        clc
        adc StBase
        sec
        rts
.no:    clc
        rts

StAv:   .dw $FFFF
StT:    .dw 0
StX:    .dw 0
StY:    .dw 0
SitI:    .dw 0
StF:    .dw 0
StBase: .dw 0
StKeep: .dd 0
StTab:  .ds ST_MAX*4
