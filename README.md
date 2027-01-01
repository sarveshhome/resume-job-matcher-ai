# Resume & Job Description Matcher (Starter Project)

A runnable full-stack starter for matching a resume against a job description.

## Architecture

![Resume and Job Matcher architecture](docs/Resume_and_JobMatcher_Architecture.png)

See `architecture.md` for the component diagram, request flow, and logging flow.

```mermaid
flowchart TD
    U[User] -->|paste text or upload .txt/.md/.rtf/.pdf| F[React + Vite UI<br/>:5173]
    F -->|PDF extracted in browser| T[Resume text + job description]
    T -->|POST /api/match JSON| A[.NET API :8080]
    A -->|validates 20+ chars per field| V{Valid?}
    V -->|no| E[400 Bad Request]
    V -->|yes| M[Forward to AI service]
    M -->|POST /match JSON| P[Python FastAPI AI service :8000]
    P --> X[Extract skills with fixed taxonomy]
    X --> S[Compute matched / missing / score]
    S -->|JSON result| M
    M -->|JSON result| F
    F -->|render score, skills, recommendations| U
    MS[MCP server<br/>FastMCP stdio] -->|match_resume tool| P
    MC[MCP client<br/>TypeScript] -->|spawn + listTools + callTool| MS
```

## Stack
- React + Vite + TypeScript
- .NET 10 ASP.NET Core Web API
- Python FastAPI AI service
- MCP server (FastMCP) + TypeScript MCP client
- Docker Compose for local orchestration

## What works in this starter
1. Paste resume text or upload a `.txt`, `.md`, `.rtf`, or `.pdf` file, plus a job description, in the React UI. PDF text is extracted in the browser with pdfjs-dist.
2. React sends the request to the .NET API.
3. .NET calls the Python AI service.
4. Python extracts simple skill keywords, compares them, and returns structured JSON with a transparent baseline score.
5. An MCP server exposes `match_resume` as a tool, and an MCP client calls it over stdio.

MCP is wired up as a local stdio integration: `services/mcp-server` (Python FastMCP) calls the
AI service, and `mcp-client` (TypeScript) spawns the server and invokes the tool. It is not
exposed as a remote HTTP MCP endpoint yet.

This is an MVP foundation. Azure OpenAI, Azure AI Search/RAG, Redis memory, DOCX parsing, server-side
document storage, authentication, and production guardrails are represented as extension points—not
falsely presented as already configured. The baseline matcher is deterministic and does not call an LLM.
See `architecture.md` for the component diagram, request flow, and logging flow.

## Prerequisites
- Docker Desktop (recommended), or:
  - Node.js 20+
  - .NET 10 SDK
  - Python 3.11+

## Quick start (local, no Docker)

```bash
./startproject.sh
```

This installs dependencies, builds the API, and starts the AI service (:8000), API (:8080), and
frontend (:5173). Logs go to `.startproject-logs/`; press Ctrl+C to stop all services. Requires
Python 3.12, .NET 10 SDK, and Node.js 20+.

## Run with Docker
From this directory:

```bash
docker compose up --build
```

Open:
- React UI: http://localhost:5173
- .NET API Swagger: http://localhost:8080/swagger
- Python AI service docs: http://localhost:8000/docs
- Python health: http://localhost:8000/health

## Run without Docker

### 1. Python AI service
```bash
cd services/ai-service
python -m venv .venv
source .venv/bin/activate   # Windows: .venv\Scripts\activate
pip install -r requirements.txt
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

### 2. .NET API
In another terminal:
```bash
cd services/api
dotnet restore
dotnet run --urls http://localhost:8080
```

### 3. React UI
In another terminal:
```bash
cd frontend
npm install
npm run dev
```

## API
`POST /api/match`

Example:
```json
{
  "resumeText": "Senior .NET developer with C#, ASP.NET Core, React, Azure, SQL Server and Kafka.",
  "jobDescription": "Looking for a .NET engineer with C#, ASP.NET Core, React, Azure, Docker and Kubernetes."
}
```

The response includes `matchScore`, `matchedSkills`, `missingSkills`, `resumeSkills`, `jobSkills`, and recommendations.

## MCP server and client

The MCP server exposes one tool, `match_resume`, and calls the AI service's `/match` endpoint.
It runs over stdio, so the client spawns it directly.

```bash
# 1. Start the AI service (and optionally the API/UI) as described above
# 2. Create the MCP server environment once
cd services/mcp-server
python3.12 -m venv .venv
.venv/bin/pip install -r requirements.txt

# 3. Run the client with resume and job description arguments
cd ../../mcp-client
npm install
npm start -- "Senior .NET developer with C#, ASP.NET Core, React, Azure, SQL Server and Kafka." "Looking for a .NET engineer with C#, ASP.NET Core, React, Azure, Docker and Kubernetes."
```

Set `AI_SERVICE_URL` to point elsewhere if the AI service is not on `http://localhost:8000`.

## Next implementation milestones
1. Add DOCX parsing and secure server-side upload (PDF text extraction is client-side).
2. Replace the starter keyword extractor with a maintained skills taxonomy + NLP.
3. Add Azure OpenAI with JSON-schema output and evidence-grounded prompts.
4. Done: MCP server (`match_resume` tool) and TypeScript MCP client over stdio.
5. Add Azure AI Search for retrieval-augmented explanations.
6. Add Redis short-term conversation/session memory.
7. Add guardrails: prompt-injection screening, PII handling, schema validation, evidence checks, upload limits, and bias checks.
8. Add persistence (Azure SQL + Blob Storage), authentication, tests, telemetry, and CI/CD.

### Architecture

![Resume Job matcher Architecture](docs/Resume_and_JobMatcher_Architecture.png)

## Important
The score is an illustrative baseline based on keyword overlap. It is not a hiring decision and should not be used to automatically reject candidates.
