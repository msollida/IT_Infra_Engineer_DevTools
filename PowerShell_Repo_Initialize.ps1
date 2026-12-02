$repoUrl = "https://github.com/msollida/IT_Infra_Engineer_DevTools.git"
$repoName = (($repoUrl.TrimEnd('/') -split '/')[-1] -replace '\.git$', '')
$gitUserName = Read-Host "What name should Git use globally?"
$gitUserEmail = Read-Host "What email should Git use globally?"
$repoPath = Read-Host "Where should the first repository folder be created? (parent directory)"

$defaultNewRepoName = "$($env:USERNAME)_firstrepo"
$newRepoName = Read-Host "Name for the new repository [$defaultNewRepoName]"
if ([string]::IsNullOrWhiteSpace($newRepoName)) {
    $newRepoName = $defaultNewRepoName
}
if ($newRepoName -in @(".", "..") -or $newRepoName.IndexOfAny([System.IO.Path]::GetInvalidFileNameChars()) -ge 0) {
    throw "The repository name is not a valid folder name."
}

$repoPath = [System.IO.Path]::GetFullPath($repoPath)
if (-not (Test-Path -LiteralPath $repoPath -PathType Container)) {
    throw "The parent directory does not exist: $repoPath"
}

$newRepoPath = Join-Path $repoPath $newRepoName
if (Test-Path -LiteralPath $newRepoPath) {
    throw "The new repository folder already exists: $newRepoPath"
}

if ($env:GIT_CONFIG_GLOBAL) {
    $gitConfigPath = [System.IO.Path]::GetFullPath($env:GIT_CONFIG_GLOBAL)
}
else {
    $gitConfigPath = Join-Path $HOME ".gitconfig"
    if (-not (Test-Path -LiteralPath $gitConfigPath) -and $env:XDG_CONFIG_HOME) {
        $xdgGitConfigPath = Join-Path $env:XDG_CONFIG_HOME "git\config"
        if (Test-Path -LiteralPath $xdgGitConfigPath) {
            $gitConfigPath = $xdgGitConfigPath
        }
    }
}

$existingGitUserName = git config --global --get user.name 2>$null
$gitUserNameExitCode = $LASTEXITCODE
if ($gitUserNameExitCode -gt 1) { throw "Failed to read the global Git user name." }
$existingGitUserEmail = git config --global --get user.email 2>$null
$gitUserEmailExitCode = $LASTEXITCODE
if ($gitUserEmailExitCode -gt 1) { throw "Failed to read the global Git user email." }

if ($existingGitUserName -cne $gitUserName -or $existingGitUserEmail -cne $gitUserEmail) {
    if (Test-Path -LiteralPath $gitConfigPath) {
        $backupPath = Join-Path (Split-Path -Parent $gitConfigPath) "original_GIT_config"
        if ([System.IO.Path]::GetFullPath($gitConfigPath) -eq [System.IO.Path]::GetFullPath($backupPath)) {
            throw "The global Git configuration path conflicts with the backup file path."
        }
        Copy-Item -LiteralPath $gitConfigPath -Destination $backupPath -Force -ErrorAction Stop
        Write-Host "Backed up the existing global Git configuration to $backupPath"
    }
}

git config --global user.name $gitUserName
if ($LASTEXITCODE -ne 0) { throw "Failed to set the global Git user name." }
git config --global user.email $gitUserEmail
if ($LASTEXITCODE -ne 0) { throw "Failed to set the global Git user email." }

$repoCheckPath = Join-Path $repoPath $repoName

if (Test-Path -LiteralPath $repoCheckPath) {
    $originUrl = git -C $repoCheckPath remote get-url origin 2>$null
    if ($LASTEXITCODE -ne 0) { throw "The destination exists but is not a Git clone." }
    if ($originUrl -ne $repoUrl) { throw "The destination contains a different repository." }
    Write-Host "Repository already cloned at $repoCheckPath"
}
else {
    git clone $repoUrl $repoCheckPath
    if ($LASTEXITCODE -ne 0) { throw "Git clone failed." }
}

$allWorkspaceFiles = @(Get-ChildItem -LiteralPath $repoPath -Filter "*.code-workspace" -File | Sort-Object Name)
$workspaceFilePath = $null
$includeClonedRepo = $false

if ($allWorkspaceFiles.Count -gt 0) {
    $exactWorkspaceMatches = @()
    $containingWorkspaceMatches = @()

    foreach ($workspaceFile in $allWorkspaceFiles) {
        $candidateWorkspace = Get-Content -LiteralPath $workspaceFile.FullName -Raw | ConvertFrom-Json -ErrorAction Stop
        foreach ($workspaceFolder in @($candidateWorkspace.folders)) {
            if (-not $workspaceFolder.path) { continue }
            if ([System.IO.Path]::IsPathRooted($workspaceFolder.path)) {
                $resolvedWorkspaceFolder = [System.IO.Path]::GetFullPath($workspaceFolder.path)
            }
            else {
                $resolvedWorkspaceFolder = [System.IO.Path]::GetFullPath((Join-Path $workspaceFile.DirectoryName $workspaceFolder.path))
            }

            if ($resolvedWorkspaceFolder -ieq $repoCheckPath) {
                if ($workspaceFile.FullName -notin $exactWorkspaceMatches) {
                    $exactWorkspaceMatches += $workspaceFile.FullName
                }
            }
            elseif ($repoCheckPath.StartsWith($resolvedWorkspaceFolder.TrimEnd('\') + '\', [System.StringComparison]::OrdinalIgnoreCase)) {
                if ($workspaceFile.FullName -notin $containingWorkspaceMatches) {
                    $containingWorkspaceMatches += $workspaceFile.FullName
                }
            }
        }
    }

    if ($exactWorkspaceMatches.Count -eq 1) {
        $workspaceFilePath = $exactWorkspaceMatches[0]
    }
    elseif ($exactWorkspaceMatches.Count -gt 1) {
        throw "More than one VS Code workspace includes the cloned repository. Keep only one matching workspace in $repoPath."
    }
    elseif ($containingWorkspaceMatches.Count -eq 1) {
        $workspaceFilePath = $containingWorkspaceMatches[0]
    }
    elseif ($containingWorkspaceMatches.Count -gt 1) {
        throw "More than one VS Code workspace includes a parent folder of the cloned repository in $repoPath."
    }
    elseif ($allWorkspaceFiles.Count -eq 1) {
        $workspaceFilePath = $allWorkspaceFiles[0].FullName
        $includeClonedRepo = $true
        Write-Host "Using the only workspace found in ${repoPath}: $($allWorkspaceFiles[0].Name)"
    }
    else {
        Write-Host "`nNone of the VS Code workspaces in $repoPath currently include $repoName."
        Write-Host "Available workspace files:"
        for ($i = 0; $i -lt $allWorkspaceFiles.Count; $i++) {
            Write-Host "  [$($i + 1)] $($allWorkspaceFiles[$i].Name)"
        }

        $selectedIndex = $null
        while ($null -eq $selectedIndex) {
            $selection = Read-Host "Select a workspace to use as a base (1-$($allWorkspaceFiles.Count))"
            $parsed = 0
            if ([int]::TryParse($selection, [ref]$parsed) -and $parsed -ge 1 -and $parsed -le $allWorkspaceFiles.Count) {
                $selectedIndex = $parsed - 1
            }
            else {
                Write-Host "Invalid selection. Enter a number between 1 and $($allWorkspaceFiles.Count)."
            }
        }

        $workspaceFilePath = $allWorkspaceFiles[$selectedIndex].FullName
        $includeClonedRepo = $true
    }

    $workspaceOutputPath = Join-Path $repoPath "$newRepoName.code-workspace"
}
else {
    Write-Host "No existing .code-workspace files found in $repoPath. Creating a new workspace for $($env:USERNAME)."
    $workspaceOutputPath = Join-Path $repoPath "$($env:USERNAME).code-workspace"
}

if (Test-Path -LiteralPath $workspaceOutputPath) {
    throw "A workspace file already exists at $workspaceOutputPath"
}

git init -b main $newRepoPath
if ($LASTEXITCODE -ne 0) { throw "Failed to initialize the new repository." }

$workspaceFolders = @()

if ($workspaceFilePath) {
    $workspace = Get-Content -LiteralPath $workspaceFilePath -Raw | ConvertFrom-Json -ErrorAction Stop
    foreach ($workspaceFolder in @($workspace.folders)) {
        $folderCopy = [ordered]@{}
        foreach ($property in $workspaceFolder.PSObject.Properties) {
            $folderCopy[$property.Name] = $property.Value
        }
        if ([System.IO.Path]::IsPathRooted($workspaceFolder.path)) {
            $folderCopy["path"] = [System.IO.Path]::GetFullPath($workspaceFolder.path)
        }
        else {
            $folderCopy["path"] = [System.IO.Path]::GetFullPath((Join-Path (Split-Path -Parent $workspaceFilePath) $workspaceFolder.path))
        }
        $workspaceFolders += [PSCustomObject]$folderCopy
    }

    if ($includeClonedRepo) {
        $workspaceFolders += [PSCustomObject]@{ path = $repoCheckPath }
    }
}
else {
    $workspace = [PSCustomObject]@{
        folders  = @()
        settings = [PSCustomObject]@{}
    }
    $workspaceFolders += [PSCustomObject]@{ path = $repoCheckPath }
}

$workspaceFolders += [PSCustomObject]@{ path = $newRepoPath }
$workspace.folders = $workspaceFolders
$workspace | ConvertTo-Json -Depth 100 | Set-Content -LiteralPath $workspaceOutputPath -Encoding UTF8 -ErrorAction Stop

code $workspaceOutputPath
if ($LASTEXITCODE -ne 0) { throw "Failed to open the saved VS Code workspace." }
