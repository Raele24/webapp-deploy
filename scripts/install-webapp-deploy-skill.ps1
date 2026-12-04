<#
.SYNOPSIS
Installs, updates, or removes the webapp-deploy-setup skill.

.DESCRIPTION
Installs the skill for supported agents in the current user's home directory or
in a project directory. By default, running without parameters in an interactive
terminal starts a wizard. Existing installations are preserved unless -Force
is supplied. Uninstall removes only this skill's SKILL.md and its directory
when that directory is empty.

.PARAMETER Agent
Selects one or more agents: codex, claude-code, antigravity, copilot, or all.

.PARAMETER Scope
Selects user-wide installation or installation in a project.

.PARAMETER ProjectPath
Project directory used with -Scope project.

.PARAMETER HomeDirectory
Overrides the home directory used with -Scope user.

.PARAMETER Force
Updates an existing installation without removing other files in its directory.

.PARAMETER Uninstall
Removes the selected skill installation instead of installing it.

.PARAMETER Wizard
Starts the interactive wizard. Requires an interactive terminal.

.PARAMETER NonInteractive
Disables automatic wizard mode when no options are supplied.

.EXAMPLE
.\scripts\install-webapp-deploy-skill.ps1
Starts the wizard in an interactive terminal.

.EXAMPLE
.\scripts\install-webapp-deploy-skill.ps1 -Agent copilot -WhatIf
Previews a user-scope installation for GitHub Copilot.

.EXAMPLE
.\scripts\install-webapp-deploy-skill.ps1 -Scope project -ProjectPath C:\src\my-app
Installs the skill in the project for all supported agents.

.EXAMPLE
.\scripts\install-webapp-deploy-skill.ps1 -Uninstall -Scope user -Agent copilot
Removes the user-scope installation for GitHub Copilot.
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [ValidateSet('codex', 'claude-code', 'antigravity', 'copilot', 'all')]
    [string[]]$Agent = @('all'),

    [ValidateSet('user', 'project')]
    [string]$Scope = 'user',

    [string]$ProjectPath,

    [string]$HomeDirectory,

    [switch]$Force,

    [switch]$Uninstall,

    [switch]$Wizard,

    [switch]$NonInteractive
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$skillName = 'webapp-deploy-setup'
$skillSource = Join-Path $PSScriptRoot '..\skills\webapp-deploy-setup\SKILL.md'

function Test-InteractiveTerminal {
    if (-not [Environment]::UserInteractive) {
        return $false
    }
    if ($Host.Name -match 'ServerRemoteHost|NonInteractive') {
        return $false
    }
    try {
        if ([Console]::IsInputRedirected -or [Console]::IsOutputRedirected) {
            return $false
        }
    } catch {
        return $false
    }
    return $true
}

function Read-Choice {
    param(
        [Parameter(Mandatory)]
        [string]$Prompt,

        [Parameter(Mandatory)]
        [string[]]$Choices,

        [Parameter(Mandatory)]
        [string]$Default
    )

    $choiceMap = @{ }
    for ($i = 0; $i -lt $Choices.Count; $i++) {
        $number = ($i + 1).ToString()
        $choiceMap[$number] = $Choices[$i]
        Write-Host "  $number. $($Choices[$i])"
    }

    while ($true) {
        $answer = Read-Host "$Prompt [$Default]"
        if ([string]::IsNullOrWhiteSpace($answer)) {
            $answer = $Default
        }
        if ($choiceMap.ContainsKey($answer)) {
            return $choiceMap[$answer]
        }
        Write-Host "Invalid selection. Enter a number from 1 to $($Choices.Count)." -ForegroundColor Yellow
    }
}

function Read-YesNo {
    param(
        [Parameter(Mandatory)]
        [string]$Prompt,

        [bool]$Default = $false
    )

    $defaultText = if ($Default) { 'Y/n' } else { 'y/N' }
    while ($true) {
        $answer = Read-Host "$Prompt [$defaultText]"
        if ([string]::IsNullOrWhiteSpace($answer)) {
            return $Default
        }
        switch ($answer.Trim().ToLowerInvariant()) {
            { $_ -in @('y', 'yes') } { return $true }
            { $_ -in @('n', 'no') } { return $false }
            default { Write-Host 'Please answer y or n.' -ForegroundColor Yellow }
        }
    }
}

if ($Wizard -and $NonInteractive) {
    throw '-Wizard and -NonInteractive cannot be used together.'
}

if ($PSBoundParameters.Count -eq 0 -and (Test-InteractiveTerminal) -and -not $NonInteractive) {
    $Wizard = $true
}

if ($Wizard) {
    if (-not (Test-InteractiveTerminal)) {
        throw 'Interactive wizard mode requires an interactive terminal. Use -NonInteractive or pass the installation options explicitly.'
    }

    Write-Host ''
    Write-Host '============================================' -ForegroundColor Cyan
    Write-Host ' Web App Deploy Skill - Installer Wizard' -ForegroundColor Cyan
    Write-Host '============================================'
    Write-Host ''

    if (-not $Uninstall) {
        $operation = Read-Choice `
            -Prompt '1. What would you like to do?' `
            -Choices @('Install or update', 'Uninstall') `
            -Default '1'
        $Uninstall = $operation -eq 'Uninstall'
    }

    Write-Host ''
    $scopeChoice = Read-Choice `
        -Prompt '2. Where should the skill be managed?' `
        -Choices @('User', 'Project') `
        -Default '1'
    $Scope = if ($scopeChoice -eq 'User') { 'user' } else { 'project' }

    Write-Host ''
    $agentSelection = Read-Choice `
        -Prompt '3. Which agents?' `
        -Choices @('All', 'codex', 'claude-code', 'antigravity', 'copilot', 'Custom selection') `
        -Default '1'

    if ($agentSelection -eq 'Custom selection') {
        Write-Host '  Available values: codex, claude-code, antigravity, copilot'
        $customAgentText = Read-Host '  Enter agent names separated by commas'
        $Agent = @(
            $customAgentText.Split(',') |
                ForEach-Object { $_.Trim().ToLowerInvariant() } |
                Where-Object { $_ }
        )
        if ($Agent.Count -eq 0) {
            throw 'Select at least one agent.'
        }
        $validAgents = @('codex', 'claude-code', 'antigravity', 'copilot')
        $invalidAgents = @($Agent | Where-Object { $_ -notin $validAgents })
        if ($invalidAgents.Count -gt 0) {
            throw "Agente non valido: $($invalidAgents -join ', ')."
        }
    } else {
        $Agent = if ($agentSelection -eq 'All') { @('all') } else { @($agentSelection) }
    }

    Write-Host ''
    if ($Scope -eq 'project') {
        do {
            $ProjectPath = Read-Host '4. Project directory path'
        } while ([string]::IsNullOrWhiteSpace($ProjectPath))
    } else {
        $useCustomHome = Read-YesNo `
            -Prompt '4. Use a different home directory?' `
            -Default $false
        if ($useCustomHome) {
            $HomeDirectory = Read-Host '  Home directory path'
        }
    }

    $preview = Read-YesNo `
        -Prompt 'Preview changes only (do not modify files)?' `
        -Default $true

    if (-not $Uninstall) {
        $Force = Read-YesNo `
            -Prompt 'Update any existing installations (-Force)?' `
            -Default $false
    }

    Write-Host ''
    Write-Host 'Summary:' -ForegroundColor Cyan
    Write-Host "  Operation: $(if ($Uninstall) { 'Uninstall' } else { 'Install/update' })"
    Write-Host "  Scope: $Scope"
    Write-Host "  Agents: $($Agent -join ', ')"
    if ($Scope -eq 'project') {
        Write-Host "  Progetto: $ProjectPath"
    } elseif (-not [string]::IsNullOrWhiteSpace($HomeDirectory)) {
        Write-Host "  Home: $HomeDirectory"
    } else {
        Write-Host "  Home: $HOME"
    }
    Write-Host "  Mode: $(if ($preview) { 'Preview' } else { 'Apply changes' })"
    Write-Host ''

    $confirmed = Read-YesNo -Prompt 'Continue?' -Default $true
    if (-not $confirmed) {
        Write-Host 'Operation cancelled.' -ForegroundColor Yellow
        return
    }
    if ($preview) {
        $WhatIfPreference = $true
    }
}

$allAgents = @('codex', 'claude-code', 'antigravity', 'copilot')
if ($Agent -contains 'all') {
    $selectedAgents = $allAgents
} else {
    $selectedAgents = @($Agent | Select-Object -Unique)
}
if ($selectedAgents.Count -eq 0) {
    throw 'Select at least one agent.'
}

if (-not $Uninstall -and -not (Test-Path -LiteralPath $skillSource -PathType Leaf)) {
    throw "Skill source not found: $skillSource"
}
if (-not $Uninstall) {
    $skillSource = (Resolve-Path -LiteralPath $skillSource).Path
}

if ($Scope -eq 'project') {
    if ([string]::IsNullOrWhiteSpace($ProjectPath)) {
        throw 'ProjectPath is required when Scope is project.'
    }
    if (-not (Test-Path -LiteralPath $ProjectPath -PathType Container)) {
        throw "Project directory not found: $ProjectPath"
    }

    $projectRoot = (Resolve-Path -LiteralPath $ProjectPath).Path
    $relativeSkillRoots = @{
        'codex' = '.agents\skills'
        'claude-code' = '.claude\skills'
        'antigravity' = '.agents\skills'
        'copilot' = '.github\skills'
    }
    $destinations = @(
        $selectedAgents |
            ForEach-Object { Join-Path $projectRoot (Join-Path $relativeSkillRoots[$_] $skillName) } |
            Sort-Object -Unique
    )
} else {
    if (-not [string]::IsNullOrWhiteSpace($ProjectPath)) {
        throw 'ProjectPath can only be used when Scope is project.'
    }
    if ([string]::IsNullOrWhiteSpace($HomeDirectory)) {
        $HomeDirectory = $HOME
    }
    if (-not (Test-Path -LiteralPath $HomeDirectory -PathType Container)) {
        throw "Home directory not found: $HomeDirectory"
    }

    $homeRoot = (Resolve-Path -LiteralPath $HomeDirectory).Path
    $relativeSkillRoots = @{
        'codex' = '.agents\skills'
        'claude-code' = '.claude\skills'
        'antigravity' = '.gemini\config\skills'
        'copilot' = '.copilot\skills'
    }
    $destinations = @(
        $selectedAgents |
            ForEach-Object { Join-Path $homeRoot (Join-Path $relativeSkillRoots[$_] $skillName) } |
            Sort-Object -Unique
    )
}

foreach ($destination in $destinations) {
    if ((Test-Path -LiteralPath $destination) -and
        -not (Test-Path -LiteralPath $destination -PathType Container)) {
        throw "Skill destination exists but is not a directory: $destination"
    }
    if (-not $Uninstall -and
        (Test-Path -LiteralPath $destination) -and
        -not $Force -and
        -not $WhatIfPreference) {
        throw "Skill destination already exists. Use -Force to update it without removing other files: $destination"
    }
}

foreach ($destination in $destinations) {
    if ($Uninstall) {
        $skillFile = Join-Path $destination 'SKILL.md'
        if (-not (Test-Path -LiteralPath $skillFile -PathType Leaf)) {
            Write-Output "No installation found at $destination"
            continue
        }
        if ($PSCmdlet.ShouldProcess($skillFile, 'Remove installed skill file')) {
            Remove-Item -LiteralPath $skillFile
            if (-not (Get-ChildItem -LiteralPath $destination -Force | Select-Object -First 1)) {
                if ($PSCmdlet.ShouldProcess($destination, 'Remove empty skill directory')) {
                    Remove-Item -LiteralPath $destination
                }
            }
            Write-Output "Uninstalled $skillName from $destination"
        }
    } elseif ($PSCmdlet.ShouldProcess($destination, "Install or update $skillName")) {
        New-Item -ItemType Directory -Path $destination -Force | Out-Null
        Copy-Item -LiteralPath $skillSource -Destination (Join-Path $destination 'SKILL.md') -Force
        Write-Output "Installed $skillName to $destination"
    }
}
