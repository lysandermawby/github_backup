# Github Backup

Github isn't only a collaborative development tool. For many, it serves as a valuable record of personal projects, tools, and digital infrastructure that they have built up over years.

Cloning the entirety of one's Github to a local machine should be more common practice. It provides better data sovereignty and gives assurance that the extended mind provided by years of diligent work and communication with digital devices won't be lost in an a single authentication bug.

## Quick Start

You can either download the `github_backup.sh` script, or clone the repository.

```bash
git clone https://github.com/lysandermawby/github_backup.git
```

Then, add your own credentials to an .env file stored in the same repository.

```bash
cp .env.example .env
```

The `GITHUB_USER` field should be set to your Github username, and the `GITHUB_TOKEN` field to a [personal access token](https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/managing-your-personal-access-tokens) given the 'content' and the 'metadata' permissions.

Then, simply execute the script!

```bash
chmod +x github_backup.sh
./github_backup.sh
``` 

This will query the Github API for a list of your repositories, and will locally clone them (as mirror repositories for reduced disk usage) in the directory where the `github_backup.sh` script is located.

