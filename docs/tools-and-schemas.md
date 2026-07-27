# Core Tools

`tools/list` exposes 20 tools:

- Runtime: `server_info`, `check_exec_environment`, `get_default_cwd`,
  `set_default_cwd`.
- Files and documents: `read_file`, `write_file`, `list_dir`, `list_files`,
  `search_text`, `apply_patch`, `view_image`.
- Computer control: `exec_command`, `write_stdin`, `read_output`, `kill_session`.
- Git: `git_status`, `git_diff`, `git_log`, `git_show`, `git_blame`.

`write_file` writes complete UTF-8 files and creates missing parent directories.
Use it for text, Markdown, CSV, JSON, HTML, and source code. Use `apply_patch`
for targeted edits. Use `exec_command` with installed local applications for
binary Office and PDF formats.

Every tool returns an MCP text content block plus complete
`structuredContent`. Long output is bounded and returns a continuation action
through `read_output`.
