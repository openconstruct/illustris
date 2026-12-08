#!/usr/bin/env python3
"""Drive a VM's serial console: log in, run each line of a command file, print outputs.
Usage: vm-serial.py SOCKET CMDFILE [USER] [PASSWORD]"""
import re, socket, sys, time
sock_path, cmdfile = sys.argv[1], sys.argv[2]
user = sys.argv[3] if len(sys.argv) > 3 else "illustris"
password = sys.argv[4] if len(sys.argv) > 4 else "live"
s = socket.socket(socket.AF_UNIX)
for _ in range(100):
    try:
        s.connect(sock_path); break
    except OSError:
        time.sleep(0.2)
s.settimeout(1)
buf = b""
def read_until(pat, timeout):
    global buf
    end = time.time() + timeout
    while time.time() < end:
        try:
            d = s.recv(65536)
            if d: buf += d
        except socket.timeout:
            pass
        if re.search(pat, buf): return True
    return False
def send(t): s.sendall(t.encode())
if not read_until(rb"login: ", 300):
    send("\r")
    if not read_until(rb"login: ", 30):
        print("FAIL: no login prompt on serial console"); print(buf[-3000:].decode(errors="replace")); sys.exit(2)
send(user + "\r"); read_until(rb"Password: ", 20); send(password + "\r")
read_until(rb"[$#] $", 30)
send("stty -echo cols 250; export PS1='@@> ' PATH=$PATH:/usr/sbin:/sbin\r"); read_until(rb"@@> $", 10)
for line in open(cmdfile):
    line = line.rstrip("\n")
    if not line or line.startswith("#"): continue
    buf = b""
    send(line + "; echo __E\"\"ND__\r")
    read_until(rb"__END__\r?\n", 120)
    out = re.sub(rb"\x1b\[[0-9;?]*[a-zA-Z]", b"", buf).decode(errors="replace").replace("@@> ", "")
    print(out.split("__END__")[0].replace("\r", "").strip())
send("sudo poweroff\r"); time.sleep(3)
