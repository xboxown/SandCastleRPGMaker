#!/bin/bash
# Makes Player/src/ps2_usbd_irx.c (WSL): PS2SDK's USB driver with its hub fault put right - a keyboard or mouse behind a USB hub or
# switch was never seen (hub.c fetchPortElemByNumber looked one port too far). Academic Free License 2.0 (PS2SDK).
set -e
export PS2DEV=${PS2DEV:-$HOME/ps2dev-tc/ps2dev} PS2SDK=$PS2DEV/ps2sdk; export PATH=$PATH:$PS2DEV/iop/bin:$PS2SDK/bin
HERE=$(cd "$(dirname "$0")/.." && pwd); W=$(mktemp -d); cd "$W"
git clone -q --depth 1 --filter=blob:none --sparse https://github.com/ps2dev/ps2sdk.git; cd ps2sdk; git sparse-checkout set iop/usb/usbd
cd iop/usb/usbd/src
sed -i 's/res && port > 0; port -= 1/res \&\& port > 1; port -= 1/' hub.c; grep -q 'port > 1' hub.c # (already right upstream: nothing to do)
cat > Makefile <<'M'
IOP_BIN = usbd_sc.irx
IOP_OBJS = hub.o mem.o timer.o endpoint.o io_request.o hub_resets.o td_queue.o hcd.o usbd_sys.o usbd_api.o usbd_main.o report_descriptor_init.o device_driver.o device.o imports.o exports.o
IOP_INCS = -I../include
all: $(IOP_BIN)
include $(PS2SDK)/samples/Makefile.pref
include $(PS2SDK)/samples/Makefile.iopglobal
M
make > /dev/null
python3 - "$HERE/Player/src/ps2_usbd_irx.c" <<'P'
import sys
p=sys.argv[1]; head=open(p).read().split('unsigned int size_usbd_irx')[0]; d=open('usbd_sc.irx','rb').read()
o='unsigned int size_usbd_irx = %d;\nunsigned char usbd_irx[%d] __attribute__((aligned(16))) = {\n'%(len(d),len(d))
for i in range(0,len(d),32): o+=','.join(str(b) for b in d[i:i+32])+',\n'
open(p,'w').write(head+o+'};\n')
P
echo "made Player/src/ps2_usbd_irx.c"
