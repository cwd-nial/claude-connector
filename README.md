# claude-connector

Tools for connecting Claude to GitHub: a Claude Desktop MCP server config, and a standalone script for listing open issues/PRs from the command line.

## Prerequisites

- A GitHub personal access token (PAT) with `repo` (or `public_repo` for public repos only) scope. Create one at https://github.com/settings/tokens.
- [Docker](https://www.docker.com/) installed and running, for the MCP server.
- `bash`, `curl`, and `python3`, for the standalone script.

## 1. GitHub MCP server (Claude Desktop)

This lets Claude Desktop read and act on GitHub issues, PRs, and repos directly in conversation, via GitHub's official MCP server.

1. Copy the template and open it:
   ```bash
   cp claude_desktop_config.example.json claude_desktop_config.json
   ```
2. Replace `<YOUR_GITHUB_PAT_HERE>` with your real PAT.
3. Merge the `mcpServers.github` entry into your actual Claude Desktop config file (find its location via Claude Desktop's Settings > Developer), or point Claude Desktop at this file directly if you don't already have one.
4. Fully quit Claude Desktop (not just close the window) and relaunch it — config changes aren't picked up otherwise. The `github` MCP server should appear as connected.

Note: the token is set inline as the bare value right after `-e` (not `GITHUB_PERSONAL_ACCESS_TOKEN=<token>`, and not via a separate `"env"` block). Claude Desktop doesn't reliably forward a separate `"env"` block into the `docker` subprocess's environment, so `-e GITHUB_PERSONAL_ACCESS_TOKEN` (name only) or `-e GITHUB_PERSONAL_ACCESS_TOKEN=<token>` both silently fall back to unauthenticated, public-only access. Confirmed by testing: only passing the raw PAT directly as the `-e` value results in successful auth and access to private repos.

`claude_desktop_config.json` is gitignored since it holds a real token — never commit it. Only `claude_desktop_config.example.json` is tracked.

## 2. `github-issues-prs.sh` (command line)

Lists open issues and pull requests for a repo directly from the GitHub REST API, no MCP or Claude Desktop required.

Set up config once:
```bash
cp .env.example .env
# then edit .env: set GITHUB_TOKEN and GITHUB_DEFAULT_OWNER
```
`.env` is auto-sourced by the script if present, and is gitignored. Alternatively, export the same variables in your shell instead of using `.env`.

Usage:
```bash
./github-issues-prs.sh                      # lists repos under GITHUB_DEFAULT_OWNER
./github-issues-prs.sh owner/repo           # open issues + PRs for a repo
./github-issues-prs.sh owner/repo prs       # only pull requests
./github-issues-prs.sh owner/repo issues    # only issues (excludes PRs)
```

## Notes

- The MCP config and the script are independent — they don't share configuration. See `CLAUDE.md` for the architecture rationale if you're extending either.
- Never commit real tokens. Copy the `.example` files locally and fill in real values there.
