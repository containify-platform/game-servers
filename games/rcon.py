"""Sends one Source RCON command: rcon.py host:port password command

Used for saves and update warnings by servers that speak Source RCON (ARK,
Conan Exiles, V Rising)."""

import socket
import struct
import sys

addr, password, command = sys.argv[1:4]
host, port = addr.rsplit(":", 1)
# Some servers (ARK under Wine) take several seconds to answer.
sock = socket.create_connection((host, int(port)), timeout=30)


def send(req_id: int, kind: int, body: str) -> None:
    payload = struct.pack("<ii", req_id, kind) + body.encode() + b"\0\0"
    sock.sendall(struct.pack("<i", len(payload)) + payload)


def recv() -> tuple[int, int, str]:
    size = struct.unpack("<i", sock.recv(4))[0]
    data = b""
    while len(data) < size:
        chunk = sock.recv(size - len(data))
        if not chunk:
            break
        data += chunk
    req_id, kind = struct.unpack("<ii", data[:8])
    return req_id, kind, data[8:-2].decode(errors="replace")


send(1, 3, password)
while True:
    req_id, kind, _ = recv()
    if kind == 2:
        break
if req_id == -1:
    sys.exit("RCON refused the password")
send(2, 2, command)
try:
    print(recv()[2])
except (socket.timeout, struct.error):
    pass
