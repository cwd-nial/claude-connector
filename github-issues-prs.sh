#!/usr/bin/env bash
#
# github-issues-prs.sh — list open issues and pull requests for a GitHub repo.
#
# Requires a GitHub personal access token with `repo` (or `public_repo`) scope,
# exported as GITHUB_TOKEN. Never hardcode the token in this file.
#
# Config is read from a .env file in the same directory (if present) or from
# already-exported environment variables. See .env.example.
#
# Usage:
#   export GITHUB_TOKEN=ghp_xxx...
#   export GITHUB_DEFAULT_OWNER=my-org
#   ./github-issues-prs.sh                      # lists repos under GITHUB_DEFAULT_OWNER
#   ./github-issues-prs.sh owner/repo            # target a specific repo
#   ./github-issues-prs.sh owner/repo prs        # only pull requests
#   ./github-issues-prs.sh owner/repo issues     # only issues (excludes PRs)

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [[ -f "${SCRIPT_DIR}/.env" ]]; then
  set -a
  # shellcheck source=/dev/null
  source "${SCRIPT_DIR}/.env"
  set +a
fi

REPO_ARG="${1:-}"
FILTER="${2:-all}" # all | issues | prs

if [[ -z "${GITHUB_TOKEN:-}" ]]; then
  echo "Error: GITHUB_TOKEN is not set." >&2
  echo "Create a token at https://github.com/settings/tokens and export it," >&2
  echo "or add it to a .env file next to this script:" >&2
  echo "  export GITHUB_TOKEN=ghp_xxx..." >&2
  exit 1
fi

if [[ -z "$REPO_ARG" && -z "${GITHUB_DEFAULT_OWNER:-}" ]]; then
  echo "Error: no repo given and GITHUB_DEFAULT_OWNER is not set." >&2
  echo "Either pass an owner/repo argument, or set GITHUB_DEFAULT_OWNER" >&2
  echo "(env var or .env file)." >&2
  exit 1
fi
DEFAULT_OWNER="${GITHUB_DEFAULT_OWNER:-}"

if [[ -n "$REPO_ARG" ]]; then
  OWNER_REPO="$REPO_ARG"
else
  # No repo given: list repos under the default owner and let the user pick,
  # since a GitHub *user/org* isn't itself a queryable issues/PRs endpoint.
  echo "No repo specified. Repositories under '${DEFAULT_OWNER}':" >&2
  repos_response="$(curl -sS \
    -H "Authorization: Bearer ${GITHUB_TOKEN}" \
    -H "Accept: application/vnd.github+json" \
    -H "X-GitHub-Api-Version: 2022-11-28" \
    "https://api.github.com/users/${DEFAULT_OWNER}/repos?per_page=100")"

  if echo "$repos_response" | grep -q '"message": *"Bad credentials"'; then
    echo "Error: GITHUB_TOKEN was rejected (bad credentials)." >&2
    exit 1
  fi

  echo "$repos_response" \
    | grep -o '"full_name": *"[^"]*"' \
    | sed -E 's/.*"full_name": *"([^"]*)".*/  \1/'
  echo >&2
  echo "Re-run with: $0 <owner/repo> [issues|prs]" >&2
  exit 0
fi

fetch_page() {
  local page="$1"
  curl -sS \
    -H "Authorization: Bearer ${GITHUB_TOKEN}" \
    -H "Accept: application/vnd.github+json" \
    -H "X-GitHub-Api-Version: 2022-11-28" \
    "https://api.github.com/repos/${OWNER_REPO}/issues?state=open&per_page=100&page=${page}"
}

echo "Open items for ${OWNER_REPO} (filter: ${FILTER})"
echo "----------------------------------------------"

page=1
while :; do
  response="$(fetch_page "$page")"

  if echo "$response" | grep -q '"message": *"Not Found"'; then
    echo "Error: repo '${OWNER_REPO}' not found or token lacks access." >&2
    exit 1
  fi

  count=$(echo "$response" | grep -c '"number":')
  [[ "$count" -eq 0 ]] && break

  # The /issues endpoint returns both issues and PRs; PRs carry a "pull_request" key.
  # Note: `python3 - <<HEREDOC` would consume stdin for the script itself,
  # so the JSON is piped and the code passed via -c instead.
  echo "$response" | python3 -c "
import json, sys
filter_mode = sys.argv[1]
data = json.load(sys.stdin)
for item in data:
    is_pr = 'pull_request' in item
    if filter_mode == 'issues' and is_pr:
        continue
    if filter_mode == 'prs' and not is_pr:
        continue
    kind = 'PR' if is_pr else 'Issue'
    print(f\"[{kind}] #{item['number']} {item['title']} ({item['html_url']})\")
" "$FILTER"

  [[ "$count" -lt 100 ]] && break
  page=$((page + 1))
done
