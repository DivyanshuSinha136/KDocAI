#!/bin/sh
# Build the `kdai` executable.  Needs the KingCobra compiler (kcs 2.10.2) on PATH.
set -e
cd "$(dirname "$0")"
kcs build -I deps/kgpu cli/kdai.kc -o kdai
echo "built ./kdai"
