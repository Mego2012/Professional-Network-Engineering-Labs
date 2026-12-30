#!/usr/bin/env python3
"""Tiny HTTP responder for the namespace lab: python3 listen.py ADDRESS PORT
(socketserver.TCPServer avoids http.server's reverse-DNS lookup, which hangs in a namespace without DNS)."""
import socketserver
import sys


class H(socketserver.StreamRequestHandler):
    def handle(self):
        self.rfile.readline()
        self.wfile.write(b"HTTP/1.0 200 OK\r\nContent-Length: 3\r\n\r\nok\n")


socketserver.TCPServer.allow_reuse_address = True
socketserver.TCPServer((sys.argv[1], int(sys.argv[2])), H).serve_forever()
