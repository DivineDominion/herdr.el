"""Throwaway hc child. Show the real PTY grid on each keystroke."""
import os
import tty

tty.setraw(0)
for i in range(120):
    print(f"history-{i:03}\r")
print("READY\r", flush=True)
while True:
    key = os.read(0, 1)
    if key == b"!":
        print("BYE\r", flush=True)
        raise SystemExit(17)
    w, h = os.get_terminal_size()
    print(f"key-{key.hex()} grid-{w}x{h}\r", flush=True)
