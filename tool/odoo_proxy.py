#!/usr/bin/env python3
"""Local CORS proxy forwarding http://localhost:8063 -> http://42.1.111.50:8066."""

from http.server import BaseHTTPRequestHandler, HTTPServer
import urllib.request
import urllib.error

TARGET = "http://42.1.111.50:8066"
PORT = 8063


class OdooProxyHandler(BaseHTTPRequestHandler):
    def _send_cors_headers(self):
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
        self.send_header("Access-Control-Allow-Headers", "Content-Type, Authorization")

    def do_OPTIONS(self):
        self.send_response(204)
        self._send_cors_headers()
        self.end_headers()

    def do_POST(self):
        length = int(self.headers.get("Content-Length", 0))
        body = self.rfile.read(length) if length > 0 else b""
        req = urllib.request.Request(
            f"{TARGET}{self.path}",
            data=body,
            headers={"Content-Type": self.headers.get("Content-Type", "application/json")},
            method="POST",
        )
        try:
            with urllib.request.urlopen(req, timeout=20) as resp:
                data = resp.read()
                self.send_response(resp.status)
                self._send_cors_headers()
                self.send_header("Content-Type", resp.headers.get("Content-Type", "application/json"))
                self.end_headers()
                self.wfile.write(data)
        except urllib.error.HTTPError as err:
            data = err.read()
            self.send_response(err.code)
            self._send_cors_headers()
            self.send_header("Content-Type", "application/json")
            self.end_headers()
            self.wfile.write(data)
        except Exception as exc:
            self.send_response(502)
            self._send_cors_headers()
            self.send_header("Content-Type", "application/json")
            self.end_headers()
            self.wfile.write(f'{{"error": "{exc}"}}'.encode("utf-8"))


if __name__ == "__main__":
    print(f"Odoo CORS proxy running at http://localhost:{PORT} -> {TARGET}")
    HTTPServer(("127.0.0.1", PORT), OdooProxyHandler).serve_forever()
