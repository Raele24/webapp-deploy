# Web App Deploy Agent Kit

This kit provides a portable agent skill for setting up or updating build and deployment workflows across web app repositories. The skill inspects the project, asks only for decisions that cannot be established from its files, and keeps changes limited to the targets selected by the user.

## Requirements

- Windows
- Windows PowerShell 5.1 or PowerShell 7+

## Install interactively

From the repository root, run:

```powershell
.\scripts\install-webapp-deploy-skill.ps1
```

In an interactive terminal, the wizard asks whether to install/update or uninstall, the installation scope, the agents, and the target path when needed. It shows a summary and asks for confirmation before proceeding.

The wizard defaults to **preview mode**. Accepting the preview option shows the planned changes without writing files. Choose "no" to that option to continue with the actual installation or removal. You can also use PowerShell's `-WhatIf` parameter directly.

If the wizard is unavailable or not wanted, use the parameters below.

## Install for your user account

Install for all supported agents:

```powershell
.\scripts\install-webapp-deploy-skill.ps1 -Scope user
```

Select agents:

```powershell
.\scripts\install-webapp-deploy-skill.ps1 -Agent codex,claude-code
```

Preview without writing:

```powershell
.\scripts\install-webapp-deploy-skill.ps1 -Agent copilot -WhatIf
```

The installer copies the skill to personal skill directories. It does not install dependencies, configure credentials, or deploy an application.

If a skill directory already exists, installation stops rather than overwriting it. To update the existing `SKILL.md`, explicitly use `-Force`; other files in the directory are preserved:

```powershell
.\scripts\install-webapp-deploy-skill.ps1 -Force
```

## Install in a project

Project installation makes the skill available to collaborators using a compatible agent:

```powershell
.\scripts\install-webapp-deploy-skill.ps1 `
  -Scope project `
  -ProjectPath 'C:\path\to\project'
```

Codex and Antigravity share `.agents/skills/` in a project. Claude Code uses `.claude/skills/`, and Copilot in VS Code uses `.github/skills/`.

## Uninstall

Remove the skill for selected agents:

```powershell
.\scripts\install-webapp-deploy-skill.ps1 -Uninstall -Agent copilot
```

To remove project installations, pass `-Scope project` and the same `-ProjectPath` used during installation. Uninstall removes only this skill's `SKILL.md`; it removes the skill directory only when that directory is empty. Other files are left untouched. Use `-WhatIf` to preview removal.

## Agent discovery locations

| Agent | Personal skill directory |
| --- | --- |
| Codex | `$HOME/.agents/skills/` |
| Claude Code | `$HOME/.claude/skills/` |
| Google Antigravity | `$HOME/.gemini/config/skills/` |
| GitHub Copilot in VS Code | `$HOME/.copilot/skills/` |

The skill follows the open `SKILL.md` format. Hosts may need to refresh or restart before a newly installed skill appears.

## Verify the installer

Run the dependency-free PowerShell test script from the repository root:

```powershell
.\scripts\test-install-webapp-deploy-skill.ps1
```

GitHub Actions runs this test with both Windows PowerShell 5.1 and PowerShell 7.

## Publishing checklist

- Review [CHANGELOG.md](./CHANGELOG.md) and choose a release version/tag.
- Confirm the Actions workflow passes on both PowerShell versions.
- Verify the release archive contains the scripts, skill, README, changelog, and [LICENSE](./LICENSE).
- Create a GitHub Release from the matching version tag.

The repository URL and release version are intentionally not hard-coded here; add a repository badge once the public repository URL is known.

## License

This project is released under the MIT License. See [LICENSE](./LICENSE).
