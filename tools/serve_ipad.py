#!/usr/bin/env python3
"""Serve one staged iOS app archive to one iPad on the local network."""

import argparse
import mimetypes
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path

DEPLOY_DIR = Path(__file__).resolve().parent.parent / "deploy"
ALLOWED_FILES = {
    "app.tar",
    "app.ipa",
    "hello-ios8.ipa",
    "calculator-ios8.ipa",
    "calculator-ios8.deb",
    "install.sh",
}


class Handler(BaseHTTPRequestHandler):
    ipad_ip = None

    def do_GET(self):
        if self.client_address[0] != self.ipad_ip:
            self.send_error(403, "This server only serves the configured iPad")
            return

        filename = self.path.removeprefix("/")
        if filename not in ALLOWED_FILES:
            self.send_error(404)
            return

        path = DEPLOY_DIR / filename
        if not path.is_file():
            self.send_error(404, "Deploy file is missing")
            return

        data = path.read_bytes()
        self.send_response(200)
        self.send_header("Content-Type", mimetypes.guess_type(filename)[0] or "application/octet-stream")
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, fmt, *args):
        print(f"{self.client_address[0]} - {fmt % args}", flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bind", required=True, help="Mac's local Wi-Fi IP, e.g. 10.228.116.144")
    parser.add_argument("--ipad-ip", required=True, help="Only client IP permitted to download files")
    parser.add_argument("--port", type=int, default=8765)
    args = parser.parse_args()

    Handler.ipad_ip = args.ipad_ip
    server = HTTPServer((args.bind, args.port), Handler)
    print(f"Serving {DEPLOY_DIR} on {args.bind}:{args.port}; allowed client: {args.ipad_ip}", flush=True)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("Stopping iPad transfer server", flush=True)
    finally:
        server.server_close()


if __name__ == "__main__":
    main()
