#!/usr/bin/env python3
# A stand-in for a node's socket, for the tests of the trial (NodeText.swift).
# It answers every request with a saved answer, in two pieces as a slow node
# would send it, and writes down what it was asked.
#
#   standin-node.py SOCKET ANSWER.json ASKED.txt
import os
import socket
import sys

path, answer, asked = sys.argv[1:4]
if os.path.exists(path):
    os.unlink(path)
server = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
server.bind(path)
server.listen(4)
open(path + ".ready", "w").close()
while True:
    connection, _ = server.accept()
    came = b""
    while b"\r\n\r\n" not in came:
        came += connection.recv(65536)
    head, _, body = came.partition(b"\r\n\r\n")
    length = 0
    for line in head.split(b"\r\n")[1:]:
        name, _, value = line.partition(b":")
        if name.strip().lower() == b"content-length":
            length = int(value.strip())
    while len(body) < length:
        body += connection.recv(65536)
    with open(asked, "a") as f:
        f.write(head.split(b"\r\n")[0].decode() + " " + body.decode() + "\n")
    out = open(answer, "rb").read()
    whole = b"HTTP/1.1 200 OK\r\ncontent-type: application/json\r\ncontent-length: %d\r\n\r\n" % len(out) + out
    connection.sendall(whole[:40])
    connection.sendall(whole[40:])
    connection.close()
