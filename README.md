# air-compat

The APIs AIR added after AIR 32, for OpenFL's other targets.

OpenFL keeps its API in line with AIR 32. Harman's AIR has added to it since, mostly in its own
`air.*` package: `air.net.WebSocket`, `air.utils.ZipArchive`, `air.security.Digest` and others.
This library provides that package as AIR has it, on Lime's native targets and HTML5, so code
written for AIR 50 and later builds there unchanged. In AIR itself, the runtime's classes apply and
the library adds nothing.

So far:

- `air.net.WebSocket` (AIR 51), the client side;
- `air.security.Digest` (AIR 50): MD5, SHA-1, SHA-256 and SHA-512;
- `air.security.Encryption` (AIR 51): AES-CBC, and secure random bytes;
- `air.utils.ZipArchive` and `air.utils.ZipEntry` (AIR 51): zip archives in memory and, on targets
  with a file system, in files and folders.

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

```haxe
import air.security.Digest;
import air.utils.ZipArchive;

var hash = Digest.hash(Digest.SHA256, bytes);
var archive = ZipArchive.loadFromByteArray(zipBytes);
var data = archive.findEntry("readme.txt").data;
data.position = 0;
var text = data.readUTFBytes(data.length);
```

Requires Haxe 4, and Lime 8.3 with OpenFL 9.5 or later. `air.net.WebSocket` is over
`lime.net.WebSocket`, which comes with Lime 8.4: until lib.haxe.org has it, that is its release
candidate, whose haxelib package is on [Lime's releases](https://github.com/openfl/lime/releases)
(`haxelib install lime-8.4.0-rc.1-haxelib.zip`).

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

`Digest`, `Encryption`, `ZipArchive` and `ZipEntry` behave as AIR 51.4's do, as `tests/conformance`
checks the same way: the same digests, ciphertexts and errors (`ArgumentError` #1508 for an
algorithm AIR does not know, or a key, a vector or data of a length AES-CBC without padding cannot
take); the same entries, names, flags and dates read from an archive, and the same bytes written
(zlib's deflate, as AIR's); the same errors from files and folders, in the same order. Where AIR
fails, the library does what the format has it instead, as `divergences.txt` lists:

- AIR writes a zip entry's time in UTC and reads it back as local time: the library writes local
  time, as zip tools do;
- AIR writes an empty deflated entry (a folder, an empty file) without its final block, which zip
  readers fail on, AIR included: the library writes it;
- `ZipEntry.clone()` returns null in AIR: here it returns a copy;
- AIR crashes on an empty archive, on `findEntry(null)` and a few others: the library throws or
  returns as for the nearest case AIR handles;
- on Windows, AIR extracts no file whose name is not ASCII: the library does;
- `addFilesAsync` throws `IllegalOperationError` #2014 in AIR, then works: here it only works.

`Digest` writes through OpenFL's `ByteArray`, which writes UTF-8 whatever `writeMultiByte`'s
character set, and AMF0 arrays as strict arrays. `Encryption.getRandomBytes` takes the system's
secure generator: `crypto.getRandomValues` in a browser, `/dev/urandom` on Linux and macOS, and
`BCryptGenRandom` on Windows with the C++ target only (Neko and HashLink on Windows throw), as tried
on Windows 10. Only the C++ target sets the modification times of extracted files: Haxe's standard
library cannot.

AIR's behaviour is recorded on Windows. Elsewhere, a folder's files are taken in the order Windows
lists them, and their Unix permissions come from the file system.

## What is not there

- `air.net.WebSocket.startServer`, which serves WebSocket over a socket a `ServerSocket` accepted:
  Lime's WebSocket is a client.
- `ZipArchive.addFilesAsync` and `extractFilesAsync` do their work on the main thread, at the next
  frame: a large folder blocks until it is done. No `progress` event is dispatched (AIR dispatched
  none for the small archives recorded). `followLinks` is ignored. Zip64 archives (over 4 GB or
  65,535 entries) and encrypted entries are not read.
- `TimeZone` (AIR 50): neither Haxe nor Lime has a time zone database, so each target would need
  its own source (the system's zoneinfo files, Windows' zones under other names, `Intl` in a
  browser), with names translated by the system. `Date.localTimeZone`, which in AIR changes how every
  `Date` reads, cannot be added to Haxe's `Date`.
- `air.system.License` (AIR 51), which reads the AIR developer's license from Harman: outside AIR
  there is none, and made-up values could mislead code that checks it.
- What AIR added to classes OpenFL already has (`ByteArray.toBase64`, `Socket.tcpNoDelay`,
  `Point.addToOutput` and the other `...ToOutput` functions, `Array.includes`,
  `BitmapData.decode`, `Font.registerFontFromByteArray`...): those belong in OpenFL, not in a
  package of their own.

## Tests

See [tests/conformance](tests/conformance/README.md). Each push runs them (`.github/workflows/test.yml`):
the other classes on Neko, HashLink, C++ and HTML5 with the Lime and OpenFL lib.haxe.org has, the
WebSocket on Neko, HashLink and HTML5 with Lime 8.4's release candidate, and a project built from
the haxelib package.

## Releasing

Set `version` and `releasenote` in `haxelib.json`, then push a tag `vX.Y.Z` of that version:
`.github/workflows/release.yml` runs the tests, submits the package to lib.haxe.org with the
`HAXELIB_PASSWORD` secret, and attaches it to a GitHub release.

## License

MIT
