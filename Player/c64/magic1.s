; Sandcastle RPG Maker - the Ultima 5 Commodore 64 player's magic, first part: C, Cast. Handed over by the 1581 when the key is pressed (a
; chunk of the Command Keys' table marked as machine code: extra3.s x3key), run at $6D00, gone afterwards. As the Windows Ultima 6 engine
; (U6GameWindow.U6Cast.cs): a spellbook readied, the spell's syllables by their first letters (In Lor: IL) and Return; in the book, the
; level, the magic points, the reagents - spent; its target by the cursor. Then the spell's effects: magic2.s, magic3.s, one after another.
; $6F00: first the book's index (how many, 3 bytes a spell: 5 bits a letter), then the page of its record (6 spells of 40 bytes):
;   0 name (16, 0), 17 circle, 18 magic points, 19 six reagents (255 none), 25 a target 1, whom it touches * 2 (0 all, 1 foes, 2 friends),
;   26 its reach in squares, 27 effect, least, most, a value; 31 the second; 35, 36 the parts ($F2, $F3; 0 none) that do them.
        .include "mainsyms.s"
        .include "extrasyms.s"
        .include "extra3syms.s"
        .include "extra4syms.s"
PAGE    = $6f00
MR      = $6ff0                 ; the record's place in the page
MX      = $6ff1                 ; the target's square
MY      = $6ff2

WHY     = $6ff3
PTMP    = $c4ea                 ; a party member's magic points (join.s)
CASTER  = $c4ef                 ; who casts (whocast.s): 255 the Avatar, else the party member

* = $6d00
        lda #<mcast
        ldy #>mcast
        jsr say
        ldx #0
.b:     cpx ncarry
        beq .nobook
        lda rdy,x
        beq .bn
        stx mi
        lda carry,x
        jsr iteminfo
        ldx mi
        lda ikind
        cmp #5
        beq gotbook
.bn:    inx
        bne .b
.nobook:
        ldx #1
bad:    stx WHY                 ; the words why not (magic4.s)
        lda #$f4
        jmp x3key
out:    jmp main
notin:  ldx #2
        bne bad
gotbook: jsr typeword
        ldx wlen
        beq out
        cpx #5
        bcs notin
        lda #0
        sta mk
        sta mk+1
        sta mk+2
.pk:    dex
        bmi .packed
        ldy #5
.sh:    asl mk
        rol mk+1
        rol mk+2
        dey
        bne .sh
        lda wbuf,x
        and #$1f
        ora mk
        sta mk
        jmp .pk
.packed:
        lda #$f0
        jsr ovpage
        lda #0
        sta mn
        ldy #1
.f:     lda mn
        cmp PAGE
        beq notin
        lda PAGE,y
        cmp mk
        bne .fn
        lda PAGE+1,y
        cmp mk+1
        bne .fn
        lda PAGE+2,y
        cmp mk+2
        beq .found
.fn:    iny
        iny
        iny
        inc mn
        bne .f
.found: lda mn                  ; learned? (its bit)
        lsr
        lsr
        lsr
        tay
        lda mn
        and #7
        tax
        lda bitsof,x
        and known,y
        bne .fb094
        jmp notin
.fb094:
        lda mn                  ; its page, its place there
        ldx #$e0
.six:   cmp #6
        bcc .at
        sbc #6
        inx
        bne .six
.at:    asl
        asl
        asl
        sta MR
        asl
        asl
        adc MR
        pha                     ; x 40 (kept while the page comes in: its last bytes reach $6FF0 - b1048)
        txa
        jsr ovpage
        pla
        sta MR
        lda MR
        ldy #>PAGE
        jsr say
        ldy #17
        jsr rb
        sta mk
        ldy #10
        jsr cstat
        cmp mk
        ldx #3
        bcc .bad
        ldy #18
        jsr rb
        sta mk
        ldy #14
        jsr cstat
        cmp mk
        ldx #4
        bcs .reag
.bad:   jmp bad
.reag:  ldx #5                  ; each reagent: as many carried as it is in the list
.r:     stx mi
        jsr reagent
        beq .rn
        sta mk+1
        ldx #5
        lda #0
        sta mn
.rc:    jsr reagent
        cmp mk+1
        bne .r2
        inc mn
.r2:    dex
        bpl .rc
        lda mk+1
        jsr havecount
        cmp mn
        ldx #5
        bcc .bad
.rn:    ldx mi
        dex
        bpl .r
        ldx #5                  ; spent
.s:     stx mi
        jsr reagent
        beq .sn
        ldx #255
.sf:    inx
        cmp carry,x
        bne .sf
        jsr dropat
.sn:    ldx mi
        dex
        bpl .s
        ldx CASTER              ; a party member's own
        bmi .av
        lda PTMP,x
        sec
        sbc mk
        sta PTMP,x
        jmp .paid
.av:    ldy #14
        jsr avatarstat
        sec
        sbc mk
        sta (src),y
        iny
        lda (src),y
        sbc #0
        sta (src),y
.paid:  ldx #255                ; paid: its target, its effects (magic4.s)
        beq .fb0183
        jmp bad
.fb0183:

; the caster's level (Y 10) or magic points (Y 14): the Avatar's numbers, or the party member's
cstat:  ldx CASTER
        bpl .m
        jmp avatarstat
.m:     cpy #10
        bne .p
        lda ptlvl,x
        rts
.p:     lda PTMP,x
        rts
; reagent X of the spell: its name's number (Z: none)
reagent:
        txa
        clc
        adc #19
        tay
        jsr rb
        cmp #255
        bne .x
        lda #0
.x:     cmp #0
        rts
; byte Y of the record
rb:     tya
        clc
        adc MR
        tay
        lda PAGE,y
        rts
mk:     .fill 3
mi:     .byte 0
mn:     .byte 0
mm:     .byte 0
mcast:  .scr "cast-"
        .byte 0
