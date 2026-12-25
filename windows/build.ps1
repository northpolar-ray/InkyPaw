[CmdletBinding()]
param([switch]$Test)
$ErrorActionPreference = 'Stop'
$build = Join-Path $PSScriptRoot 'build'
$publish = Join-Path $build 'publish'
$exe = Join-Path $publish 'InkyPaw.exe'
$licenses = Join-Path $publish 'licenses'
$report = Join-Path $build 'InkyPaw-smoke.txt'
$archive = Join-Path $build 'InkyPaw-Windows-x64.zip'

dotnet publish (Join-Path $PSScriptRoot 'InkyPaw.csproj') -c Release -r win-x64 --self-contained true -o $publish
if ($LASTEXITCODE -ne 0 -or !(Test-Path -LiteralPath $exe)) { throw 'Publish failed' }
foreach ($file in 'InkyPaw-MIT.txt','CREDITS.md','NLayer-MIT.txt','PawCursor-MIT.txt','NET-MIT.txt','NET-Third-Party.txt','WindowsDesktop-MIT.txt') {
    if (!(Test-Path -LiteralPath (Join-Path $licenses $file))) { throw "Missing notice $file" }
}
if ($Test) {
    if (Test-Path -LiteralPath $report) { Remove-Item -LiteralPath $report }
    $process = Start-Process -FilePath $exe -WorkingDirectory $build -ArgumentList '--smoke-test' -PassThru -NoNewWindow
    if (!$process.WaitForExit(90000)) { $process.Kill(); throw 'App timed out' }
    if (!(Test-Path -LiteralPath $report)) { throw "No smoke report. Exit code $($process.ExitCode)" }
    $result = Get-Content -LiteralPath $report -Raw
    Write-Output $result
    if ($process.ExitCode -ne 0 -or !$result.StartsWith('PASS')) { throw 'Windows smoke test failed' }
}
Compress-Archive -LiteralPath @($exe,$licenses) -DestinationPath $archive -Force
Get-FileHash -LiteralPath $archive -Algorithm SHA256
