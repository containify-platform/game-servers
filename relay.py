"""Relays IPv6 to a game server that only listens on IPv4.

Containify delivers players' traffic to replicas over IPv6, so a server bound
to 0.0.0.0 never sees it. This listens on [::]:port (IPv6 only, so it doesn't
clash with the server's IPv4 socket) and forwards each player to
127.0.0.1:port from a socket of their own, bound to a loopback address made
from the player's IPv4 address (Containify's ingress embeds it in the last 32
bits): a.b.c.d is seen as 127.b.c.d, so per-IP limits and bans keep working.

    python3 relay.py --udp 2456,2457 --tcp 28016
"""

import argparse
import asyncio
import socket
import time

UDP_IDLE = 180


def loopback_for(addr: tuple) -> str:
    """127.b.c.d for a player at a.b.c.d (the last 32 bits of their IPv6 address)."""
    try:
        packed = socket.inet_pton(socket.AF_INET6, addr[0].split("%")[0])
    except OSError:
        return "127.0.0.1"
    b, c, d = packed[13], packed[14], packed[15]
    if (b, c, d) in ((0, 0, 0), (255, 255, 255)):
        return "127.0.0.1"
    return f"127.{b}.{c}.{d}"


class UdpRelay:
    def __init__(self, loop: asyncio.AbstractEventLoop, port: int):
        self.loop = loop
        self.port = port
        self.listener = socket.socket(socket.AF_INET6, socket.SOCK_DGRAM)
        self.listener.setsockopt(socket.IPPROTO_IPV6, socket.IPV6_V6ONLY, 1)
        self.listener.setblocking(False)
        self.listener.bind(("::", port))
        self.peers: dict[tuple, tuple[socket.socket, float]] = {}
        loop.add_reader(self.listener, self.from_player)

    def from_player(self) -> None:
        while True:
            try:
                data, addr = self.listener.recvfrom(65535)
            except BlockingIOError:
                return
            peer = self.peers.get(addr)
            if peer is None:
                upstream = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
                upstream.setblocking(False)
                try:
                    upstream.bind((loopback_for(addr), 0))
                except OSError:
                    pass
                upstream.connect(("127.0.0.1", self.port))
                self.loop.add_reader(upstream, self.from_server, addr, upstream)
                sock = upstream
            else:
                sock = peer[0]
            self.peers[addr] = (sock, time.monotonic())
            try:
                sock.send(data)
            except OSError:
                pass  # the server isn't up yet

    def from_server(self, addr: tuple, upstream: socket.socket) -> None:
        while True:
            try:
                data = upstream.recv(65535)
            except (BlockingIOError, ConnectionRefusedError):
                return
            try:
                self.listener.sendto(data, addr)
            except OSError:
                return

    def expire(self) -> None:
        now = time.monotonic()
        for addr, (sock, seen) in list(self.peers.items()):
            if now - seen > UDP_IDLE:
                self.loop.remove_reader(sock)
                sock.close()
                del self.peers[addr]


async def pipe(reader: asyncio.StreamReader, writer: asyncio.StreamWriter) -> None:
    try:
        while data := await reader.read(65536):
            writer.write(data)
            await writer.drain()
    except OSError:
        pass
    finally:
        writer.close()


def tcp_handler(port: int):
    async def handle(reader: asyncio.StreamReader, writer: asyncio.StreamWriter) -> None:
        try:
            peer = writer.get_extra_info("peername")
            up_reader, up_writer = await asyncio.open_connection("127.0.0.1", port, local_addr=(loopback_for(peer), 0))
        except OSError:
            writer.close()
            return
        await asyncio.gather(pipe(reader, up_writer), pipe(up_reader, writer))

    return handle


def ports(s: str) -> list[int]:
    return [int(p) for p in s.split(",") if p.strip()]


async def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--udp", default="")
    parser.add_argument("--tcp", default="")
    args = parser.parse_args()
    loop = asyncio.get_running_loop()
    udp = [UdpRelay(loop, p) for p in ports(args.udp)]
    for p in ports(args.tcp):
        sock = socket.socket(socket.AF_INET6, socket.SOCK_STREAM)
        sock.setsockopt(socket.IPPROTO_IPV6, socket.IPV6_V6ONLY, 1)
        sock.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        sock.bind(("::", p))
        await asyncio.start_server(tcp_handler(p), sock=sock)
    print(f"[relay] IPv6 -> 127.0.0.1: udp {args.udp or '-'}, tcp {args.tcp or '-'}", flush=True)
    while True:
        await asyncio.sleep(30)
        for r in udp:
            r.expire()


asyncio.run(main())
