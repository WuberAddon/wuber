"""tools/below-normal.py: put a Windows process at below-normal priority, or show its class.

Usage: python tools/below-normal.py <windows pid>          lower it (never raises: idle and below normal are left alone)
       python tools/below-normal.py --show <windows pid>   print its class: idle, below-normal, normal, above-normal, high, realtime
Processes it starts later inherit the class (Windows gives a child of an idle or below-normal process that class).
Used by tools/cpu-friendly.sh. Exit 0 on success, 1 when the process cannot be opened, 2 on bad use; on other systems it does nothing.
"""
import sys

NAMES = {0x40: "idle", 0x4000: "below-normal", 0x20: "normal", 0x8000: "above-normal", 0x80: "high", 0x100: "realtime"}


def main(argv):
    show = False
    if argv and argv[0] == "--show":
        show = True
        argv = argv[1:]
    if len(argv) != 1 or not argv[0].isdigit():
        print(__doc__.strip().splitlines()[2])
        return 2
    if sys.platform != "win32":
        return 0
    import ctypes
    from ctypes import wintypes
    k32 = ctypes.WinDLL("kernel32", use_last_error=True)
    k32.OpenProcess.restype = wintypes.HANDLE
    k32.OpenProcess.argtypes = [wintypes.DWORD, wintypes.BOOL, wintypes.DWORD]
    k32.GetPriorityClass.argtypes = [wintypes.HANDLE]
    k32.SetPriorityClass.argtypes = [wintypes.HANDLE, wintypes.DWORD]
    k32.CloseHandle.argtypes = [wintypes.HANDLE]
    # PROCESS_SET_INFORMATION | PROCESS_QUERY_LIMITED_INFORMATION
    h = k32.OpenProcess(0x0200 | 0x1000, False, int(argv[0]))
    if not h:
        print("below-normal: cannot open process %s" % argv[0])
        return 1
    try:
        cls = k32.GetPriorityClass(h)
        if show:
            print(NAMES.get(cls, hex(cls)))
            return 0
        if cls in (0x40, 0x4000):
            print("below-normal: already " + NAMES[cls])
            return 0
        if not k32.SetPriorityClass(h, 0x4000):
            print("below-normal: SetPriorityClass failed")
            return 1
        print("below-normal: was " + NAMES.get(cls, hex(cls)))
        return 0
    finally:
        k32.CloseHandle(h)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
