#!/usr/bin/env python3
"""Local CORS proxy for Odoo (https://odoo66.duckdns.org:8066) and Zalo OA APIs."""

from http.server import BaseHTTPRequestHandler, HTTPServer
import urllib.request
import urllib.error

ODOO_TARGET = "https://odoo66.duckdns.org:8066"
ZALO_OPENAPI_TARGET = "https://openapi.zalo.me"
ZALO_OAUTH_TARGET = "https://oauth.zaloapp.com"
PORT = 8063


class LocalCorsProxyHandler(BaseHTTPRequestHandler):
    def _send_cors_headers(self):
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
        self.send_header(
            "Access-Control-Allow-Headers",
            "Content-Type, Authorization, access_token, secret_key",
        )
        self.send_header("Access-Control-Max-Age", "86400")

    def _resolve_target(self):
        if self.path.startswith("/zalo-api/"):
            return ZALO_OPENAPI_TARGET + self.path[len("/zalo-api") :]
        if self.path.startswith("/zalo-oauth/"):
            return ZALO_OAUTH_TARGET + self.path[len("/zalo-oauth") :]
        return ODOO_TARGET + self.path

    def _forward(self, method: str):
        target_url = self._resolve_target()
        length = int(self.headers.get("Content-Length", 0))
        body = self.rfile.read(length) if length > 0 else None

        headers = {}
        for h in ("Content-Type", "access_token", "secret_key", "Authorization"):
            val = self.headers.get(h)
            if val:
                headers[h] = val

        req = urllib.request.Request(
            target_url,
            data=body,
            headers=headers,
            method=method,
        )
        try:
            with urllib.request.urlopen(req, timeout=25) as resp:
                data = resp.read()
                self.send_response(resp.status)
                self._send_cors_headers()
                self.send_header(
                    "Content-Type",
                    resp.headers.get("Content-Type", "application/json"),
                )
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

    def do_OPTIONS(self):
        self.send_response(204)
        self._send_cors_headers()
        self.end_headers()

    def do_GET(self):
        self._forward("GET")

    def do_POST(self):
        self._forward("POST")


if __name__ == "__main__":
    print(
        f"Local CORS proxy running at http://localhost:{PORT}\n"
        f"  Odoo:  {ODOO_TARGET}\n"
        f"  Zalo:  /zalo-api -> {ZALO_OPENAPI_TARGET} | /zalo-oauth -> {ZALO_OAUTH_TARGET}"
    )
    HTTPServer(("0.0.0.0", PORT), LocalCorsProxyHandler).serve_forever()
