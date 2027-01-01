import os

import httpx
from mcp.server.fastmcp import FastMCP

AI_SERVICE_URL = os.environ.get("AI_SERVICE_URL", "http://localhost:8000").rstrip("/")

mcp = FastMCP("resume-job-matcher")


@mcp.tool()
def match_resume(resume_text: str, job_description: str) -> dict:
    """Compare a resume with a job description and return the baseline match result."""
    if len(resume_text.strip()) < 20 or len(job_description.strip()) < 20:
        return {"error": "Both resume_text and job_description must contain at least 20 characters."}

    try:
        response = httpx.post(
            f"{AI_SERVICE_URL}/match",
            json={"resumeText": resume_text, "jobDescription": job_description},
            timeout=30,
        )
        response.raise_for_status()
        return response.json()
    except httpx.HTTPError as exc:
        return {"error": f"AI service request failed: {exc}"}


if __name__ == "__main__":
    mcp.run()