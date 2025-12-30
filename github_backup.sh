#!/bin/bash

: << EOF
Download all data from a given github account.
Used to act as a backup for my github. If I want to be careful I could set up a cron job to run this repeatedly.
EOF

# exit on error
set -e

# storing to return to later
INITIAL_DIR=$(pwd)

trap 'cd "$INITIAL_DIR"' INT EXIT TERM

# exporting environment variables
. .env # gives the variables GITHUB_USER and GITHUB_TOKEN 

# set the directory where the backup are going to be made
BACKUP_DIR="$HOME/Documents/Programming/github_backup" # should be where this script is run
mkdir -p "$BACKUP_DIR" # creating the backup dir
cd "$BACKUP_DIR" # make sure you're in the correct directory

echo ""
echo "Beginning backup: [$(date '+%Y-%m-%d %H:%M:%S')]"
echo ""

# find all available repos on the account
if [ -z "$GITHUB_TOKEN" ]; then
	REPOS=($(curl -s "https://api.github.com/users/$GITHUB_USER/repos?per_page=100" | grep -o '"clone_url": "[^"]*' | cut -d'"' -f4))
else
	REPOS=($(curl -s -H "Authorization: token $GITHUB_TOKEN" "https://api.github.com/user/repos?per_page=100&affiliation=owner" | grep -o '"clone_url": "[^"]*' | cut -d'"' -f4))
fi

# echo "${REPOS[@]}" # displaying all available repositories
if [ ${#REPOS[@]} -eq 0 ]; then
	echo "Found no repositories. Please check your access credentials and network connectivity"
	exit 1
else
	echo "Found ${#REPOS[@]} repositories."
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
		echo "Found existing directory for $REPO_NAME. Pulling any further updates"
		cd "$REPO_NAME"
		git remote set-url origin "$AUTH_URL" # adding authentication token
		git remote update --prune
		git remote set-url origin "$REPO_URL" # reverting url to unauthenticated version
		cd ..
	else
		echo "Nothing found for $REPO_NAME. Cloning into new directory"
		git clone --mirror "$AUTH_URL" "$REPO_NAME"
		cd "$REPO_NAME"
		git remote set-url origin "$REPO_URL" # setting the url to be the unauthenticated version
		cd ..
	fi
done

cd "$INITIAL_DIR"

echo -e "\033[0;32mDone\033[0m"


