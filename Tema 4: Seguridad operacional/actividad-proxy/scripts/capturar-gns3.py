#!/usr/bin/env python3
"""Captura el enlace entre dos nodos de un proyecto GNS3.

Uso: capturar-gns3.py <proyecto> <nodoA> <nodoB> <pcap-salida> -- <comando...>
El comando se ejecuta en la VM mientras dura la captura. El pcap se copia
desde el directorio de capturas del proyecto.
"""
import json
import subprocess
import sys
import time
import urllib.request

API = "http://localhost:3080/v2"


def get(path):
    return json.load(urllib.request.urlopen(API + path))


def post(path, data=None):
    req = urllib.request.Request(
        API + path,
        data=json.dumps(data or {}).encode(),
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    try:
        return urllib.request.urlopen(req).read().decode()
    except urllib.error.HTTPError as exc:
        if exc.code == 409:
            return "409"
        raise


def main():
    project, node_a, node_b, out = sys.argv[1:5]
    if sys.argv[5] != "--":
        raise SystemExit("falta -- antes del comando")
    cmd = sys.argv[6:]

    projects = get("/projects")
    pid = next(p["project_id"] for p in projects if p["name"] == project)
    nodes = get(f"/projects/{pid}/nodes")
    ids = {n["name"]: n["node_id"] for n in nodes}
    links = get(f"/projects/{pid}/links")
    link = next(
        l for l in links
        if {ids[node_a], ids[node_b]} <= {n["node_id"] for n in l["nodes"]}
    )
    name = f"captura-{int(time.time())}.pcap"
    base = f"/projects/{pid}/links/{link['link_id']}"
    print(post(base + "/start_capture",
               {"data_link_type": "DLT_EN10MB", "capture_file_name": name}))
    time.sleep(1)
    subprocess.run(cmd, check=False)
    time.sleep(2)
    print(post(base + "/stop_capture"))
    path = get(f"/projects/{pid}/links/{link['link_id']}")["capture_file_path"]
    with open(path, "rb") as src, open(out, "wb") as dst:
        dst.write(src.read())
    print(f"pcap: {out}")


if __name__ == "__main__":
    main()
