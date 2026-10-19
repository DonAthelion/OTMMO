#!/bin/bash
# Cuántos jugadores hay conectados AHORA, preguntando al servidor por su protocolo de estado (puerto 7173).
# No usar la tabla players_online: se actualiza cada cierto tiempo y puede decir 0 con gente dentro.
docker run --rm --network otmmo_default python:3.12.12-slim python -c '
import socket,re
s=socket.create_connection(("server",7173),5)
s.sendall(b"\x06\x00\xff\xffinfo")
data=b""
while True:
    c=s.recv(4096)
    if not c: break
    data+=c
m=re.search(rb"<players online=\"(\d+)\"",data)
print(m.group(1).decode() if m else "?")
'
