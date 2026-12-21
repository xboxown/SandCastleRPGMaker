---
name: c64-player
description: Ultima 5 Commodore 64 mode status (b799-b805) - pulled forward by the user right after Windows U5; layout, protocol, what works, how to test in VICE
metadata:
  type: project
---

The user (2026-12-03) pulled the C64 forward right after Windows U5 (before the C player and IIgs U5). Status b813 (b806-812 were issues.odt + the U6 tile system: overlay, cliffs/heights, flags, variants, animated tiles):
- Editor: GameMachine.Commodore64 (New Project > Ultima 5 Commodore 64), Commodore64Limits (16 colours Pepto, 16x16 tiles, maps 128x128, 32 maps), Sprite Editor refuses/snaps non-C64 colours, Tools > Commodore 64 Check / Emulator (VICE x64sc) / Boot Screen.
- Player/c64: asm6502.py (own assembler), boot.s (green * boot screen, SCFG config block), marry.s (M-W/M-E our code into the 1581 at $0500; drive reads + unscrambles via job queue; handshaked CLK/DATA protocol both ways; stays RESIDENT serving requests), main.s (MC bitmap VIC bank 3: screen $C000, bitmap $E000, sprites $C800; data base $3800, map chunk $7000; 11x11 view; walking; text scroll with own 3x5 font gen_font.py; people as sprites + wander; talk + event interpreter of the IIgs bytecode Engine/AppleIIgsTalk.cs: SAY ASK JUMP SETV IFV MORE MAP TRIG ITEM HIT; E/K = By Run Event Here trigger 4).
- Engine: D81Disk (hidden + LFSR-scrambled chains), Commodore64Build (BuildD81 with makeGame callback), Commodore64Pack (PackGame: per-map chunks with own keys).
- Lessons: bitmap under kernal ROM - read it with $01=$35; MC letters' colour is colour RAM (doesn't scroll); 1581 CIA $4001 inputs: bit0 DATA in, bit2 CLK in, 1 = low; outputs bit1 DATA, bit3 CLK.
- Test: dtest console (H:\_sandcastle_test_temp\dtest) builds t3.d81; c64t\drive.py drives VICE remote monitor (keybuf + screenshot).
Done since: Get/pack/Ztats (b807), combat with combat maps, hostile chase, A attack, Victory/Escape/death (b813); cursor keys only (A = Attack). Test keys via monitor: > 0277 <petscii> / > c6 n / x (c64t/fight.py).
b819 H hole up; b820 equipment: R ready (Y/N per weapon/armour), starting items (DATA+49/50, worn = readied), item kinds per name (DATA+47: kind 1 weapon 2 armour, power), people 10 bytes (+weapon, armour), damage = Exult apply_damage as U6GameWindow.Weapons.cs (blow). Text lines max 16 letters. Code ends ~$33A0 (DATA $3800). dtest refs H:\_sandcastle_test_temp\buildout DLLs - copy fresh Engine/Editor dlls there first.
b821 party: PARTY op 8 (Join/Leave, Activator = talker) - up to 5 (ptname..ptslot), people flag 4 = member (pehp = party index), they follow (chain), fight on their own in combat (partyfight), foes strike them (strikeally), heal in H, Ztats lists them; joined ones marked in defeated bits. People 11 bytes (+name). Big tables moved to $C400-$C7A0 (cleared in clearall); code ends ~$358A. fixbranch.py (H:/_sandcastle_test_temp) auto-fixes far branches.
b822 extra.s: the player's 2nd part at $0800-$0FFF (free after boot), a hidden disk chunk (header DATA+52: track, sector, key) fetched at start via getchunk; main runtalk sends ops it lacks to EXTRA ($0800 jmp xop; carry set = end talk). Does ITEM pages, GIVE, TAKE, HP, STAT (C64 stat words 0-7 via its own Env.Stat), WAIT, PLAY/MUSIC/KILL skipped, CALC + IFX formulas (16-bit stack: + - * / % compares and/or/not random chance min max abs clamp, STAT, HAVE, game fn hp/maxhp/x/y/partysize/stat/items - Avatar only). Item names shared editor->packer (PackGame itemNames seed). build_c64.sh makes mainsyms.s from main.sym. extra.bin 1912 of 2048 bytes. Test helper c64t/keyspeek.py (keys then monitor cmds).
b829: extra.s moved to $0400-$0F7F (old text screen, free after boot; max 2944 bytes; EXTRA+3 = xlight); main.s ends $37B9.
The user's own I:\Ultima5C64 project has no map yet - test with dtest (env C64HOUR, C64CAVE=1, C64TORCH=1) + c64t/shot.py / fight.py.
b830 3D dungeons on the C64 (flat colours): extra2.s at $D000-$DFFF = RAM under the I/O (unused: looks end $CFFF, no char ROM in
bank 3) - loaded via MAPAREA at start (extra.s xinit, DATA+107 chunk; header 111 bytes), runs through extra.s dbank ($01=$34, sei,
RAM NMI vector -> rti). Map chunk header 32 bytes: 24 dungeon, 25/27 north/west edge arrays ((w+1)x(h+1)), 29 slots (48 x 3: look
bit7 seen + colour, kind, key name), 31 ceiling<<4|floor. View: 22x22 cells, rings by max(|dx|,|dy|) with planes 11,8,5,3,1 (45 deg),
diagonal cells = 2 colours (4 MC patterns). Hooks in main.s: EXTRA+6 drawview, +9 walking, +12 movepeople walls, +15 drawpeople
(person ahead = sprite 1, doubled at depth 1), +18 xinit. Dungeon maps max 64x64. extra.bin 2683/2944, extra2.bin 862/4096, main
ends $37DD. Proven in VICE: corridor, Blocked!, turn right. Not tested: a person in the view, a key-locked wall.
b831 disk flip: PackGame spreads maps over D81s (anotherDisk; disk 1 keeps 170 sectors for the player), disk IDs D1..D9, DATA+111 each
map's disk, +143 swap words (HUD Editor > Disk Swap screen message, 16-col lines), +145 count (header 146). extra.s xdisk (EXTRA+21,
called at loadmap): red border, words, key, reads 40/0 raw (key 0) into MAPAREA, checks ID. Editor writes GAME_2.d81..., Test the
Engine passes a VICE fliplist (Alt+N). Proven in VICE (dtest C64DISKS=1; c64t/flipdbg.py attach). Only the words of the Disk Swap
screen are used on the C64 (no picture/animation/sound yet). extra.bin 2849/2944 - nearly full: move more into extra2 ($D000).
Also b831: AI Artist hidden in C64 mode; Sprite Composer C64 palette + 16 px; event #RRGGBB fields get C64 swatches + snap.
SID (user 2026-12-09): import .SID tunes (C64 only) AND a SID composer with knobs/gadgets for all SID features + built-in AI that
composes; SID sound effects too. NOT STARTED. User then wants a pause for 2 Ultima 6 Apple IIgs issues.
Still to do: SID (above), Mega65 after; faster unscrambling (dlfsr) if loads still feel slow.
**How to apply:** keep proving each step in VICE with true drive emulation. See [[ultima5-decisions]], [[vice-location]].
b857 SAVE GAME: Q = xsave (extra.s EXTRA+33), +27 xonward (boot: JOURNEY ON? Y/N), +30 xkeep (slot 2 = start), +36 xdead. State = $C400-$C7FF whole (loose numbers table svlo/svhi/svlen into pway's place $C7A0+); header now 158 bytes (146: 3 chains), tile flags fixed at DATA+158. Drive cmd 4 SAVE; the 1581 needs job $90 then $A2 (flush its track buffer); $A2 gives NO error on a write-protected disk -> read back + checksum. Drive code FULL (1280/1280). Before writing the header's sum is checked (xsig): never onto another disk. Free: main ~150, extra ~100, extra2 ~2000 (shared with the music bank). Tests: c64t/play.py (steps), mk.sh, disks.sh.
b859 COMMAND KEYS: extra3.s at $6800-$6CDF (looks load there first, main.s copies them, extra.s xinit loads it after), TXTBUF $6CE0, lastok $6CF0, a key's
event at $6D00 (512 bytes), words buffer $6F00; vtext $C4F0 (bit a variable = text), variables 0-119; header 172 bytes (158 extra3, 162 keys, 164 count,
165 tile names, 167 looks, 171 "North" name), flags = DATA+172. Handles: $4000+person, y*128+x thing, -1. PackGame Common() puts saves + key events on every
disk at the same place. ScriptExpression.C64Text = texts as name numbers (op 37). Commodore64Limits.Runs = the commands it runs - ADD each new one there.
Test the user's real map: iigsreal.exe <copy of Ultima5demo.msrp> <out.d81> c64 (copy Runtimes/C64 to run/Runtimes first).
b861 DOORS + the template keys done: extra4.s at $B900-$BF7F (PAGE ALIGNED - chunkto loads whole pages; Commodore64Pack.Top = 0xB900), CHG $BF80 (32 x map, x, y,
tile: changed squares; in a save it takes pestr..pename's place, chgswap). Tile flags: 1 blocked 2 door 4 open 8 locked 16 magic 32 movable 64 stops missiles;
DATA+172 each tile's other tile, 174 locks, 177 extra4 chunk, header 181. IIgs EXT 64 MOVEF, 65 PICKV (C64 too). Tests: c64t/doors.sh, after.sh, keys2.sh, disks.sh.
THE REAL GAP (2026-12-20, told the user - my "by tomorrow" was too short): 59 commands run on the C64, about 150 others don't. Needed for a full Ultima 5 (~45): object events (an
object's own pages don't run at all!), containers, Teleport, Change Tile, Kill / Place / Resurrect Character, Set Time, Set Door State, Create / Delete / Pick Up / Drop /
Equip, Shop, Learn / Cast Spell + reagents, vehicles, Rise Level / Run Level Event, ailments, food, Select Item, Input Number / Text, For Each, Swap, Enter Cave,
Dungeon Wall, Set Wind, Flash / Shake, Sleep On Bed, Count Items, Find Thing; the gypsy creation in words. Not for the C64: video, portraits, HUD pieces, picture scenes.
Memory is full: new code = overlays from the disk (the 1581 hands them over like a key's event).
