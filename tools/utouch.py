#!/usr/bin/env python3
"""utouch.py: inject touches on Ubuntu Touch through /dev/uinput (no extra modules).

  sudo python3 utouch.py tap X Y
  sudo python3 utouch.py swipe X1 Y1 X2 Y2 [ms] [hold_ms]

Coordinates are panel pixels (1200x1920, portrait). Several actions can be
chained with '+':  swipe 0 960 500 960 400 + tap 300 300
"""
import fcntl
import os
import struct
import sys
import time

W, H = 1200, 1920
EV_SYN, EV_KEY, EV_ABS = 0, 1, 3
BTN_TOUCH = 0x14a
ABS_X, ABS_Y = 0, 1
ABS_MT_SLOT, ABS_MT_POSITION_X, ABS_MT_POSITION_Y, ABS_MT_TRACKING_ID = 0x2f, 0x35, 0x36, 0x39
UI_SET_EVBIT, UI_SET_KEYBIT, UI_SET_ABSBIT, UI_SET_PROPBIT = 0x40045564, 0x40045565, 0x40045567, 0x4004556e
UI_DEV_CREATE, UI_DEV_DESTROY = 0x5501, 0x5502
INPUT_PROP_DIRECT = 1


def open_dev():
    fd = os.open('/dev/uinput', os.O_WRONLY | os.O_NONBLOCK)
    for ev in (EV_KEY, EV_ABS):
        fcntl.ioctl(fd, UI_SET_EVBIT, ev)
    fcntl.ioctl(fd, UI_SET_KEYBIT, BTN_TOUCH)
    fcntl.ioctl(fd, UI_SET_PROPBIT, INPUT_PROP_DIRECT)
    absmax = [0] * 64
    for code, mx in ((ABS_X, W - 1), (ABS_Y, H - 1), (ABS_MT_SLOT, 0),
                     (ABS_MT_POSITION_X, W - 1), (ABS_MT_POSITION_Y, H - 1),
                     (ABS_MT_TRACKING_ID, 65535)):
        fcntl.ioctl(fd, UI_SET_ABSBIT, code)
        absmax[code] = mx
    zeros = [0] * 64
    dev = struct.pack('<80sHHHHI', b'utouch touchscreen', 0x06, 0x1234, 0x5678, 1, 0)
    dev += struct.pack('<64i', *absmax) + struct.pack('<64i', *zeros) * 3
    os.write(fd, dev)
    fcntl.ioctl(fd, UI_DEV_CREATE)
    time.sleep(1.2)  # let Mir/libinput pick the device up
    return fd


def emit(fd, etype, code, value):
    t = time.time()
    os.write(fd, struct.pack('<qqHHi', int(t), int((t % 1) * 1e6), etype, code, value))


def syn(fd):
    emit(fd, EV_SYN, 0, 0)


def down(fd, x, y):
    emit(fd, EV_ABS, ABS_MT_SLOT, 0)
    emit(fd, EV_ABS, ABS_MT_TRACKING_ID, 1)
    emit(fd, EV_ABS, ABS_MT_POSITION_X, x)
    emit(fd, EV_ABS, ABS_MT_POSITION_Y, y)
    emit(fd, EV_KEY, BTN_TOUCH, 1)
    emit(fd, EV_ABS, ABS_X, x)
    emit(fd, EV_ABS, ABS_Y, y)
    syn(fd)


def move(fd, x, y):
    emit(fd, EV_ABS, ABS_MT_POSITION_X, x)
    emit(fd, EV_ABS, ABS_MT_POSITION_Y, y)
    emit(fd, EV_ABS, ABS_X, x)
    emit(fd, EV_ABS, ABS_Y, y)
    syn(fd)


def up(fd):
    emit(fd, EV_ABS, ABS_MT_TRACKING_ID, -1)
    emit(fd, EV_KEY, BTN_TOUCH, 0)
    syn(fd)


def run(fd, a):
    if a[0] == 'tap':
        x, y = int(a[1]), int(a[2])
        down(fd, x, y)
        time.sleep(0.08)
        up(fd)
    elif a[0] == 'swipe':
        x1, y1, x2, y2 = (int(v) for v in a[1:5])
        ms = int(a[5]) if len(a) > 5 else 400
        hold = int(a[6]) if len(a) > 6 else 0
        steps = max(8, ms // 12)
        down(fd, x1, y1)
        for i in range(1, steps + 1):
            time.sleep(ms / 1000 / steps)
            move(fd, x1 + (x2 - x1) * i // steps, y1 + (y2 - y1) * i // steps)
        time.sleep(hold / 1000)
        up(fd)
    else:
        sys.exit(__doc__)
    time.sleep(0.5)


def main():
    args = sys.argv[1:]
    if not args:
        sys.exit(__doc__)
    actions, cur = [], []
    for a in args:
        if a == '+':
            actions.append(cur)
            cur = []
        else:
            cur.append(a)
    actions.append(cur)
    fd = open_dev()
    try:
        for a in actions:
            run(fd, a)
    finally:
        time.sleep(0.2)
        fcntl.ioctl(fd, UI_DEV_DESTROY)
        os.close(fd)


if __name__ == '__main__':
    main()
