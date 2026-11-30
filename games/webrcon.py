"""Sends one command to Rust's WebRCON: webrcon.py host:port password command"""

import base64
import json
import os
import socket
import struct
import sys

addr, password, command = sys.argv[1:4]
host, port = addr.rsplit(":", 1)
sock = socket.create_connection((host, int(port)), timeout=10)
key = base64.b64encode(os.urandom(16)).decode()
sock.sendall(
    f"GET /{password} HTTP/1.1\r\nHost: {addr}\r\nUpgrade: websocket\r\nConnection: Upgrade\r\n"
    f"Sec-WebSocket-Key: {key}\r\nSec-WebSocket-Version: 13\r\n\r\n".encode()
)
response = b""
while b"\r\n\r\n" not in response:
    chunk = sock.recv(4096)
    if not chunk:
        sys.exit("WebRCON closed the connection")
    response += chunk
if b" 101 " not in response.split(b"\r\n", 1)[0]:
    sys.exit("WebRCON refused the connection: " + response.split(b"\r\n", 1)[0].decode())

payload = json.dumps({"Identifier": 1, "Message": command, "Name": "containify"}).encode()
mask = os.urandom(4)
header = bytes([0x81])
if len(payload) < 126:
    header += bytes([0x80 | len(payload)])
else:
    header += bytes([0x80 | 126]) + struct.pack(">H", len(payload))
sock.sendall(header + mask + bytes(b ^ mask[i % 4] for i, b in enumerate(payload)))
sock.close()
