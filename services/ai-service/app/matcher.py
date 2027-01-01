import re
from .schemas import MatchRequest, MatchResponse

# Starter taxonomy. Expand this with aliases, proficiency levels, and domain skills.
SKILLS = [
    ".net", ".net core", "c#", "asp.net core", "web api", "microservices",
    "react", "typescript", "javascript", "azure", "azure functions",
    "aks", "kubernetes", "docker", "kafka", "sql server", "mongodb",
    "postgresql", "redis", "entity framework", "rest api", "graphql",
    "oauth", "jwt", "rag", "mcp", "azure openai", "python", "fastapi",
    "ci/cd", "azure devops", "git"
]

def extract_skills(text: str) -> list[str]:
    normalized = text.lower()
    found = []
    for skill in SKILLS:
        pattern = r"(?<![a-z0-9])" + re.escape(skill) + r"(?![a-z0-9])"
        if re.search(pattern, normalized):
            found.append(skill)
    return found

def match(request: MatchRequest) -> MatchResponse:
    resume_skills = extract_skills(request.resumeText)
    job_skills = extract_skills(request.jobDescription)
    resume_set, job_set = set(resume_skills), set(job_skills)
    matched = sorted(resume_set & job_set)
    missing = sorted(job_set - resume_set)

    # Baseline score: share of detected JD skills present in resume.
    score = round((len(matched) / len(job_set)) * 100) if job_set else 0
    recommendations = [
        f"Add truthful, specific evidence for '{skill}' if you have this experience."
        for skill in missing[:5]
    ]
    if not job_set:
        recommendations.append("No supported skills were detected in the job description; review the skills taxonomy.")

    return MatchResponse(
        matchScore=score,
        matchedSkills=matched,
        missingSkills=missing,
        resumeSkills=resume_skills,
        jobSkills=job_skills,
        recommendations=recommendations,
        scoringNote="Illustrative keyword-overlap baseline only; not an ATS score or hiring decision."
    )
