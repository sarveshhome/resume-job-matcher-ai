from fastapi import FastAPI
from .schemas import MatchRequest, MatchResponse
from .matcher import match

app = FastAPI(title="Resume Matcher AI Service", version="0.1.0")

@app.get("/health")
def health():
    return {"status": "healthy", "service": "ai-service"}

@app.post("/match", response_model=MatchResponse)
def create_match(request: MatchRequest):
    return match(request)
