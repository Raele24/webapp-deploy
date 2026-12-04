$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$installer = Join-Path $PSScriptRoot 'install-webapp-deploy-skill.ps1'
if (-not (Test-Path -LiteralPath $installer -PathType Leaf)) {
    throw "Installer script not found: $installer"
}

$testRoot = Join-Path $env:TEMP ("webapp-deploy-skill-test-" + [guid]::NewGuid().ToString('N'))
$homeDirectory = Join-Path $testRoot 'home'
$selectedHome = Join-Path $testRoot 'selected-home'
$previewHome = Join-Path $testRoot 'preview-home'
$uninstallHome = Join-Path $testRoot 'uninstall-home'
$projectDirectory = Join-Path $testRoot 'project'
$invalidProjectDirectory = Join-Path $testRoot 'missing-project'
$invalidHomeDirectory = Join-Path $testRoot 'missing-home'
$skillSource = Join-Path (Split-Path -Parent $PSScriptRoot) 'skills\webapp-deploy-setup\SKILL.md'

function Assert-True {
    param(
        [bool]$Condition,
        [string]$Message
    )

    if (-not $Condition) {
        throw $Message
    }
}

try {
    New-Item -ItemType Directory -Path $homeDirectory, $selectedHome, $previewHome, $uninstallHome, $projectDirectory -Force | Out-Null

    & $installer -Scope user -HomeDirectory $homeDirectory -Agent all | Out-Null

    $userSkillPaths = @(
        (Join-Path $homeDirectory '.agents\skills\webapp-deploy-setup\SKILL.md'),
        (Join-Path $homeDirectory '.claude\skills\webapp-deploy-setup\SKILL.md'),
        (Join-Path $homeDirectory '.gemini\config\skills\webapp-deploy-setup\SKILL.md'),
        (Join-Path $homeDirectory '.copilot\skills\webapp-deploy-setup\SKILL.md')
    )
    $expectedSkill = Get-Content -LiteralPath $skillSource -Raw

    foreach ($path in $userSkillPaths) {
        Assert-True (Test-Path -LiteralPath $path -PathType Leaf) "Missing installed skill: $path"
        Assert-True ((Get-Content -LiteralPath $path -Raw) -ceq $expectedSkill) "Unexpected skill contents: $path"
    }

    & $installer -Scope user -HomeDirectory $selectedHome -Agent copilot | Out-Null
    $selectedSkill = Join-Path $selectedHome '.copilot\skills\webapp-deploy-setup\SKILL.md'
    $unselectedSkill = Join-Path $selectedHome '.agents\skills\webapp-deploy-setup\SKILL.md'
    Assert-True (Test-Path -LiteralPath $selectedSkill -PathType Leaf) 'The selected agent did not receive the skill.'
    Assert-True (-not (Test-Path -LiteralPath $unselectedSkill)) 'An unselected agent received the skill.'

    & $installer -Scope user -HomeDirectory $previewHome -Agent copilot -WhatIf | Out-Null
    Assert-True (-not (Test-Path -LiteralPath (Join-Path $previewHome '.copilot\skills\webapp-deploy-setup'))) 'WhatIf created a destination.'

    Set-Content -LiteralPath $userSkillPaths[0] -Value 'local change' -NoNewline
    $refusedOverwrite = $false
    try {
        & $installer -Scope user -HomeDirectory $homeDirectory -Agent codex | Out-Null
    } catch {
        $refusedOverwrite = $true
    }
    Assert-True $refusedOverwrite 'An existing installation should require -Force before updating.'
    Assert-True ((Get-Content -LiteralPath $userSkillPaths[0] -Raw) -ceq 'local change') 'A refused update changed the existing skill.'

    & $installer -Scope user -HomeDirectory $homeDirectory -Agent codex -WhatIf | Out-Null
    Assert-True ((Get-Content -LiteralPath $userSkillPaths[0] -Raw) -ceq 'local change') 'WhatIf changed the existing skill.'

    $localFile = Join-Path (Split-Path -Parent $userSkillPaths[0]) 'local-note.txt'
    Set-Content -LiteralPath $localFile -Value 'keep me'
    & $installer -Scope user -HomeDirectory $homeDirectory -Agent codex -Force | Out-Null
    Assert-True ((Get-Content -LiteralPath $userSkillPaths[0] -Raw) -ceq $expectedSkill) 'The forced update did not install the current skill.'
    Assert-True (Test-Path -LiteralPath $localFile -PathType Leaf) 'The forced update removed an unrelated file.'

    & $installer -Scope user -HomeDirectory $uninstallHome -Agent copilot | Out-Null
    $uninstallDirectory = Join-Path $uninstallHome '.copilot\skills\webapp-deploy-setup'
    $uninstallSkill = Join-Path $uninstallDirectory 'SKILL.md'
    $uninstallNote = Join-Path $uninstallDirectory 'keep.txt'
    Set-Content -LiteralPath $uninstallNote -Value 'keep me'
    & $installer -Scope user -HomeDirectory $uninstallHome -Agent copilot -Uninstall -WhatIf | Out-Null
    Assert-True (Test-Path -LiteralPath $uninstallSkill -PathType Leaf) 'Uninstall WhatIf removed the skill.'
    & $installer -Scope user -HomeDirectory $uninstallHome -Agent copilot -Uninstall | Out-Null
    Assert-True (-not (Test-Path -LiteralPath $uninstallSkill)) 'Uninstall did not remove the skill file.'
    Assert-True (Test-Path -LiteralPath $uninstallNote -PathType Leaf) 'Uninstall removed an unrelated file.'
    Assert-True (Test-Path -LiteralPath $uninstallDirectory -PathType Container) 'Uninstall removed a non-empty skill directory.'

    $emptyUninstallHome = Join-Path $testRoot 'empty-uninstall-home'
    New-Item -ItemType Directory -Path $emptyUninstallHome -Force | Out-Null
    & $installer -Scope user -HomeDirectory $emptyUninstallHome -Agent copilot | Out-Null
    $emptyUninstallDirectory = Join-Path $emptyUninstallHome '.copilot\skills\webapp-deploy-setup'
    & $installer -Scope user -HomeDirectory $emptyUninstallHome -Agent copilot -Uninstall | Out-Null
    Assert-True (-not (Test-Path -LiteralPath $emptyUninstallDirectory)) 'Uninstall did not remove the empty skill directory.'

    $wizardConflict = $false
    try {
        & $installer -Wizard -NonInteractive | Out-Null
    } catch {
        $wizardConflict = $true
    }
    Assert-True $wizardConflict 'Wizard and NonInteractive should not be accepted together.'

    $invalidAgentRejected = $false
    try {
        & $installer -Scope user -HomeDirectory $selectedHome -Agent invalid-agent | Out-Null
    } catch {
        $invalidAgentRejected = $true
    }
    Assert-True $invalidAgentRejected 'An unsupported agent should be rejected.'

    $missingProjectRejected = $false
    try {
        & $installer -Scope project -ProjectPath $invalidProjectDirectory -Agent copilot | Out-Null
    } catch {
        $missingProjectRejected = $true
    }
    Assert-True $missingProjectRejected 'A missing project directory should be rejected.'

    $missingHomeRejected = $false
    try {
        & $installer -Scope user -HomeDirectory $invalidHomeDirectory -Agent copilot | Out-Null
    } catch {
        $missingHomeRejected = $true
    }
    Assert-True $missingHomeRejected 'A missing home directory should be rejected.'

    & $installer -Scope project -ProjectPath $projectDirectory -Agent all | Out-Null

    $projectSkillPaths = @(
        (Join-Path $projectDirectory '.agents\skills\webapp-deploy-setup\SKILL.md'),
        (Join-Path $projectDirectory '.claude\skills\webapp-deploy-setup\SKILL.md'),
        (Join-Path $projectDirectory '.agents\skills\webapp-deploy-setup\SKILL.md'),
        (Join-Path $projectDirectory '.github\skills\webapp-deploy-setup\SKILL.md')
    )
    foreach ($path in $projectSkillPaths) {
        Assert-True (Test-Path -LiteralPath $path -PathType Leaf) "Missing project skill: $path"
        Assert-True ((Get-Content -LiteralPath $path -Raw) -ceq $expectedSkill) "Unexpected project skill contents: $path"
    }

    Write-Output 'All installer tests passed.'
} finally {
    if (Test-Path -LiteralPath $testRoot -PathType Container) {
        Remove-Item -LiteralPath $testRoot -Recurse -Force
    }
}
