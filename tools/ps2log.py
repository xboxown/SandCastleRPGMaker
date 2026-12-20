# The PS2's printf log over the network (ps2link sends it as UDP to port 0x4712 = 18194 of the PC that connected to it).
# ps2client runs in WSL (NAT): the PS2 sees the connection coming from Windows, so its log arrives here, on Windows.
#   python tools/ps2log.py [seconds] [file]   - prints each line and appends it to the file (default ps2log.txt)
import socket, sys, time

seconds = float(sys.argv[1]) if len(sys.argv) > 1 else 600
out = open(sys.argv[2] if len(sys.argv) > 2 else 'ps2log.txt', 'a', encoding='utf8', errors='replace')
s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
s.bind(('0.0.0.0', 0x4712))
s.settimeout(1.0)
end = time.time() + seconds
while time.time() < end:
    try:
        data, who = s.recvfrom(4096)
    except socket.timeout:
        continue
    text = data.decode('latin-1', errors='replace')
    sys.stdout.write(text); sys.stdout.flush()
    out.write(text); out.flush()
