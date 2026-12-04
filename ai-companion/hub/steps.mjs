/* What Derby calls each Claude Code tool while it runs. Shared by the hub and the cloud hook (claude-code-cloud-hook.mjs). */
export const TOOL_STEP = {
  Bash: "Running a command", Edit: "Editing files", MultiEdit: "Editing files", Write: "Writing a file", NotebookEdit: "Editing a notebook",
  Read: "Reading files", Grep: "Searching the code", Glob: "Looking for files", WebSearch: "Searching the web", WebFetch: "Reading a web page",
  Task: "Running a helper", Agent: "Running a helper", TodoWrite: "Planning",
  TaskCreate: "Planning", TaskUpdate: "Planning", TaskList: "Planning", TaskGet: "Planning", TaskStop: "Stopping a helper",
  ToolSearch: "Getting ready", Skill: "Using a skill", NotebookRead: "Reading a notebook", LS: "Looking for files",
};
// Unknown tools say "Working" rather than an internal name (Cathy saw "ToolSearch", Dec 4)
export const stepFor = (tool) => TOOL_STEP[tool] || (/(^|__)update_plan$/.test(tool || "") ? "Planning" : null) || (tool && tool.startsWith("mcp__") ? "Using " + tool.split("__")[1].replace(/_/g, " ") : "Working");
