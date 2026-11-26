@echo off
cd /d "%~dp0"
if not exist .venv\Scripts\python.exe (
  python -m venv .venv
  .venv\Scripts\pip.exe install -r requirements.txt
)
where codeql >nul 2>nul || echo WARNING: codeql not found on PATH ^(set CODEQL_PATH^).
where ollama >nul 2>nul || echo WARNING: ollama not found. Install from https://ollama.com/download
if "%OLLAMA_MODEL%"=="" set OLLAMA_MODEL=qwen2.5-coder:7b
rem ollama pull %OLLAMA_MODEL%
.venv\Scripts\python.exe backend\app.py
