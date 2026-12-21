; Sandcastle RPG Maker - the Ultima 5 Commodore 64 player: a new game's character creation - the event of the title's button that starts the game
; (Engine/U5TemplateCreation.cs: the gypsy). Handed over by the 1581 ($CE; extra.s xonward) before the first map is there: the event ($CD) goes
; where the map will, so it can be as long as a map.
        .include "mainsyms.s"
        .include "extrasyms.s"

* = $6d00
        lda #$cd
        jsr findkey
        bcs .has
        rts
.has:   lda #>MAPAREA
        jsr ovget
        lda #<MAPAREA
        sta pc
        sta cbase
        lda #>MAPAREA
        sta pc+1
        sta cbase+1
        lda #0
        sta wanttrig
        sta curscr
        lda #1
        sta lastok
        lda #255
        sta talker
        lda #>(showname-1)      ; (its parts come over this one: nothing here is gone back to)
        pha
        lda #<(showname-1)
        pha
        jmp runtalk
