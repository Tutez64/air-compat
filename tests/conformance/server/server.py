#!/usr/bin/env python3
"""
The server side of the conformance scenarios for air.net.WebSocket.

Each scenario is a path (`ws://host:8765/<scenario>`): the server plays its side byte by byte, so
it can also misbehave on purpose (fragments, a dropped connection, a broken handshake), which a
WebSocket library would not let it do. Everything it receives goes to a transcript, one line per
event, which the conformance run compares along with the client's.

Ports: 8765 plain, 8766 TLS with a self-signed certificate (made on first start, in this folder).

Usage: server.py [--transcript FILE]
"""

import asyncio
import base64
import hashlib
import os
import ssl
import struct
import subprocess
import sys

GUID = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"
HERE = os.path.dirname(os.path.abspath(__file__))
PLAIN_PORT = 8765
TLS_PORT = 8766

transcript = None


def log(scenario, text):
    line = "SRV|%s|%s" % (scenario, text)
    print(line, flush=True)
    if transcript:
        transcript.write(line + "\n")
        transcript.flush()


def describe(payload, limit=24):
    """A payload as its length and its first bytes, the same way the client logs data."""
    head = payload[:limit].hex()
    return "len=%d hex=%s%s" % (len(payload), head, "…" if len(payload) > limit else "")


class Conn:
    def __init__(self, scenario, reader, writer, headers):
        self.scenario = scenario
        self.reader = reader
        self.writer = writer
        self.headers = headers
        self.close_sent = False

    def log(self, text):
        log(self.scenario, text)

    async def handshake(self, status="101 Switching Protocols", protocol=None, upgrade=True,
                        accept=True, extra=""):
        key = self.headers.get("sec-websocket-key", "")
        digest = base64.b64encode(hashlib.sha1((key + GUID).encode()).digest()).decode()
        lines = ["HTTP/1.1 " + status]
        if status.startswith("101"):
            if upgrade:
                lines.append("Upgrade: websocket")
            lines.append("Connection: Upgrade")
            lines.append("Sec-WebSocket-Accept: " + (digest if accept else "AAAAAAAAAAAAAAAAAAAAAAAAAAA="))
            if protocol:
                lines.append("Sec-WebSocket-Protocol: " + protocol)
        else:
            lines.append("Content-Length: 0")
            lines.append("Connection: close")
        self.writer.write(("\r\n".join(lines) + "\r\n" + extra + "\r\n").encode())
        await self.writer.drain()

    def frame(self, opcode, payload=b"", fin=True, rsv=0, mask=False):
        first = (0x80 if fin else 0) | (rsv << 4) | opcode
        length = len(payload)
        header = bytes([first])
        maskbit = 0x80 if mask else 0
        if length < 126:
            header += bytes([maskbit | length])
        elif length < 65536:
            header += bytes([maskbit | 126]) + struct.pack(">H", length)
        else:
            header += bytes([maskbit | 127]) + struct.pack(">Q", length)
        if mask:
            key = b"\x01\x02\x03\x04"
            payload = bytes(b ^ key[i % 4] for i, b in enumerate(payload))
            header += key
        self.writer.write(header + payload)

    async def send(self, opcode, payload=b"", **kwargs):
        self.frame(opcode, payload, **kwargs)
        await self.writer.drain()

    async def close_frame(self, code=None, reason=b""):
        payload = b"" if code is None else struct.pack(">H", code) + reason
        self.close_sent = True
        await self.send(8, payload)

    async def read_frame(self):
        """The next frame from the client, unmasked: (fin, opcode, masked, payload), or None at the end."""
        try:
            head = await self.reader.readexactly(2)
            fin = bool(head[0] & 0x80)
            opcode = head[0] & 0x0F
            masked = bool(head[1] & 0x80)
            length = head[1] & 0x7F
            if length == 126:
                length = struct.unpack(">H", await self.reader.readexactly(2))[0]
            elif length == 127:
                length = struct.unpack(">Q", await self.reader.readexactly(8))[0]
            key = await self.reader.readexactly(4) if masked else b""
            payload = await self.reader.readexactly(length)
            if masked:
                payload = bytes(b ^ key[i % 4] for i, b in enumerate(payload))
            return fin, opcode, masked, payload
        except (asyncio.IncompleteReadError, ConnectionError):
            return None

    async def serve(self, echo=True, close_after=None):
        """
        Reads the client's frames until it closes: echoes text and binary, answers a ping with a
        pong, and answers a close with a close. Logs each frame. `close_after` closes the TCP
        connection after that many messages.
        """
        messages = 0
        pending = None  # opcode and data of a fragmented message being received
        while True:
            frame = await self.read_frame()
            if frame is None:
                self.log("eof")
                return
            fin, opcode, masked, payload = frame
            name = {0: "cont", 1: "text", 2: "binary", 8: "close", 9: "ping", 10: "pong"}.get(opcode, "op%d" % opcode)
            if opcode == 8:
                code = struct.unpack(">H", payload[:2])[0] if len(payload) >= 2 else None
                self.log("recv close masked=%s code=%s reason=%r" % (masked, code, payload[2:].decode("utf-8", "replace")))
                # The answer to the client's close, unless this close is the answer to the server's
                if not self.close_sent:
                    await self.close_frame(code)
                self.writer.close()
                return
            text = payload.decode("utf-8", "replace") if opcode == 1 else None
            self.log("recv %s fin=%s masked=%s %s%s" % (name, fin, masked, describe(payload),
                                                        " text=%r" % text[:40] if text is not None else ""))
            if opcode == 9:
                await self.send(10, payload)
                continue
            if opcode in (1, 2) and not fin:
                pending = (opcode, payload)
                continue
            if opcode == 0 and pending is not None:
                pending = (pending[0], pending[1] + payload)
                if not fin:
                    continue
                opcode, payload = pending
                pending = None
            if opcode in (1, 2) and echo:
                await self.send(opcode, payload)
            messages += 1
            if close_after is not None and messages >= close_after:
                self.writer.close()
                return


def pattern(n):
    return bytes(i % 251 for i in range(n))


async def scenario(conn, name):
    """Plays one scenario's server side."""
    h = conn.handshake
    s = conn.send

    if name in ("echo", "client-ping", "client-pong", "client-close", "client-close-code", "send-types",
                "send-before-connect", "close-before-connect", "close-unconnected", "send-after-close", "big", "sizes",
                "tls-reject", "tls-accept"):
        await h()
        await conn.serve()
    elif name == "server-text":
        await h()
        await s(1, "héllo 🎉".encode())
        await conn.serve()
    elif name == "server-text-empty":
        await h()
        await s(1, b"")
        await conn.serve()
    elif name == "server-binary":
        await h()
        await s(2, bytes(range(256)))
        await conn.serve()
    elif name == "server-sizes":
        await h()
        for n in (125, 126, 65535, 65536):
            await s(2, pattern(n))
        await conn.serve()
    elif name == "server-fragmented":
        await h()
        await s(1, b"frag", fin=False)
        await s(0, b"men", fin=False)
        await s(0, b"ted", fin=True)
        await s(2, b"\x01\x02", fin=False)
        await s(9, b"mid")
        await s(0, b"\x03\x04", fin=True)
        await conn.serve()
    elif name == "server-ping":
        await h()
        await s(9, b"abc")
        await conn.serve()
    elif name == "server-pong":
        await h()
        await s(10, b"zzz")
        await conn.serve()
    elif name == "server-close":
        await h()
        await conn.close_frame(4001, b"bye")
        await conn.serve()
    elif name == "server-close-empty":
        await h()
        await conn.close_frame()
        await conn.serve()
    elif name == "server-drop":
        await h()
        await asyncio.sleep(0.3)
        conn.writer.close()
    elif name == "server-drop-mid-message":
        await h()
        await s(1, b"half", fin=False)
        await asyncio.sleep(0.3)
        conn.writer.close()
    elif name == "reject-400":
        await h(status="400 Bad Request")
        conn.writer.close()
    elif name == "reject-no-upgrade":
        await h(upgrade=False)
        await conn.serve()
    elif name == "reject-bad-accept":
        await h(accept=False)
        await conn.serve()
    elif name == "subprotocol":
        offered = conn.headers.get("sec-websocket-protocol")
        conn.log("offered protocols %r" % offered)
        await h(protocol="chat.v1")
        await conn.serve()
    elif name == "subprotocol-none":
        conn.log("offered protocols %r" % conn.headers.get("sec-websocket-protocol"))
        await h()
        await conn.serve()
    elif name == "subprotocol-unoffered":
        conn.log("offered protocols %r" % conn.headers.get("sec-websocket-protocol"))
        await h(protocol="other")
        await conn.serve()
    elif name == "server-masked":
        await h()
        await s(1, b"masked", mask=True)
        await conn.serve()
    elif name == "server-bad-opcode":
        await h()
        await s(3, b"x")
        await conn.serve()
    elif name == "server-bad-utf8":
        await h()
        await s(1, b"\xff\xfe\xfd")
        await conn.serve()
    elif name == "server-rsv":
        await h()
        await s(1, b"rsv", rsv=4)
        await conn.serve()
    elif name == "server-ping-too-long":
        await h()
        await s(9, b"p" * 126)
        await conn.serve()
    else:
        conn.log("unknown scenario")
        await h(status="404 Not Found")
        conn.writer.close()


async def handle(reader, writer, tls):
    try:
        request = await reader.readuntil(b"\r\n\r\n")
    except (asyncio.IncompleteReadError, asyncio.LimitOverrunError, ConnectionError):
        writer.close()
        return
    lines = request.decode("latin-1").split("\r\n")
    method, path, _ = (lines[0].split(" ") + ["", ""])[:3]
    headers = {}
    for line in lines[1:]:
        if ":" in line:
            k, v = line.split(":", 1)
            headers[k.strip().lower()] = v.strip()
    name = path.lstrip("/").split("?")[0] or "echo"
    conn = Conn(name, reader, writer, headers)
    conn.log("connect tls=%s request=%s %s" % (tls, method, path))
    conn.log("headers upgrade=%r connection=%r version=%r protocol=%r" % (
        headers.get("upgrade"), headers.get("connection"), headers.get("sec-websocket-version"),
        headers.get("sec-websocket-protocol")))
    conn.log("origin %r" % headers.get("origin"))
    try:
        await scenario(conn, name)
    except ConnectionError as e:
        conn.log("connection error %s" % type(e).__name__)
    finally:
        writer.close()


def tls_context():
    cert = os.path.join(HERE, "selfsigned.pem")
    key = os.path.join(HERE, "selfsigned.key")
    if not os.path.exists(cert):
        subprocess.run(["openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "3650",
                        "-subj", "/CN=air-compat-selfsigned", "-keyout", key, "-out", cert],
                       check=True, capture_output=True)
    context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    context.load_cert_chain(cert, key)
    return context


async def main():
    global transcript
    if "--transcript" in sys.argv:
        transcript = open(sys.argv[sys.argv.index("--transcript") + 1], "w")
    plain = await asyncio.start_server(lambda r, w: handle(r, w, False), "0.0.0.0", PLAIN_PORT)
    secure = await asyncio.start_server(lambda r, w: handle(r, w, True), "0.0.0.0", TLS_PORT, ssl=tls_context())
    print("listening on %d and %d (TLS)" % (PLAIN_PORT, TLS_PORT), flush=True)
    async with plain, secure:
        await asyncio.gather(plain.serve_forever(), secure.serve_forever())


if __name__ == "__main__":
    asyncio.run(main())
