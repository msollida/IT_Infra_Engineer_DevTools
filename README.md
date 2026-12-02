# IT_Infra_Engineer_DevTools
IT Infrastructure engineering development, IaC &amp; CaC tools. Managed by Cloud Delivery


# Standard Operating Procedure: Git & VS Code Workflow

## 1. Purpose & Common Goal
The primary objective of this standard operating procedure (SOP) is to establish a unified, predictable, and resilient workflow for managing stored scripts and application code repositories using Git and Visual Studio Code (VS Code). 

Adhering to these standards ensures:
* **Traceability:** Every change to production scripts or codebase is documented, attributed, and reversible.
* **Consistency:** All team members share identical editor configurations, formatting rules, and branching models.
* **Resilience:** Rapid, standardized failback procedures minimize downtime and data loss when bad code or broken scripts are deployed.

---

## 2. Environment Onboarding & Repository Initialization
New team members should initialize their local Git identity, clone this tooling repository, and create their initial personal/working repository using `PowerShell_Repo_Initialize.ps1`.

### Automated Setup (`PowerShell_Repo_Initialize.ps1`)
Running `PowerShell_Repo_Initialize.ps1` performs the following setup steps:
1. **Global Git Configuration:** Prompts for your global `user.name` and `user.email`. If an existing global Git configuration differs, it backs up the original file to `original_GIT_config` before updating.
2. **Tooling Repository Clone:** Clones `IT_Infra_Engineer_DevTools` into your chosen parent directory (or validates the existing clone if already present).
3. **New Local Repository Creation:** Initializes a new local repository (defaulting to `<username>_firstrepo`) with `main` explicitly configured as the initial default branch (`git init -b main`).
4. **VS Code Workspace Generation:** Creates or extends a `.code-workspace` file containing both `IT_Infra_Engineer_DevTools` and your newly initialized repository, then automatically opens the workspace in VS Code.

### Publishing the New Repository to GitHub from VS Code
Because `PowerShell_Repo_Initialize.ps1` initializes the new repository locally without a remote origin, complete the following steps in VS Code to publish it to GitHub:
1. **Create an Initial File:** GitHub requires at least one file and commit before publishing. In the VS Code **Explorer** (`Ctrl+Shift+E`), create a `README.md` inside your new repository folder.
2. **Stage and Commit:** Open **Source Control** (`Ctrl+Shift+G`), locate the section for your new repository, stage the file (`+`), enter an initial commit message (e.g., `docs: initial commit`), and click **Commit**.
3. **Publish Branch:** Click **Publish Branch** under your new repository's Source Control section, authenticate with GitHub if prompted, and choose whether to publish as a **private** or **public** repository. VS Code will create the remote repository on GitHub, configure `origin`, and push your `main` branch.

---

## 3. VS Code Standardization & Best Practices
To prevent environment drift ("it works on my machine") and formatting noise in Git diffs, all repositories must include standardized workspace configurations.

### Required Workspace Files
Every repository root must contain a `.vscode/` directory with the following committed files:
* **`.vscode/extensions.json`**: Recommends essential extensions (e.g., `eamodio.gitlens`, `ms-vscode.powershell`, `redhat.vscode-yaml`, `hashicorp.terraform`) so VS Code prompts developers to install them upon opening the folder.
* **`.vscode/settings.json`**: Enforces project-level editor behavior:
  * `"editor.formatOnSave": true`
  * `"files.trimTrailingWhitespace": true`
  * `"files.insertFinalNewline": true`
  * `"files.eol": "\n"` (Prevents CRLF/LF cross-platform line-ending conflicts)
  * `"git.autofetch": true`
  * `"git.confirmSync": false`

### Integrated Git & Editor Practices in VS Code
* **Stage Changes Selectively:** Use VS Code's Source Control view (`Ctrl+Shift+G` / `Cmd+Shift+G`) to review diffs line-by-line before staging (`+`). Never blindly stage all files (`git add .`) without reviewing for unintended debug code or local configuration changes.
* **Leverage Built-In Linters & Static Analysis:** Resolve warnings in the **Problems** panel (`Ctrl+Shift+M`) before committing—such as PSScriptAnalyzer rules for PowerShell, `shellcheck` for Bash, or `tflint` for Terraform.
* **Use Multi-Root Workspaces (`.code-workspace`):** Group related repositories (e.g., core tooling + active project repo) into a single workspace to run cross-repo searches and maintain unified terminal sessions.
* **Credential & Secret Hygiene:** Never commit `.env` files, API keys, tokens, or passwords. Maintain an up-to-date `.gitignore` file in every repository root.

---

## 4. Code Repositories, GitHub & Branching Strategy
We utilize a simplified **Trunk-Based / Feature-Branch** workflow to keep the primary branch deployable at all times.

| Branch Type | Naming Convention | Purpose | Merge Target |
| :--- | :--- | :--- | :--- |
| **Main / Trunk** | `main` | Production-ready, stable code. Direct commits are prohibited. | N/A (Protected) |
| **Feature / Update** | `feat/<ticket-or-topic>` | New functionality or script enhancements. | `main` via Pull Request |
| **Bugfix** | `fix/<ticket-or-topic>` | Non-critical bug fixes. | `main` via Pull Request |
| **Hotfix** | `hotfix/<issue>` | Urgent production fixes requiring immediate deployment. | `main` via expedited PR |

### Commit Message Standard
All commits must follow the **Conventional Commits** specification for automated changelog generation and clear history scanning:
* `feat: add automated backup rotation script`
* `fix: resolve timeout error in API polling loop`
* `docs: update README with environment setup steps`
* `chore: update dependencies and VS Code settings`

### GitHub & Repository Hygiene Best Practices
* **Pull Request (PR) Discipline:**
  * Keep PRs small, focused, and atomic (one logical change per PR) so reviewers can thoroughly inspect changes.
  * Complete a self-review of your diff in GitHub before requesting peer review, and include testing evidence (e.g., `-WhatIf` output or sandbox execution logs) in the PR description.
  * Require at least one peer approval and passing CI/linting checks before merging into `main`.
* **Branch Lifecycle Management:**
  * Sync your feature branch frequently with `main` (`git fetch origin && git rebase origin/main`) to avoid massive merge conflicts.
  * Delete remote and local feature branches immediately after merging a PR to prevent stale branch clutter.
* **Repository Structure & Security:**
  * Avoid committing large binary artifacts (`.exe`, `.zip`, `.iso`, `.vhdx`); store binaries in an artifact registry or package feed instead.
  * Enable GitHub **Secret Scanning** and **Push Protection** to block accidental credential pushes before they enter the commit history.
  * Use a `CODEOWNERS` file in critical infrastructure repositories to automatically assign domain experts to PR reviews.

---

## 5. Scripting & IaC Best Practices
Standalone utility, automation, and operational scripts (e.g., PowerShell, Bash, Python) and Infrastructure-as-Code (IaC) templates are treated with the same rigor as full software applications—never edited directly on production servers.

1. **Centralized Storage & Modularity:** Store all operational scripts in a dedicated, version-controlled repository categorized by function or platform. Break complex logic into reusable functions or modules rather than monolithic scripts.
2. **Header Documentation:** Every script must begin with a standardized comment block detailing:
   * **Purpose:** What the script does.
   * **Author & Date:** Initial creator and last modified date.
   * **Dependencies:** Required runtime versions, modules, or RBAC permissions.
   * **Usage Example:** Exact command-line execution syntax.
3. **Idempotency & Dry-Run Support:** Scripts that modify state (databases, file systems, cloud infrastructure) must be idempotent (safe to run multiple times without unintended side effects) and should support `--dry-run` or PowerShell's `[CmdletBinding(SupportsShouldProcess)]` (`-WhatIf` / `-Confirm`).
4. **Defensive Error Handling & Logging:**
   * Fail fast on unexpected errors (e.g., `$ErrorActionPreference = 'Stop'` in PowerShell, `set -euo pipefail` in Bash).
   * Write structured, timestamped logs to standard output or a dedicated log path, avoiding raw `Write-Host` where pipeline output may be consumed programmatically.
5. **Parameterization Over Hardcoding:** Never hardcode environment-specific values (hostnames, subscription IDs, file paths, or credentials). Expose inputs via typed parameters, environment variables, or secure secret vaults (e.g., Azure Key Vault, AWS Secrets Manager).
6. **Release Tagging:** Production-ready versions of critical scripts must be tagged using Semantic Versioning (e.g., `v1.2.0`) so deployment pipelines pull verified snapshots rather than mutable branch heads.

---

## 6. Failback & Recovery Procedures
When a merged commit or updated script introduces a regression, follow the appropriate failback tier immediately. **Do not attempt to "fix forward" under pressure unless the root cause is trivial and verified.**

### Tier 1: Reverting a Bad Commit (Safe & Preferred)
Use `git revert` when bad code has already been pushed to a shared branch (`main`). This creates a new commit that undoes the changes without rewriting shared history.

1. Identify the offending commit hash via VS Code's **Git Graph / Timeline** view or terminal:
   ```bash
   git log -n 5 --oneline
   ```
2. Create a revert branch from `main` and revert the offending commit:
   ```bash
   git checkout -b fix/revert-<short-hash> origin/main
   git revert <commit-hash>
   ```
3. Push the revert branch and open an expedited Pull Request to `main`.

### Tier 2: Rolling Back via Release Tags
If a production pipeline or scheduled task relies on a tagged release, repoint the deployment target to the previous known-good Semantic Version tag (e.g., rolling back from `v1.3.0` to `v1.2.1`) while investigating the regression offline.
