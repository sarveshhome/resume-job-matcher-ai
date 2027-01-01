import { useState } from "react";
import * as pdfjsLib from "pdfjs-dist";
import pdfWorker from "pdfjs-dist/build/pdf.worker.min.mjs?url";

pdfjsLib.GlobalWorkerOptions.workerSrc = pdfWorker;

type MatchResult = {
  matchScore: number;
  matchedSkills: string[];
  missingSkills: string[];
  resumeSkills: string[];
  jobSkills: string[];
  recommendations: string[];
  scoringNote: string;
};

const API_BASE = import.meta.env.VITE_API_BASE_URL ?? "http://localhost:8080";

export default function App() {
  const [resumeText, setResumeText] = useState("");
  const [jobDescription, setJobDescription] = useState("");
  const [result, setResult] = useState<MatchResult | null>(null);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState("");

  async function analyze() {
    setError("");
    setResult(null);
    setLoading(true);
    try {
      const response = await fetch(`${API_BASE}/api/match`, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ resumeText, jobDescription })
      });
      const data = await response.json();
      if (!response.ok) throw new Error(data.error ?? "Matching failed.");
      setResult(data);
    } catch (e) {
      setError(e instanceof Error ? e.message : "Unexpected error.");
    } finally {
      setLoading(false);
    }
  }

  return (
    <main className="shell">
      <header className="hero">
        <div className="eyebrow">AI-ASSISTED CAREER TOOL · MVP</div>
        <h1>Resume <span>×</span> Job Matcher</h1>
        <p>Compare a resume with a job description, identify skill gaps, and get actionable suggestions.</p>
      </header>

      <section className="panel inputs">
        <div className="field">
          <label htmlFor="resume">Resume text</label>
          <input type="file" accept=".txt,.md,.rtf,.pdf" onChange={async e => {
            const file = e.target.files?.[0];
            if (!file) return;
            try {
              let text = "";
              if (file.name.toLowerCase().endsWith(".pdf")) {
                const data = new Uint8Array(await file.arrayBuffer());
                const pdf = await pdfjsLib.getDocument({ data }).promise;
                const pages: string[] = [];
                for (let i = 1; i <= pdf.numPages; i++) {
                  const page = await pdf.getPage(i);
                  const content = await page.getTextContent();
                  pages.push(content.items.map(item => ("str" in item ? item.str : "")).join(" "));
                }
                text = pages.join("\n");
              } else {
                text = await file.text();
              }
              setResumeText(text);
              setError("");
            } catch (err) {
              setError(err instanceof Error ? `Could not read ${file.name}: ${err.message}` : "Could not read the file.");
            }
          }} />
          <textarea id="resume" value={resumeText} onChange={e => setResumeText(e.target.value)}
            placeholder="Paste resume text here..." />
        </div>
        <div className="field">
          <label htmlFor="jd">Job description</label>
          <textarea id="jd" value={jobDescription} onChange={e => setJobDescription(e.target.value)}
            placeholder="Paste the complete job description here..." />
        </div>
        <button onClick={analyze} disabled={loading || resumeText.length < 20 || jobDescription.length < 20}>
          {loading ? "Analyzing..." : "Analyze match"}
        </button>
        {error && <p className="error">{error}</p>}
      </section>

      {result && <section className="results">
        <div className="panel score-panel">
          <div><div className="eyebrow">BASELINE MATCH SCORE</div><div className="score">{result.matchScore}%</div>
            <p>{result.scoringNote}</p></div>
          <div className="score-ring" style={{ background: `conic-gradient(#5b68e8 ${result.matchScore}%, #e8eaf3 0)` }}>
            <div>{result.matchScore}%</div>
          </div>
        </div>
        <div className="result-grid">
          <SkillCard title="Matched skills" items={result.matchedSkills} kind="good" />
          <SkillCard title="Missing JD skills" items={result.missingSkills} kind="missing" />
          <SkillCard title="Skills detected in resume" items={result.resumeSkills} kind="neutral" />
          <SkillCard title="Skills detected in JD" items={result.jobSkills} kind="neutral" />
        </div>
        <div className="panel">
          <h2>Recommendations</h2>
          {result.recommendations.length ? <ul>{result.recommendations.map((item, i) => <li key={i}>{item}</li>)}</ul> : <p>No recommendations.</p>}
        </div>
      </section>}
      <footer>Starter MVP · Keyword overlap is an aid for review, not a hiring decision.</footer>
    </main>
  );
}

function SkillCard({ title, items, kind }: { title: string; items: string[]; kind: string }) {
  return <div className="panel skill-card"><h2>{title}</h2>
    {items.length ? <div className="chips">{items.map(item => <span className={`chip ${kind}`} key={item}>{item}</span>)}
    </div> : <p className="muted">No skills detected.</p>}
  </div>;
}
