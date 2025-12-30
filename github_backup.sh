#!/bin/bash

: << EOF
Download all data from a given github account.
Used to act as a backup for my github. If I want to be careful I could set up a cron job to run this repeatedly.
EOF

# print with an attached timestamp
print_stamp() {
	timestamp=$(date '+%Y-%m-%d %H:%M:%S')
	echo "$timestamp: $1"
}

# set the directory where the backup are going to be made
BACKUP_DIR="$HOME/Documents/Programming/github_backup" # should be where this script is run
mkdir -p "$BACKUP_DIR" # creating the backup dir
LOGFILE_NAME="github-backup.log"

print_stamp "Redirecting output to: $BACKUP_DIR/$LOGFILE_NAME"

# redirect all output to a log file
exec >> "$BACKUP_DIR/$LOGFILE_NAME" 2>&1

# exit on error
set -e

# storing to return to later
INITIAL_DIR=$(pwd)

trap 'cd "$INITIAL_DIR"' INT EXIT TERM

# exporting environment variables
. .env # gives the variables GITHUB_USER and GITHUB_TOKEN 

# check that the directory exists
cd "$BACKUP_DIR" # make sure you're in the correct directory

print_stamp ""
print_stamp "Beginning backup: [$(date '+%Y-%m-%d %H:%M:%S')]"
print_stamp ""

# find all available repos on the account
# Build the base curl command depending on authentication
PAGE_SIZE=100 # when using the Github API, a page size of maximum 100 is recommended
if [ -z "$GITHUB_TOKEN" ]; then
	CURL_CMD="curl -s https://api.github.com/users/$GITHUB_USER/repos?per_page=$PAGE_SIZE"
else
	CURL_CMD="curl -s -H \"Authorization: token $GITHUB_TOKEN\" https://api.github.com/user/repos?affiliation=owner&per_page=$PAGE_SIZE"
fi

REPOS=()
PAGE=1
while true; do
	# find the repos on this page
	PAGE_REPOS=($(eval "$CURL_CMD&page=$PAGE" | grep -o '"clone_url": "[^"]*' | cut -d'"' -f4))

	# if no new repos are found, end the loop
	[ ${#PAGE_REPOS[@]} -eq 0 ] && break

	# adding repos found
	REPOS+=("${PAGE_REPOS[@]}")

	print_stamp "Fetched page $PAGE: ${#PAGE_REPOS[@]} repositories"

	# terminating the loop if fewer than PAGE_SIZE repos had been found
	[ ${#PAGE_REPOS[@]} -lt "$PAGE_SIZE" ] && break

	# incrementing the page
	((PAGE++))
done


# echo "${REPOS[@]}" # displaying all available repositories
if [ ${#REPOS[@]} -eq 0 ]; then
	print_stamp "\033[0;31mFound no repositories. Please check your access credentials and network connectivity\033[0m"
	exit 1
else
	print_stamp "Found ${#REPOS[@]} repositories."
fi

for REPO_URL in "${REPOS[@]}"; do
	REPO_NAME=$(basename "$REPO_URL" .git)

	# adding the authentication token into the URL
	if [ -n "$GITHUB_TOKEN" ]; then
		AUTH_URL=$(echo "$REPO_URL" | sed "s|https://|https://${GITHUB_TOKEN}@|")
	else
		AUTH_URL="$REPO_URL"
	fi
	
	if [ -d "$REPO_NAME" ]; then
		print_stamp "Found existing directory for $REPO_NAME. Pulling any further updates"
		cd "$REPO_NAME"
		git remote set-url origin "$AUTH_URL" # adding authentication token
		git remote update --prune
		git remote set-url origin "$REPO_URL" # reverting url to unauthenticated version
		cd ..
	else
		print_stamp "Nothing found for $REPO_NAME. Cloning into new directory"
		git clone --mirror "$AUTH_URL" "$REPO_NAME"
		cd "$REPO_NAME"
		git remote set-url origin "$REPO_URL" # setting the url to be the unauthenticated version
		cd ..
	fi
done

cd "$INITIAL_DIR"

print_stamp "\033[0;32mDone\033[0m"

