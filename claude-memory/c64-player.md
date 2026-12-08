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
Still to do: more event ops (give/take/hp/formulas), schedules, 3D dungeons (flat), SID sound, disk-flip screen, 2-bit fast protocol, Mega65 after.
**How to apply:** keep proving each step in VICE with true drive emulation. See [[ultima5-decisions]], [[vice-location]].
