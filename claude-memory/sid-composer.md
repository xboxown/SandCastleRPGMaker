---
name: sid-composer
description: C64 SID sound b833 - SID Composer (tracker, knobs, rule-based AI composer), .SID import via 6502 emulation, the C64 player in extra.s, music bank under I/O
metadata:
  type: project
---

User 2026-12-09: SID import + SID composer (knobs, gadgets, every SID feature) + built-in AI that composes from own words (rule-based OK;
GPU allowed but not used), busy bar, composed songs go into the Sound Editor list automatically (internal). C64 mode only.
Built b833:
- Engine/SidSong.cs (model + Compile to C64 bytes; ops $60 dur $61 instr $62 rest $63 slide $64 loop $65 end $66 cutoff $67 wait $68 legato),
  SidSynth.cs (6581-ish synth + SidPlayer = exact C# copy of the 6502 player; Render/WriteWav), SidComposerAi.cs (rule-based music/effects),
  SidImport.cs (PSID/RSID: own Cpu6502 runs init/play, SID writes -> notes; GateOff catches in-frame hard restarts).
- Editor/SidComposerWindow.cs (Tools > SID Composer, C64 mode): Knob control, tracker (piano keys), instruments, filter, AI box + busy bar,
  Save -> ResourceEntry (IsMix, ConversionMode "C64 SID", SidSong JSON, WAV in %TEMP%/SandcastleRpgMaker/sid).
- C64: extra.s now $0334-$0F7F (cassette buffer); SID player in the kernal IRQ ($0314 chained), reads with $01=$34, shadow regs -> $D400;
  zp sp $fb sq $fd sbank $3a. Formula engine (CALC/IFX) moved to extra2.s ($D009/$D00C via dbank). Music bank after extra2 (address at
  $D00F, packer WithMusicBank): 96 freq lo/hi, count, addresses, songs - effects, combat music, event-played songs. A map's own music
  (Map Ambient Sounds, first SID) in its chunk: header 35 bytes, [32] 254 + [33] address. PLAY/MUSIC ops -> splay/smusic.
- Proven: VICE (player registers change, gates, drums), importer on a self-made PSID scale (exact), composer window screenshot.
Not tested on C64: sound effects via Play Sound, combat music switch.
