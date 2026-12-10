"""Optional SetWise public profile service. Run behind an HTTPS reverse proxy."""
import argparse
from contextlib import closing
from hashlib import sha256
from html import escape
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import re
import sqlite3
from urllib.parse import urlsplit

TOKEN = re.compile(r"Bearer ([A-Za-z0-9_-]{43})")
PROFILE = re.compile(r"/p/([0-9a-f]{32})")
COUNTS = {"workouts": "Workouts", "sets": "Sets", "streak": "Streak days",
          "longest": "Best streak"}


class Profiles(BaseHTTPRequestHandler):
    def reply(self, status, body=b"", kind="text/plain; charset=utf-8"):
        self.send_response(status)
        self.send_header("Content-Type", kind)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Access-Control-Allow-Methods", "GET, PUT, DELETE, OPTIONS")
        self.send_header("Access-Control-Allow-Headers", "Authorization, Content-Type")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.end_headers()
        if body:
            self.wfile.write(body)

    def do_OPTIONS(self):
        self.reply(204)

    def profile_id(self):
        if urlsplit(self.path).path != "/api/profile":
            self.reply(404)
            return None
        credential = TOKEN.fullmatch(self.headers.get("Authorization", ""))
        if credential is None:
            self.reply(403)
            return None
        return sha256(credential[1].encode("ascii")).hexdigest()[:32]

    def do_PUT(self):
        profile_id = self.profile_id()
        if not profile_id:
            return
        try:
            size = int(self.headers.get("Content-Length", "0"))
            if not 1 <= size <= 2048:
                raise ValueError
            value = json.loads(self.rfile.read(size))
            if not isinstance(value, dict) or value.keys() != {"name", *COUNTS}:
                raise ValueError
            name = value["name"]
            if not isinstance(name, str) or not 1 <= len(name.strip()) <= 40:
                raise ValueError
            if any(type(value[key]) is not int or not 0 <= value[key] <= 10**9
                   for key in COUNTS):
                raise ValueError
        except (ValueError, UnicodeDecodeError):
            self.reply(400, b"Invalid profile")
            return
        with closing(sqlite3.connect(self.server.database)) as database, database:
            database.execute("INSERT OR REPLACE INTO profiles VALUES (?, ?)",
                             (profile_id, json.dumps(value)))
        data = json.dumps({"path": f"/p/{profile_id}"}).encode()
        self.reply(200, data, "application/json")

    def do_DELETE(self):
        profile_id = self.profile_id()
        if not profile_id:
            return
        with closing(sqlite3.connect(self.server.database)) as database, database:
            database.execute("DELETE FROM profiles WHERE id = ?", (profile_id,))
        self.reply(204)

    def do_GET(self):
        path = urlsplit(self.path).path
        if path == "/health":
            self.reply(200, b"SetWise profiles")
            return
        match = PROFILE.fullmatch(path)
        if match is None:
            self.reply(404, b"Profile unavailable")
            return
        with closing(sqlite3.connect(self.server.database)) as database:
            row = database.execute("SELECT data FROM profiles WHERE id = ?",
                                   (match[1],)).fetchone()
        if row is None:
            self.reply(404, b"Profile unavailable")
            return
        value = json.loads(row[0])
        stats = "".join(f"<div><dt>{label}</dt><dd>{value[key]}</dd></div>"
                        for key, label in COUNTS.items())
        html = f"""<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width">
<title>{escape(value['name'])} · SetWise</title>
<style>
body{{background:#f3f5ef;color:#183e31;font:1rem system-ui;margin:0}}
main{{margin:8vh auto;max-width:540px;padding:24px}}
article{{background:white;border-radius:20px;padding:24px}}
dl{{display:grid;grid-template-columns:repeat(2,1fr);gap:18px}}
dd{{font-size:1.5rem;font-weight:bold;margin:4px 0}}
</style></head><body><main><p>SetWise · Public profile</p>
<article><h1>{escape(value['name'])}</h1><dl>{stats}</dl></article></main></body></html>"""
        self.reply(200, html.encode(), "text/html; charset=utf-8")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bind", default="127.0.0.1")
    parser.add_argument("--port", type=int, default=8765)
    parser.add_argument("--db", default="setwise-profiles.sqlite3")
    options = parser.parse_args()
    with closing(sqlite3.connect(options.db)) as database, database:
        database.execute("CREATE TABLE IF NOT EXISTS profiles (id TEXT PRIMARY KEY, data TEXT NOT NULL)")
    with ThreadingHTTPServer((options.bind, options.port), Profiles) as server:
        server.database = options.db
        server.serve_forever()


if __name__ == "__main__":
    main()
