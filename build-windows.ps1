#Requires -Version 5.1
param(
    [ValidatePattern('^[a-zA-Z0-9][a-zA-Z0-9._-]{0,63}$')]
    [string] $Version = (Get-Date -Format 'yyyyMMdd-HHmmss'),
    [string] $Godot = $env:GODOT
)

$ErrorActionPreference = 'Stop'
$output = Join-Path $PSScriptRoot 'builds'
$zip = Join-Path $output "Den-of-Evil-$Version-Windows-x64.zip"
if (Test-Path -LiteralPath $zip) {
    throw "Already built $zip. Choose another -Version or omit it for a timestamp."
}

if (-not $Godot) {
    $Godot = (Get-Command godot_console.exe, godot.exe, godot4.exe -CommandType Application -ErrorAction SilentlyContinue |
        Select-Object -First 1).Source
    if (-not $Godot) {
        $Godot = Join-Path $HOME 'Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe'
    }
}
$editor = (Get-Command $Godot -CommandType Application -ErrorAction SilentlyContinue).Source
if (-not $editor -or (& $editor --version | Out-String) -notmatch '^4\.8\.') {
    throw 'Set -Godot or GODOT to the Godot 4.8 editor executable.'
}

# Godot can report errors even when the process exits successfully.
function Invoke-GodotStep($Name, $Arguments, $Executable = $editor, $Directory = $PSScriptRoot, $Timeout = 600) {
    Write-Host "$Name..."
    $stdout = Join-Path $work "$Name.log"
    $stderr = Join-Path $work "$Name.err"
    $process = Start-Process -FilePath $Executable -ArgumentList "--headless $Arguments" `
        -WorkingDirectory $Directory -WindowStyle Hidden -PassThru `
        -RedirectStandardOutput $stdout -RedirectStandardError $stderr
    # Windows PowerShell 5.1 needs the handle open to read ExitCode after the wait.
    $null = $process.Handle
    if (-not $process.WaitForExit($Timeout * 1000)) {
        $process.Kill()
        throw "$Name timed out."
    }
    $process.WaitForExit()
    $errors = Select-String -LiteralPath $stdout, $stderr -Pattern '^(SCRIPT )?ERROR:'
    if ($process.ExitCode -ne 0 -or $errors) {
        Get-Content -LiteralPath $stdout, $stderr -Tail 15 | Write-Host
        throw "$Name failed (exit code $($process.ExitCode)). $($errors | Select-Object -First 1 -ExpandProperty Line)"
    }
}

# Start empty every time, including on a retry after an interrupted export.
$work = Join-Path $PSScriptRoot ".godot\windows-$([guid]::NewGuid())"
$package = Join-Path $work 'Den of Evil'
New-Item -ItemType Directory -Path $package | Out-Null
try {
    $exe = Join-Path $package 'Den of Evil.exe'
    Invoke-GodotStep 'Export' "--export-release `"Windows Desktop`" `"$exe`""
    Invoke-GodotStep 'Notices' "--script res://tools/godot_notices.gd -- `"$package\GODOT-NOTICES.txt`""
    Copy-Item -LiteralPath "$PSScriptRoot\tools\windows-readme.txt" -Destination "$package\README.txt"

    # Give the release executable an empty profile, separate from the developer's saves.
    $originalAppData = $env:APPDATA
    try {
        $env:APPDATA = $work
        # Exit after initialization, before the headless audio driver starts playing loops.
        Invoke-GodotStep 'Startup' '--verbose --quit' $exe $package 60
        if (-not (Select-String -LiteralPath "$work\Startup.log" -SimpleMatch "Completed load for: 'res://game/world/ashwick.tres'")) {
            throw 'The packaged game did not load Ashwick.'
        }
    } finally {
        $env:APPDATA = $originalAppData
    }

    Write-Host 'Packaging...'
    New-Item -ItemType Directory -Force -Path $output | Out-Null
    Compress-Archive -LiteralPath $package -DestinationPath "$work\release.zip"
    [IO.File]::Move("$work\release.zip", $zip)
    Write-Host "Ready to share: $zip"
} finally {
    if ((Resolve-Path -LiteralPath $work).Path -eq $work -and (Split-Path $work) -eq "$PSScriptRoot\.godot") {
        Remove-Item -LiteralPath $work -Recurse -Force
    }
}
