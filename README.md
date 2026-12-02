# air-compat

The APIs AIR added after AIR 31, for OpenFL's other targets.

OpenFL keeps its API in line with AIR 31. Harman's AIR has added to it since, mostly in its own
`air.*` package: `air.net.WebSocket`, `air.utils.ZipArchive`, `air.security.Digest` and others.
This library provides that package as AIR has it, on Lime's native targets and HTML5, so code
written for AIR 50 and later builds there unchanged. In AIR itself, the runtime's classes apply and
the library adds nothing.

So far: `air.net.WebSocket` (AIR 51), the client side.

## Use

```xml
<haxelib name="air-compat" />
```

```haxe
import air.net.WebSocket;
import aircompat.WebSocketEvent;

var socket = new WebSocket();
socket.addEventListener(Event.CONNECT, function(_) socket.sendMessage(WebSocket.fmtTEXT, "hello"));
socket.addEventListener(WebSocketEvent.DATA, function(e:WebSocketEvent) trace(e.stringData));
socket.connect("wss://example.com/chat");
```

AIR's event class is `flash.events.WebSocketEvent`, in a package OpenFL maps to its own, so the
library has its own, `aircompat.WebSocketEvent`, with the same members and event type. In AIR, that
name is the runtime's class: code importing it builds on every target. Code that listens by the
type's name (`"websocketData"`) needs no import.

Requires Lime 8.4 or later (`lime.net.WebSocket`) and Haxe 4.

## How close to AIR

`air.net.WebSocket` behaves as AIR 51.4 does, as `tests/conformance` checks against a recording of
AIR itself: the same events in the same order (no `close` after `close()`, `close` after a refused
upgrade), the same errors with the same numbers (`IOError` #2002 once closed, `ArgumentError` #1508
for data that is neither a `String` nor a `ByteArray`, #2147 for a URL that is not `ws://` or
`wss://`, `IllegalOperationError` #2082 when already connected), `closeReason`, `protocol`, and the
cancelable `certificateError` that connects again without checking the certificate when its
default is prevented.

Where they differ, `tests/conformance/divergences.txt` says why. Mostly, AIR's own faults are not
reproduced (a text message that is not ASCII never arrives in AIR, a close frame without a code
throws from the runtime, `close()` before `connect()` crashes it), protocol errors AIR lets through
close the connection as RFC 6455 has it, and a pong nobody asked for needs a Lime whose WebSocket
has `pong()`, which Lime 8.4.0 does not.

Not available: `startServer`, which serves WebSocket over a socket a `ServerSocket` accepted.

## Tests

See [tests/conformance](tests/conformance/README.md).

## License

MIT
