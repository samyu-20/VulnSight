#!/usr/bin/env bash
set -e
cd "$(dirname "$0")"
[ -d .venv ] || { python3 -m venv .venv; .venv/bin/pip install -r requirements.txt; }
command -v codeql >/dev/null || echo "WARNING: codeql not found on PATH (set CODEQL_PATH)."
command -v ollama >/dev/null || echo "WARNING: ollama not found. Install from https://ollama.com/download"
export OLLAMA_MODEL="${OLLAMA_MODEL:-qwen2.5-coder:7b}"
ollama pull "$OLLAMA_MODEL" 2>/dev/null || true
exec .venv/bin/python backend/app.py
