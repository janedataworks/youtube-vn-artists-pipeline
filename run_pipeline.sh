#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
source .venv/bin/activate
mkdir -p logs
python main.py >> logs/pipeline.log 2>&1