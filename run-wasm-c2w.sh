#!/bin/bash
set -e

echo "=== Starting Node-RED WASM with c2w-net ==="
echo "Port: localhost:1880 will be forwarded to container:1880"
echo ""

/workspaces/node-red-edge/tools/container2wasm/out/c2w-net \
  --invoke \
  -p localhost:1880:1880 \
  node-red-test.wasm \
  --net=socket
