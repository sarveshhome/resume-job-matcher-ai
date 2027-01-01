# Resume × Job Matcher — Architecture

Starter MVP: a browser frontend compares a resume with a job description and returns a
baseline match score plus skill gap analysis. No file storage, database, or AI model
calls are used; matching is keyword-overlap based.

## Components

```
Browser (React + Vite, :5173)
        │  POST /api/match  (JSON: resumeText, jobDescription)
        ▼
ASP.NET Core API (:8080)  ── validates input, proxies to AI service
        │  POST /match     (JSON, same body)
        ▼
Python AI Service (FastAPI, :8000) ── extracts skills, computes score
        │  JSON result
        ▼
Browser renders score, matched/missing skills, recommendations
```

| Layer | Stack | Port | Source |
|---|---|---|---|
| Frontend | React 19, TypeScript, Vite | 5173 | `frontend/src/App.tsx` |
| API | ASP.NET Core 10 minimal MVC | 8080 | `services/api/Program.cs`, `Controllers/MatchController.cs` |
| AI service | Python 3, FastAPI, uvicorn | 8000 | `services/ai-service/app/main.py` |
| MCP server | Python, FastMCP (stdio) | — | `services/mcp-server/server.py` |
| MCP client | TypeScript, MCP SDK | — | `mcp-client/src/index.ts` |

## Request flow (step by step)

1. **Load the app** — Vite serves `frontend/` at `http://localhost:5173`. The API base URL
   comes from `VITE_API_BASE_URL` or defaults to `http://localhost:8080`
   (`frontend/src/App.tsx:13`).
2. **Enter input** — The user uploads a file or pastes text into the resume field and pastes
   a job description. PDF files are parsed in the browser with pdfjs-dist and their text is
   written to the resume textarea; `.txt`, `.md`, and `.rtf` are read directly.
3. **Validate in the UI** — Analyze is disabled until both inputs are at least 20 characters
   (`frontend/src/App.tsx:61`).
4. **Send the request** — `analyze()` POSTs JSON `{ "resumeText": ..., "jobDescription": ... }`
   to `/api/match` with `Content-Type: application/json`
   (`frontend/src/App.tsx:27-31`).
5. **Validate at the API** — `MatchController.Create` rejects either field under 20 characters
   with `400` (`services/api/Controllers/MatchController.cs:13-16`).
6. **Forward to the AI service** — The API creates an `HttpClient` named `AiService` with base
   URL from `AiService:BaseUrl` (default `http://localhost:8000/`) and a 30-second timeout,
   then POSTs the same JSON to `/match`
   (`services/api/Program.cs:5-10`, `MatchController.cs:18-21`).
7. **Extract skills (AI service)** — `matcher.extract_skills` lowercases the text and scans it
   against a fixed `SKILLS` taxonomy using word-boundary regex, returning the skills found in
   each input (`services/ai-service/app/matcher.py:14-21,5-12`).
8. **Compute the result (AI service)** — Intersection is `matchedSkills`; JD-only skills are
   `missingSkills`; the score is the percentage of detected JD skills present in the resume
   (`matcher.py:23-37`). Recommendations name up to five missing skills
   (`matcher.py:32-35`).
9. **Return through the chain** — FastAPI returns `MatchResponse` from `/match`; the API copies
   the status code and JSON body back to the browser
   (`MatchController.cs:22-28`). Client/network failures return `503` or `504`.
10. **Render** — The UI displays the score, score note, matched/missing/resume/JD skill chips,
    and recommendations (`frontend/src/App.tsx:67-85`).

## MCP integration

The MCP server (`services/mcp-server/server.py`) exposes one tool, `match_resume(resume_text,
job_description)`. It forwards the inputs to the AI service's `/match` endpoint and returns the
result JSON. It uses stdio transport, so it is intended to be spawned by an MCP client rather
than reached over HTTP.

The TypeScript client (`mcp-client/src/index.ts`) spawns the server with
`.venv/bin/python`, lists the available tools, calls `match_resume`, and prints the result.
Run it from `mcp-client`:

```bash
cd mcp-client
npm install
npm start -- "<resume text>" "<job description>"
```

The server requires the AI service to be running on `http://localhost:8000` (override with
`AI_SERVICE_URL`).

## Logging flow

- `.startproject.sh` redirects each process's stdout/stderr to `.startproject-logs/`:
  `ai-service.log`, `api.log`, `frontend.log`; builds go to `api-build.log`.
- API logs one request lifecycle (request start → CORS → endpoint → controller action →
  outbound HTTP call to `http://localhost:8000/match` → response headers → request finished).
- Uvicorn logs `/health` and `/match` access lines.
- Stopping the script kills the three child processes and leaves logs on disk.

## Configuration and endpoints

- Frontend: `http://localhost:5173`
- API Swagger: `http://localhost:8080/swagger`; health: `GET /health`
- AI docs: `http://localhost:8000/docs`; health: `GET /health`
- CORS allows `http://localhost:5173` with any header/method
  (`services/api/Program.cs:11-17`)

## Known limitations

- Fixed skill taxonomy; no synonyms, proficiency levels, or fuzzy matching.
- Score is illustrative keyword overlap, not an ATS score or hiring decision.
- PDFs are parsed client-side only; no upload persistence or server-side file handling.
- No database; results are not stored.