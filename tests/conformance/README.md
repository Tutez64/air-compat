# Conformance with AIR

Two clients run the same scenarios in AIR and on Lime's targets, and `compare.py` compares what they
log with AIR's recording in `reference/`:

- `client/`, for `air.net.WebSocket`, against a server;
- `apis/`, for `Digest`, `Encryption`, `ZipArchive` and `ZipEntry`, alone.

## WebSocket

One client, `client/src/Main.hx`, written against `air.net.WebSocket`, runs a list of scenarios
against `server/server.py`, which plays the server's side of each one byte by byte, misbehaving on
purpose where the scenario says so. Both log every event, exception and frame, one line each.

The client runs in AIR (under `adl`) and on Lime's targets with this library. The AIR logs are kept
in `reference/`, so a run anywhere is compared with AIR without AIR at hand:

```sh
python3 server/server.py --transcript run.server.log &
cd client && haxelib run lime build neko
bin/neko/bin/AirCompatConformance 127.0.0.1 > ../run.client.log
cd .. && python3 compare.py reference/air-51.4.1 run
```

On HashLink, Lime's launcher takes the file to run first: `bin/hl/bin/AirCompatConformance hlboot.dat 127.0.0.1`.
In a browser, the page takes the host as a query (`index.html?host=127.0.0.1`) and the client logs to
the console.

`compare.py` checks each scenario, client and server lines apart. The scenarios where the library
differs from AIR on purpose are in `divergences.txt`, with why: they are reported, not failed.

## Recording AIR

The Linux AIR runtime does not start without a commercial license, so AIR runs on Windows:

1. Build the client for AIR: `haxelib run lime build air -debug -DAIR_SDK=<AIR SDK 51.4 or later>`.
   A debug SWF, or AIR writes no trace. `air-descriptor.xml` is the application descriptor to run
   it with: AIR 51's namespace, without which `air.net.WebSocket` is not visible.
2. Copy `bin/air/bin/AirCompatConformance.swf`, `air-descriptor.xml` and a `host.txt` holding the
   server's address to a folder on the Windows machine, with `vm/run-adl.ps1`.
3. Start the server where the Windows machine can reach it (ports 8765 and 8766), with
   `--transcript air.server.log`.
4. Run `powershell -ExecutionPolicy Bypass -File run-adl.ps1 -Folder <folder> -Descriptor air-descriptor.xml`,
   which starts `adl` in the interactive session (an AIR window cannot open from an ssh session)
   and prints its output: that is `air.client.log`.

A scenario on which AIR itself crashes is marked `crashesAir` in the client: AIR skips it, the other
targets play it.

## Digest, Encryption, ZipArchive and ZipEntry

`apis/src/Main.hx` needs no server: it hashes, encrypts, and reads and writes zip archives in memory
and, where there is a file system, in a temporary folder. It logs each result, each error, and each
zip it writes record by record and field by field, so a difference shows where it is.

```sh
cd apis && haxelib run lime build neko
bin/neko/bin/AirCompatApis > ../run.client.log
cd .. && python3 compare.py reference/air-51.4.1.apis run neko
```

The target's name, last, adds `divergences-<target>.txt`: Neko's and HashLink's `Date` hold fewer
years than AIR's, only C++ sets an extracted file's modification time, and a browser has no file
system. For AIR, the steps above apply with `apis/`: `apis/air-descriptor.xml`, no server, no
`host.txt`. `adl`'s output is UTF-8: copy the file `run-adl.ps1` writes rather than what it prints
over ssh, which the console turns into its code page.

The scenarios that crash AIR come last, each marked `crashesAir` (a crash ends the run): an empty
archive, `findEntry(null)`, and the like. In `apis/externs` are the declarations of AIR's classes
for the AIR build, which Lime does not have.
