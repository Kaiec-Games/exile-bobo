"""Download page for the Android version in the local network. Started by share.sh, needs nothing but Python 3.9.
Serves only the files listed in FILES and the APKs of the current version, nothing else from this folder."""
import pathlib, re, shutil, socket, subprocess, sys
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

ROOT = pathlib.Path(__file__).resolve().parent.parent
PORT = int(sys.argv[1]) if len(sys.argv) > 1 else 8470
VERSION = re.search(r'config/version="(.*)"', (ROOT / "project.godot").read_text()).group(1)
APKS = {"/Exile-Dodo.apk": ROOT / f"dist/Exile-Dodo-{VERSION}-Android.apk",
        "/Exile-Dodo-arm64.apk": ROOT / f"dist/Exile-Dodo-{VERSION}-Android-arm64.apk"}
FILES = {"/icon.png": "art/icon.png", "/hero.jpg": "store/page/hero.jpg", "/logo.png": "store/steam/logo.png",
         "/fredoka.ttf": "fonts/fredoka.ttf", "/luckiest_guy.ttf": "fonts/luckiest_guy.ttf",
         **{f"/shot{i}.jpg": f"store/page/shot{i}.jpg" for i in range(1, 7)}}
TYPES = {".png": "image/png", ".jpg": "image/jpeg", ".ttf": "font/ttf", ".apk": "application/vnd.android.package-archive"}


def address():
    """The Mac's address in the local network, asked anew each time because it can change."""
    for port in ("en0", "en1", "en2", "en3", "en4", "en5", "en6", "en7"):
        ip = subprocess.run(["ipconfig", "getifaddr", port], capture_output=True, text=True).stdout.strip()
        if ip and not ip.startswith("169.254."):
            return ip
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        s.connect(("192.0.2.1", 9))  # sends nothing, only picks the way out
        return s.getsockname()[0]
    except OSError:
        return "127.0.0.1"
    finally:
        s.close()


def qr(text):
    """QR code as rows of booleans: always version 3 (29 x 29), level M, mask 0. Enough for 42 characters."""
    data = text.encode()
    assert len(data) <= 42, "address too long for the QR code"
    bits = "0100" + f"{len(data):08b}" + "".join(f"{b:08b}" for b in data) + "0000"
    words = [int(bits[i:i + 8], 2) for i in range(0, len(bits), 8)]
    words += [(0xEC, 0x11)[i % 2] for i in range(44 - len(words))]
    # Reed-Solomon, 26 check words
    exp, x = [], 1
    for _ in range(255):
        exp.append(x)
        x = x << 1 ^ (0x11D if x & 128 else 0)
    log = {v: i for i, v in enumerate(exp)}
    mul = lambda a, b: exp[(log[a] + log[b]) % 255] if a and b else 0
    gen = [1]
    for i in range(26):
        gen = [a ^ mul(b, exp[i]) for a, b in zip(gen + [0], [0] + gen)]
    rest = words + [0] * 26
    for i in range(44):
        lead = rest[i]
        for j, g in enumerate(gen):
            rest[i + j] ^= mul(g, lead)
    stream = "".join(f"{w:08b}" for w in words + rest[44:]) + "0" * 7
    n = 29
    m = [[None] * n for _ in range(n)]
    for r0, c0 in ((0, 0), (0, n - 7), (n - 7, 0)):
        for r in range(-1, 8):
            for c in range(-1, 8):
                if 0 <= r0 + r < n and 0 <= c0 + c < n:
                    ring = max(abs(r - 3), abs(c - 3))
                    m[r0 + r][c0 + c] = ring in (0, 1, 3)
    for r in range(-2, 3):
        for c in range(-2, 3):
            m[22 + r][22 + c] = max(abs(r), abs(c)) != 1
    for i in range(8, n - 8):
        m[6][i] = m[i][6] = i % 2 == 0
    form = [b == "1" for b in "101010000010010"]  # level M, mask 0
    one = [(8, 0), (8, 1), (8, 2), (8, 3), (8, 4), (8, 5), (8, 7), (8, 8), (7, 8), (5, 8), (4, 8), (3, 8), (2, 8), (1, 8), (0, 8)]
    two = [(n - 1 - i, 8) for i in range(7)] + [(8, n - 8 + i) for i in range(8)]
    for where in (one, two):
        for (r, c), b in zip(where, form):
            m[r][c] = b
    m[n - 8][8] = True
    todo, up = iter(stream), True
    for right in (28, 26, 24, 22, 20, 18, 16, 14, 12, 10, 8, 5, 3, 1):
        for r in (range(n - 1, -1, -1) if up else range(n)):
            for c in (right, right - 1):
                if m[r][c] is None:
                    m[r][c] = (next(todo) == "1") ^ ((r + c) % 2 == 0)
        up = not up
    return m


def qr_svg(text):
    path = "".join(f"M{c + 4} {r + 4}h1v1h-1z" for r, row in enumerate(qr(text)) for c, on in enumerate(row) if on)
    return f'<svg viewBox="0 0 37 37" role="img" aria-label="QR: {text}" shape-rendering="crispEdges"><rect width="37" height="37" fill="#fff"/><path d="{path}" fill="#14233f"/></svg>'


def page(languages):
    url = f"http://{address()}:{PORT}/"
    first = re.match(r"\s*([a-z]{2})", languages.lower())
    lang = "de" if first and first.group(1) == "de" else "en"
    html = (ROOT / "store/page/index.html").read_text()
    if not APKS["/Exile-Dodo-arm64.apk"].exists():
        html = re.sub(r"<!--small-->.*?<!--/small-->", "", html, flags=re.S)
    size = lambda p: str(round(APKS[p].stat().st_size / 1e6)) if APKS[p].exists() else "–"
    for key, value in {"LANG": lang, "VERSION": VERSION, "URL": url, "QR": qr_svg(url),
                       "SIZE": size("/Exile-Dodo.apk"), "SMALL": size("/Exile-Dodo-arm64.apk")}.items():
        html = html.replace("{{" + key + "}}", value)
    return html.encode()


class Page(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    timeout = 60

    def do_HEAD(self): self.do_GET()

    def do_GET(self):
        path = self.path.split("?")[0]
        if path == "/":
            body = page(self.headers.get("Accept-Language", ""))
            self.head(200, "text/html; charset=utf-8", len(body))
            if self.command == "GET": self.wfile.write(body)
            return
        file = APKS.get(path) or (ROOT / FILES[path] if path in FILES else None)
        if file is None or not file.exists():
            return self.head(404, "text/plain", 0)
        self.head(200, TYPES[file.suffix], file.stat().st_size, file.name if file.suffix == ".apk" else "")
        if self.command == "GET":
            with file.open("rb") as f: shutil.copyfileobj(f, self.wfile, 1 << 20)
            if file.suffix == ".apk": print(f"{file.name} -> {self.client_address[0]}", flush=True)

    def head(self, code, kind, length, download=""):
        self.send_response(code)
        self.send_header("Content-Type", kind)
        self.send_header("Content-Length", str(length))
        self.send_header("Cache-Control", "no-cache")
        if download: self.send_header("Content-Disposition", f'attachment; filename="{download}"')
        self.end_headers()

    def log_message(self, *_): pass


class Server(ThreadingHTTPServer):
    daemon_threads = True

    def handle_error(self, request, client):
        if not isinstance(sys.exc_info()[1], OSError): super().handle_error(request, client)  # a phone that leaves is no error


if __name__ == "__main__":
    if not APKS["/Exile-Dodo.apk"].exists():
        sys.exit(f"dist/Exile-Dodo-{VERSION}-Android.apk is missing, run ./build.sh Android first")
    try:
        server = Server(("", PORT), Page)
    except OSError as e:
        sys.exit(f"Port {PORT} cannot be used ({e.strerror}). Already running? Otherwise: ./share.sh 8471")
    print(f"Exile Dodo {VERSION}: http://{address()}:{PORT}/   (Ctrl+C ends it)", flush=True)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
