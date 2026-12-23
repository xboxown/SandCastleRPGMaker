; Sandcastle RPG Maker - MEGA65 Ultima 6 player: Show / Erase Picture, the game's end / quit / save / load, gold (the IIgs's cmds.s,
; read.s, money.s). b919: PIC, ERASE, GAME (over, quit, saving allowed - save / load / the title with their ports), PAY, SELL,
; PAYV, EXT 51 PURSE.
GOLD   = 16+46                  ; AVREC: the gold (stat word 23 - read.s)

; PIC u16 sprite, u16 x, u16 y: the picture as it is, its corner there, over the game till Erase Picture
t_pic:  ldz #1
        jsr tword
        sta SPR
        stx SPR+1
        ldz #3
        jsr tword
        sta X0
        stx X0+1
        ldz #5
        jsr tword
        sta Y0
        stx Y0+1
        jsr sprsetup
        lda #0                  ; the clip: the whole screen
        sta XBEG
        sta XBEG+1
        sta YBEG
        lda #<320
        sta XEND
        lda #>320
        sta XEND+1
        lda #200
        sta YEND
        jsr blit
        lda #7
        jsr tpcadd
        jmp runtalk

; ERASE: the game drawn again (the HUD, the view)
t_erase:
        jsr hudback
        jsr drawview
        lda #1
        jsr tpcadd
        jmp runtalk

; GAME u8 0 over / 1 quit / 2 save / 3 load / 4-5 the title / 6 forbid / 7 allow saving
t_game: ldz #1
        lda [TALKW],z
        bne .g1
        lda #<AVREC             ; game over: as the Avatar's death
        sta WP
        lda #>AVREC
        sta WP+1
        lda #0
        sta WP+2
        sta WP+3
        jmp killwp
.g1:    cmp #1
        bne .g6
        jmp quit
.g6:    cmp #6
        bcc .later
        sbc #6                  ; 6 forbid (1), 7 allow (0)
        eor #1
        sta SAVEOFF
.later: lda #2                  ; (save, load, the title: with their ports)
        jsr tpcadd
        jmp runtalk

; quit the game: the MEGA65 reset (as the IIgs's Quit back to GS/OS)
quit:   jmp ($fffc)

; the gold of purse PAYPURSE (0 the Avatar's) in EXA / set from EXA
purseget:
        ldx PAYPURSE
        bne .p
        lda AVREC+GOLD
        sta EXA
        lda AVREC+GOLD+1
        sta EXA+1
        rts
.p:     lda PURSE,x
        sta EXA
        lda PURSE+1,x
        sta EXA+1
        rts
purseset:
        ldx PAYPURSE
        bne .p
        lda EXA
        sta AVREC+GOLD
        lda EXA+1
        sta AVREC+GOLD+1
        rts
.p:     lda EXA
        sta PURSE,x
        lda EXA+1
        sta PURSE+1,x
        rts

; PAY u16 price, u16 place if the gold is short (gold taken)
t_pay:  ldz #1
        jsr tword
        sta GV16
        stx GV16+1
        jsr purseget
        lda EXA+1               ; short: the place
        cmp GV16+1
        bcc .short
        bne .ok
        lda EXA
        cmp GV16
        bcs .ok
.short: ldz #3
        jsr tword
        sta TPC
        stx TPC+1
        jmp runtalk
.ok:    sec
        lda EXA
        sbc GV16
        sta EXA
        lda EXA+1
        sbc GV16+1
        sta EXA+1
        jsr purseset
        lda #5
        jsr tpcadd
        jmp runtalk

; PAYV u16 the variable holding the price, u16 the place if short
t_payv: ldz #1
        jsr tword
        sta T3
        stx T4
        asl T3
        rol T4
        clc
        lda #<VARS
        adc T3
        sta STRT
        lda #>VARS
        adc T4
        sta STRT+1
        ldy #0
        lda (STRT),y
        sta GV16
        iny
        lda (STRT),y
        sta GV16+1
        jsr purseget
        lda EXA+1
        cmp GV16+1
        bcc .short
        bne .ok
        lda EXA
        cmp GV16
        bcs .ok
.short: ldz #3
        jsr tword
        sta TPC
        stx TPC+1
        jmp runtalk
.ok:    sec
        lda EXA
        sbc GV16
        sta EXA
        lda EXA+1
        sbc GV16+1
        sta EXA+1
        jsr purseset
        lda #5
        jsr tpcadd
        jmp runtalk

; SELL u16 name, u16 price, u16 place if the Avatar has none: one taken, gold given
t_sell: ldz #1
        jsr tword
        sta EVNAME
        stx EVNAME+1
        jsr hasitem
        bcs .has
        ldz #5
        jsr tword
        sta TPC
        stx TPC+1
        jmp runtalk
.has:   ldz #6                  ; the thing found (Q32): gone
        lda [Q32],z
        ora #32
        sta [Q32],z
        ldz #3
        jsr tword
        sta GV16
        stx GV16+1
        jsr purseget
        clc
        lda EXA
        adc GV16
        sta EXA
        lda EXA+1
        adc GV16+1
        sta EXA+1
        bcc .g
        lda #$ff
        sta EXA
        sta EXA+1
.g:     jsr purseset
        lda #7
        jsr tpcadd
        jmp runtalk

; EXT 51 PURSE n (3 bytes): a shop's currency - PAY, PAYV and SELL use purse n till the talk ends
xtpurse:
        ldz #2
        lda [TALKW],z
        and #7
        asl a
        sta PAYPURSE
        lda #3
        jsr tpcadd
        jmp runtalk

PAYPURSE: .byte 0
PURSE:  .fill 16
SAVEOFF: .byte 0
