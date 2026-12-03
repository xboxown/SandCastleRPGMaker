Headless KEGS - the Apple IIgs player run on the real ROM and GS/OS, with no window (b759).

KEGS 1.38's own core (its source is in the user's E:\Emulators\kegs.1.38\src, copied to WSL ~/kegshl/src - not kept here)
with our driver hdriver.c: a script feeds the mouse and keys, dumps the screen and memory, and catches the CPU.
Everything runs on copies (WSL ~/kegshl/run): the user's System.po and the F5 test disk are never written.

  WSL:  bash setup.sh        (copies KEGS's source, GS/OS, the ROM and the F5 disk into ~/kegshl)
        bash build.sh        (builds ~/kegshl/src/hkegs)
        bash run.sh launch.txt 900     (output: ~/kegshl/log.txt; screen dumps where the script says)
  then  python shot2png.py title.raw title.png   (each line by its SCB: palette, 320 / 640 mode)

Script lines (one a line): wait N (frames, 1/60 s) | move X Y | click X Y | dbl X Y | down | up (X, Y in 320 x 200 pixels)
  | key A2CODE (hex: 3b left, 3c right, 3d down, 3e up, 24 Return, 35 Escape) | shot FILE | mem FILE ADDR LEN
  | regs N (the CPU each frame) | logon / logsave (KEGS's PC log: ~/kegshl/run/logpc_out) | watch ADDR N (log until the
  byte at ADDR changes) | watchcode FROM TO N (log until any byte in FROM..TO changes) | quit
The GS/OS Finder shows the game disk's window open (it remembers): SANDCASTLE is double-clicked at 36, 50.

Looking at a PC log: game.sh REGEX N (the game's instructions with A and S), flow.sh REGEX N (calls and returns before),
around.sh REGEX BEFORE AFTER, span.sh, pcbanks.sh, toolcalls.sh. The program loads at banks $0B (code), $0C (data),
$0D (second code segment) with this disk - name addresses with Player/iigs/main.lst (R = code, S = second code, D = data).
prodos_extract.py / prodos_replace.py: files off a disk image, or a new SANDCASTLE onto a copy of one.

Found with it (b759): tool $2828 was called as PtrToHand (it is $2802) - the stub in sim816.py had the same wrong number,
so only the real IIgs left 12 bytes on the stack; and QuickDraw draws words in a box of the background colour unless the
text mode is modeForeCopy.

b769: measure.sh DISK [lines] [script] - KEGS logs the CPU (steplog.txt: five steps; standlog.txt: standing), timeprof.py times each redraw (DrawView to the copy) and its routines, and the steps apart. pace.sh DISK - the walking pace (ten taps queued, the row every 0.1 s). A held key (kdown) doesn't repeat here: KEGS repeats only for the host's key events.
