import { Client } from "@modelcontextprotocol/sdk/client/index.js";
import { StdioClientTransport } from "@modelcontextprotocol/sdk/client/stdio.js";

const repoRoot = new URL("../..", import.meta.url).pathname;
const args = process.argv.slice(2);
if (args.length < 2) {
  console.error("Usage: npm start -- \"<resume text>\" \"<job description>\"");
  process.exit(1);
}

const [resumeText, jobDescription] = args;

const client = new Client({ name: "resume-matcher-mcp-client", version: "1.0.0" });
const transport = new StdioClientTransport({
  command: `${repoRoot}services/mcp-server/.venv/bin/python`,
  args: ["services/mcp-server/server.py"],
  cwd: repoRoot
});

try {
  await client.connect(transport);
  const tools = await client.listTools();
  console.log("Available tools:", tools.tools.map(tool => tool.name).join(", "));

  const result = await client.callTool({
    name: "match_resume",
    arguments: { resume_text: resumeText, job_description: jobDescription }
  });

  console.log(JSON.stringify(result, null, 2));
} finally {
  await client.close();
}