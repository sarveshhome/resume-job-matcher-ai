from pydantic import BaseModel, Field

class MatchRequest(BaseModel):
    resumeText: str = Field(min_length=20, max_length=100000)
    jobDescription: str = Field(min_length=20, max_length=50000)

class MatchResponse(BaseModel):
    matchScore: int
    matchedSkills: list[str]
    missingSkills: list[str]
    resumeSkills: list[str]
    jobSkills: list[str]
    recommendations: list[str]
    scoringNote: str
