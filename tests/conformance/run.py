#!/usr/bin/env python3
"""
Builds a conformance client for a Lime target, runs it, and compares what it logs with AIR's
recording.

Usage: run.py <client|apis> <neko|hl|cpp|html5> [--no-build] [--host HOST]

`client` is the WebSocket client, which this starts the server for; `apis` is the client of the
other classes. The logs go to run/<client|apis>-<target>.{client,server}.log. The exit code is
compare.py's: 0 when nothing differs from AIR without a listed reason.

HTML5 runs in a headless Chrome or Chromium, found on the PATH or named by CHROME.
"""
import functools, http.server, os, platform, re, shutil, signal, socket, subprocess, sys, tempfile, threading, time

HERE = os.path.dirname(os.path.abspath(__file__))
NAMES = {"client": "AirCompatConformance", "apis": "AirCompatApis"}
REFERENCES = {"client": "air-51.4.1", "apis": "air-51.4.1.apis"}
# How long a whole run may take: the WebSocket scenarios wait 2.5 s each
TIMEOUTS = {"client": 600, "apis": 300}


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    if len(args) != 2 or args[0] not in NAMES or args[1] not in ("neko", "hl", "cpp", "html5"):
        sys.exit(__doc__)
    kind, target = args
    host = sys.argv[sys.argv.index("--host") + 1] if "--host" in sys.argv else "127.0.0.1"
    project = os.path.join(HERE, kind)
    os.makedirs(os.path.join(HERE, "run"), exist_ok=True)
    prefix = os.path.join(HERE, "run", "%s-%s" % (kind, target))
    for suffix in ("client", "server"):
        if os.path.exists("%s.%s.log" % (prefix, suffix)):
            os.remove("%s.%s.log" % (prefix, suffix))

    if "--no-build" not in sys.argv:
        subprocess.run(["haxelib", "run", "lime", "build", target], cwd=project, check=True)

    server = None
    if kind == "client":
        server = subprocess.Popen([sys.executable, os.path.join(HERE, "server", "server.py"), "--transcript", prefix + ".server.log"],
                                  stdout=subprocess.DEVNULL)
        wait_for_port(8765)
    try:
        if target == "html5":
            lines = run_html5(project, kind, host)
        else:
            lines = run_native(project, kind, target, host)
    finally:
        if server:
            # The server writes a connection's last lines when the client has gone
            time.sleep(1)
            server.terminate()
            server.wait()
    with open(prefix + ".client.log", "w", encoding="utf-8") as log:
        log.write(lines)

    if "CLI|RUN|done" not in lines:
        print("The client did not finish: see %s.client.log" % prefix)
        sys.exit(2)
    compared = subprocess.run([sys.executable, os.path.join(HERE, "compare.py"), os.path.join(HERE, "reference", REFERENCES[kind]), prefix, target],
                              stdout=subprocess.PIPE, encoding="utf-8")
    report = compared.stdout.splitlines()
    same = sum(1 for line in report if line.startswith("same"))
    # Each scenario that differs, with why when it is listed; all the lines when one is not
    for line in report:
        if compared.returncode != 0 and not line.startswith("same") or line.startswith("expected"):
            print(line)
    print("%s on %s: %d scenario(s) the same as AIR; %s" % (kind, target, same, report[-1] if report else "no report"))
    sys.exit(compared.returncode)


def wait_for_port(port):
    deadline = time.time() + 15
    while time.time() < deadline:
        try:
            socket.create_connection(("127.0.0.1", port), timeout=1).close()
            return
        except OSError:
            time.sleep(0.2)
    sys.exit("The server did not start on port %d" % port)


def run_native(project, kind, target, host):
    folder = target
    if target == "cpp":
        folder = {"Linux": "linux", "Windows": "windows", "Darwin": "macos"}[platform.system()]
    directory = os.path.join(project, "bin", folder, "bin")
    executable = os.path.join(directory, NAMES[kind] + (".exe" if platform.system() == "Windows" else ""))
    command = [executable]
    # Lime's HashLink launcher takes the file to run first
    if target == "hl":
        command.append("hlboot.dat")
    if kind == "client":
        command.append(host)
    ran = subprocess.run(command, cwd=directory, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=TIMEOUTS[kind])
    return ran.stdout.decode("utf-8", "replace").replace("\r\n", "\n")


def run_html5(project, kind, host):
    chrome = os.environ.get("CHROME") or next((found for found in map(shutil.which, ("google-chrome", "chromium", "chromium-browser", "chrome")) if found), None)
    if not chrome:
        sys.exit("No Chrome or Chromium on the PATH: name one with CHROME")
    handler = functools.partial(QuietHandler, directory=os.path.join(project, "bin", "html5", "bin"))
    pages = http.server.ThreadingHTTPServer(("127.0.0.1", 0), handler)
    threading.Thread(target=pages.serve_forever, daemon=True).start()
    url = "http://127.0.0.1:%d/index.html?host=%s" % (pages.server_address[1], host)

    lines = []
    with tempfile.TemporaryDirectory() as profile:
        # The console goes to Chrome's log, on stderr
        log_path = os.path.join(profile, "chrome.log")
        with open(log_path, "wb") as log:
            browser = subprocess.Popen([chrome, "--headless=new", "--no-sandbox", "--disable-gpu", "--user-data-dir=" + os.path.join(profile, "data"),
                                        "--enable-logging=stderr", "--v=0", url], stdout=subprocess.DEVNULL, stderr=log,
                                       start_new_session=os.name == "posix")
        deadline = time.time() + TIMEOUTS[kind]
        try:
            # The page never closes: the run is over when its last line is logged
            while time.time() < deadline and browser.poll() is None:
                time.sleep(1)
                with open(log_path, encoding="utf-8", errors="replace") as log:
                    if "CLI|RUN|done" in log.read():
                        break
        finally:
            # Killed, with its processes: asked to quit, Chrome closes each WebSocket still open with
            # 1001, which the server would log where AIR's run ends with the connection
            if os.name == "posix":
                os.killpg(browser.pid, signal.SIGKILL)
            else:
                browser.kill()
            browser.wait()
            time.sleep(0.5)
        with open(log_path, encoding="utf-8", errors="replace") as log:
            for line in log:
                match = re.search(r'CONSOLE(?:\(\d+\)|:\d+)\] "(CLI\|.*)", source:', line)
                if match:
                    lines.append(match.group(1))
    pages.shutdown()
    return "\n".join(lines) + "\n"


class QuietHandler(http.server.SimpleHTTPRequestHandler):
    def log_message(self, format, *args):
        pass


if __name__ == "__main__":
    main()
