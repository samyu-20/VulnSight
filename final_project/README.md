# AI-Assisted Vulnerability Analysis — Modules 1, 2 & 3

This project integrates the complete research workflow:

1. **Scanner** — runs the **CodeQL** CLI on the uploaded project and converts its SARIF output into candidate findings.
2. **Module 1 — AI False-Positive Validation** — a local **Ollama** model evaluates each CodeQL finding using the finding plus relevant source context.
3. **Module 2 — Vulnerability Similarity & Grouping** — groups validated findings using TF-IDF + cosine similarity with final clustering threshold **0.35**.
4. **Module 3 — Vulnerability Risk Prioritization & Remediation Analysis** — prioritizes Module 2 groups using deterministic risk scoring, optional Git activity, Module 1 confidence, and remediation recommendations.
5. **Web frontend** — requires the user to upload a complete source-code project as a ZIP file.

## End-to-end pipeline

```text
Complete project ZIP
        |
        v
Secure extraction
        |
        v
CodeQL scan (SARIF -> findings)
        |
        v
Module 1: TRUE POSITIVE / FALSE POSITIVE
        |
        |  FALSE POSITIVE findings removed
        v
Module 2: TF-IDF + cosine similarity + clustering threshold 0.35
        |
        v
Module 3: risk score + priority + Git/activity signals + remediation
        |
        v
Web results + downloadable report
```

### Prerequisites

1. **CodeQL CLI** — download the CodeQL *bundle* (includes the query packs) from https://github.com/github/codeql-action/releases, unzip it and add the `codeql` folder to `PATH` (or set `CODEQL_PATH`).
2. **Ollama** — install from https://ollama.com/download, then pull a model:
   ```bash
   ollama pull qwen2.5-coder:7b
   ```
   Any Ollama model works; choose it with `OLLAMA_MODEL`. Ollama runs locally, so no API key is needed and code never leaves your machine.

CodeQL results are **candidate findings**, not proof of exploitability. Module 1 uses the Ollama model to triage them as an analyst aid, not ground truth.

For Java, C# and C/C++ projects, CodeQL databases are built with `--build-mode=none`, so uploaded code is never compiled or run. Supported languages: Java, Python, JavaScript/TypeScript, C/C++, C#, Go, Ruby.

Module 2 is traditional NLP/ML; it does not call an LLM.

Module 3 is a transparent, deterministic prioritization heuristic. It is not a probability model and is not presented as empirically validated breach-risk prediction.

## Module 3 integration details

The uploaded Module 3 implementation is included under:

```text
backend/module3/
```

The original Module 3 components are preserved:

- `adapter.py` — normalizes grouped findings into Module 3's input contract.
- `git_analyzer.py` — extracts file-focused Git activity metrics when the uploaded project contains a usable Git repository.
- `risk_engine.py` — deterministic scoring and priority classification.
- `models.py` — Module 3 data models and report schema.
- `main.py` — standalone CLI pipeline.
- `integration.py` — bridge from this project's Module 2 output to Module 3.

### Risk factors

Default base weights are:

| Factor | Weight |
|---|---:|
| Severity | 40% |
| Group size | 15% |
| Affected scope | 15% |
| Git activity | 20% |
| Module 1 validation confidence | 10% |

If a factor is unavailable, Module 3 dynamically renormalizes the available weights rather than fabricating a value.

Priority thresholds:

- **CRITICAL:** risk score >= 75
- **HIGH:** risk score >= 50
- **MEDIUM:** risk score >= 25
- **LOW:** risk score < 25

For the web workflow, Module 3 receives the findings that survived Module 1 and were grouped by Module 2. Group severity is derived from the highest severity among the group's findings. Affected files come from the grouped findings, function names are extracted when the available method context contains a recognizable method declaration, and Module 1 confidence is the average confidence of the surviving findings in that group.

If the uploaded project contains a `.git` repository, Git activity is included. Otherwise that factor is marked unavailable and the remaining factors are renormalized.

## Run

Make sure `codeql` is on PATH and Ollama is running (`ollama serve`, or the desktop app).

```bash
# Linux/macOS
./run_linux.sh
# Windows
run_windows.bat
```

or manually:

```bash
python -m venv .venv && source .venv/bin/activate   # Windows: .venv\Scripts\activate
pip install -r requirements.txt
python backend/app.py
```

Open http://127.0.0.1:8000. The header chip shows whether CodeQL and Ollama are ready; `GET /api/config` gives details. If either is missing, the analysis fails with a message saying what to install.

Settings (see `.env.example`): `CODEQL_PATH`, `CODEQL_SUITE`, `CODEQL_TIMEOUT`, `OLLAMA_HOST`, `OLLAMA_MODEL`, `OLLAMA_NUM_CTX`, `OLLAMA_TIMEOUT`.

## Upload contract

The main workflow accepts **ZIP files only**. Users cannot paste source code into a textbox.

The backend:

- validates ZIP structure
- prevents path traversal during extraction
- does not execute uploaded source code
- detects supported source files
- ignores common generated/dependency directories for source counting and CodeQL scanning

## Scanner (CodeQL)

`backend/scanner/adapter.py` detects the languages in the project, runs `codeql database create` and `codeql database analyze` (default suite `security-extended`) per language, and parses the SARIF output. Each finding stores file, line, CWE (from the rule's CWE tag), rule ID, vulnerability type, message, severity (from `security-severity`), a code window, and source/sink text taken from CodeQL's data-flow path when available.

The old regex demo scanner and `scanner_findings.json` override have been removed.

## Module 1

Input:

- scanner finding
- source file
- surrounding code
- containing method when available
- source/sink metadata

Output:

- `TRUE POSITIVE` or `FALSE POSITIVE`
- confidence
- short explanation

## Module 2

Input:

- findings that are not marked `FALSE POSITIVE`

Method:

- TF-IDF vectorization
- cosine similarity
- average-linkage agglomerative clustering
- final similarity threshold **0.35**

Output:

- group IDs
- finding IDs
- affected files/lines
- average similarity
- grouping metadata

## Module 3

Input:

- Module 2 groups
- surviving Module 1 confidence
- affected files/functions
- optional Git history

Output:

- risk score from 0–100
- CRITICAL/HIGH/MEDIUM/LOW priority
- risk-factor breakdown
- Git activity metrics when available
- targeted remediation recommendation

The web UI presents this stage as "Risk & Report".

## Standalone Module 3 CLI

The integrated Module 3 can also be run independently:

```bash
python backend/module3/main.py \
  --input backend/module3/data/mock_grouped_findings.json \
  --repo . \
  --output results/module3_cli_report.json
```

## Testing

Compile-check the integrated backend:

```bash
python -m py_compile backend/app.py backend/module3/*.py
```

Run the project tests:

```bash
python -m pytest -v
```

## Security note

Uploaded source code is untrusted. The application does not compile or execute it. For real deployment, use isolation, authentication, quotas, logging, and additional content/malware scanning.

## Frontend

The interface is a three-page application (hash-routed, no build step) that speaks in user-facing security terms and never shows internal module numbering:

1. **Overview** — upload a project ZIP (or try the bundled sample), watch the live pipeline, and see KPIs, risk distribution and the top groups to fix first.
2. **Findings** — searchable, filterable table with per-finding evidence (verdict, rationale, source/sink, surrounding code) plus related vulnerability groups.
3. **Risk & Report** — priority summary, scored groups with factor breakdowns and remediation, and a full in-app report that can be printed or exported as Text, CSV or JSON.

Light and dark themes follow the OS setting; layout is responsive and keyboard accessible.

## API

| Endpoint | Purpose |
|---|---|
| `GET /api/health` | Liveness check |
| `GET /api/config` | Validation mode, similarity threshold, upload limit |
| `POST /api/project/upload` | Upload a project ZIP (starts a background job) |
| `POST /api/sample` | Analyze the bundled sample project |
| `GET /api/project/{id}/status` | Job stage and project info |
| `GET /api/project/{id}/results` | Full structured results |
| `GET /api/project/{id}/report` `.json` `.csv` | Downloadable exports |

## Docker

The image does not include CodeQL. Mount or install the CodeQL bundle and set `CODEQL_PATH`; the container reaches Ollama on the host via `OLLAMA_HOST=http://host.docker.internal:11434`.

```bash
docker build -t vulnsight .
docker run -p 8000:8000 vulnsight
```

## Configuration

See `.env.example` for server, upload-limit and LLM settings. Jobs are held in memory and expire after `JOB_TTL_SECONDS`; for multi-instance deployment, move job state to a shared store and add authentication.

## Tests

```bash
pip install -r requirements-dev.txt
python -m pytest -v
```
