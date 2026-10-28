#!/bin/bash
# Back up every repository on a GitHub account as bare mirror clones.
# Each backup directory is a complete bare repo (full history, all branches and tags).
# To get a normal working copy from a backup:  git clone <backup_dir>/<repo> <somewhere>

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKUP_DIR="$SCRIPT_DIR"
LOGFILE="$BACKUP_DIR/github-backup.log"
PAGE_SIZE=100

print_stamp() {
	echo "$(date '+%Y-%m-%d %H:%M:%S'): $*"
}

mkdir -p "$BACKUP_DIR"
print_stamp "Redirecting output to: $LOGFILE"
exec >> "$LOGFILE" 2>&1

# Load GITHUB_USER / GITHUB_TOKEN by absolute path so this works from cron or any directory
if [ ! -f "$SCRIPT_DIR/.env" ]; then
	print_stamp "ERROR: $SCRIPT_DIR/.env not found"
	exit 1
fi
# shellcheck source=/dev/null
. "$SCRIPT_DIR/.env"
GITHUB_USER="${GITHUB_USER:-}"
GITHUB_TOKEN="${GITHUB_TOKEN:-}"
export GITHUB_TOKEN # the git credential helper below reads it from the environment

cd "$BACKUP_DIR"
print_stamp ""
print_stamp "Beginning backup"

# Build the request as an array (no eval), so '&' stays part of the URL
if [ -n "$GITHUB_TOKEN" ]; then
	API_BASE="https://api.github.com/user/repos?affiliation=owner&"
	CURL_AUTH=(-H "Authorization: Bearer $GITHUB_TOKEN")
elif [ -n "$GITHUB_USER" ]; then
	API_BASE="https://api.github.com/users/$GITHUB_USER/repos?"
	CURL_AUTH=()
else
	print_stamp "ERROR: neither GITHUB_TOKEN nor GITHUB_USER is set in .env"
	exit 1
fi

REPOS=()
PAGE=1
while true; do
	RESPONSE=$(curl -sS -w '\n%{http_code}' "${CURL_AUTH[@]}" \
		-H "Accept: application/vnd.github+json" \
		"${API_BASE}per_page=${PAGE_SIZE}&page=${PAGE}")
	HTTP_CODE="${RESPONSE##*$'\n'}"
	BODY="${RESPONSE%$'\n'*}"

	if [ "$HTTP_CODE" != "200" ]; then
		print_stamp "ERROR: GitHub API returned HTTP $HTTP_CODE on page $PAGE:"
		echo "$BODY"
		exit 1
	fi

	mapfile -t PAGE_REPOS < <(grep -o '"clone_url": *"[^"]*"' <<< "$BODY" | cut -d'"' -f4)

	if [ ${#PAGE_REPOS[@]} -eq 0 ]; then
		break
	fi

	REPOS+=("${PAGE_REPOS[@]}")
	print_stamp "Fetched page $PAGE: ${#PAGE_REPOS[@]} repositories"

	if [ ${#PAGE_REPOS[@]} -lt "$PAGE_SIZE" ]; then
		break
	fi
	PAGE=$((PAGE + 1))
done

if [ ${#REPOS[@]} -eq 0 ]; then
	print_stamp "ERROR: API request succeeded but returned no repositories"
	exit 1
fi
print_stamp "Found ${#REPOS[@]} repositories"

# Run git with the token supplied by a one-off credential helper,
# so it never appears in a URL, the process list, or .git/config
git_auth() {
	if [ -n "$GITHUB_TOKEN" ]; then
		git -c credential.helper= \
			-c credential.helper='!f() { echo username=x-access-token; echo "password=$GITHUB_TOKEN"; }; f' \
			"$@"
	else
		git "$@"
	fi
}

FAILED=()
for REPO_URL in "${REPOS[@]}"; do
	REPO_NAME=$(basename "$REPO_URL" .git)

	if [ -d "$REPO_NAME" ]; then
		print_stamp "Updating $REPO_NAME"
		if ! git_auth -C "$REPO_NAME" remote update --prune; then
			FAILED+=("$REPO_NAME")
		fi
	else
		print_stamp "Cloning $REPO_NAME"
		if ! git_auth clone --mirror "$REPO_URL" "$REPO_NAME"; then
			FAILED+=("$REPO_NAME")
		fi
	fi
done

if [ ${#FAILED[@]} -gt 0 ]; then
	print_stamp "Finished with ${#FAILED[@]} failure(s): ${FAILED[*]}"
	exit 1
fi

print_stamp "Done: ${#REPOS[@]} repositories backed up"