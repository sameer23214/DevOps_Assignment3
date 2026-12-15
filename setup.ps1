# One-time setup: GitHub push, report receiver, Jenkins controller + agent, first build.
Set-Location $PSScriptRoot
$ProgressPreference = 'SilentlyContinue'
$jenkins = 'http://localhost:8090'
$node = 'fa23-bse-011-linux'
$job = 'fa23-bse-011-assignment-pipeline'

function Stop-Setup($message) { Write-Host "`nSTOPPED: $message" -ForegroundColor Red; exit 1 }
function Step($message) { Write-Host "`n=== $message ===" -ForegroundColor Cyan }

Step 'Checking tools'
foreach ($tool in 'docker', 'git', 'python') {
    if (-not (Get-Command $tool -ErrorAction SilentlyContinue)) { Stop-Setup "$tool is not installed or not on PATH." }
}
docker info *> $null
if ($LASTEXITCODE -ne 0) { Stop-Setup 'Docker Desktop is not running. Open it, wait for "Engine running", then run this again.' }
$free = [math]::Round((Get-PSDrive C).Free / 1GB, 1)
Write-Host "Free space on C: $free GB"
if ($free -lt 6) { Stop-Setup 'Free at least 6 GB on C: first (empty Recycle Bin, clear Downloads).' }

if (-not (Test-Path .env)) {
    Step 'First-time settings'
    $secure = Read-Host 'Choose a Jenkins admin password (min 6 characters, no single quote)' -AsSecureString
    $password = (New-Object System.Net.NetworkCredential('', $secure)).Password
    if ($password.Length -lt 6 -or $password.Contains("'") -or $password -match '[^\x20-\x7E]') { Stop-Setup 'Password not accepted.' }
    $repo = Read-Host 'GitHub repo URL [https://github.com/sameer23214/DevOps_Assignment3.git]'
    if (-not $repo) { $repo = 'https://github.com/sameer23214/DevOps_Assignment3.git' }
    Set-Content -Path .env -Encoding ascii -Value @("JENKINS_ADMIN_PASSWORD='$password'", "REPO_URL=$repo")
}
$settings = @{}
Get-Content .env | ForEach-Object { $k, $v = $_ -split '=', 2; $settings[$k] = $v.Trim("'") }

Step 'Pushing the project to GitHub'
if (-not (Test-Path .git)) {
    git init -b main
    git remote add origin $settings.REPO_URL
}
git add -A
git diff --cached --quiet
if ($LASTEXITCODE -ne 0) { git commit -m 'Assignment 3: Jenkins CI pipeline for submission portal' }
if ($LASTEXITCODE -ne 0) { Stop-Setup 'git commit failed (check git user.name and user.email).' }
git push -u origin main
if ($LASTEXITCODE -ne 0) { Stop-Setup 'git push failed. Create an EMPTY PUBLIC repo at that URL (no README), then run again.' }

Step 'Starting the local report receiver (port 5001, outside Docker)'
python -c "import flask" 2> $null
if ($LASTEXITCODE -ne 0) { python -m pip install flask }
if (-not (Get-NetTCPConnection -LocalPort 5001 -State Listen -ErrorAction SilentlyContinue)) {
    Start-Process python -ArgumentList 'receiver\receiver.py' -WorkingDirectory $PSScriptRoot
    Write-Host 'Receiver opened in a new window. Keep it open. If Windows Firewall asks, click Allow.'
}

Step 'Building and starting the Jenkins controller (first time takes several minutes)'
docker compose up -d --build controller
if ($LASTEXITCODE -ne 0) { Stop-Setup 'Controller did not start.' }
$ready = $false
foreach ($i in 1..90) {
    try { Invoke-WebRequest "$jenkins/login" -UseBasicParsing -TimeoutSec 5 | Out-Null; $ready = $true; break }
    catch { Start-Sleep 5 }
}
if (-not $ready) { docker logs --tail 40 fa23-bse-011-jenkins-controller; Stop-Setup 'Jenkins did not become ready.' }

Step 'Connecting the agent'
$pair = [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes("admin:$($settings.JENKINS_ADMIN_PASSWORD)"))
$headers = @{ Authorization = "Basic $pair" }
try {
    $crumb = Invoke-RestMethod "$jenkins/crumbIssuer/api/json" -Headers $headers -SessionVariable session
    $headers[$crumb.crumbRequestField] = $crumb.crumb
    $groovy = "println(jenkins.model.Jenkins.get().getComputer('$node').getJnlpMac())"
    $secret = (Invoke-RestMethod "$jenkins/scriptText" -Method Post -Headers $headers -WebSession $session -Body @{ script = $groovy }).Trim()
}
catch { Stop-Setup "Could not read the agent secret: $($_.Exception.Message)" }
if ($secret -notmatch '^[0-9a-f]{64}$') { Stop-Setup "Unexpected reply while reading the agent secret: $secret" }
$lines = @(Get-Content .env | Where-Object { $_ -notlike 'AGENT_SECRET=*' }) + "AGENT_SECRET=$secret"
Set-Content -Path .env -Encoding ascii -Value $lines
docker compose up -d --build agent
if ($LASTEXITCODE -ne 0) { Stop-Setup 'Agent did not start.' }
$online = $false
foreach ($i in 1..40) {
    Start-Sleep 3
    $state = Invoke-RestMethod "$jenkins/computer/$node/api/json" -Headers $headers
    if (-not $state.offline) { $online = $true; break }
}
if (-not $online) { docker logs --tail 40 fa23-bse-011-jenkins-agent; Stop-Setup 'Agent did not connect.' }
Write-Host 'Agent is online.' -ForegroundColor Green

Step 'Starting the first build'
Invoke-WebRequest "$jenkins/job/$job/build" -Method Post -Headers $headers -WebSession $session -UseBasicParsing | Out-Null

Write-Host "`nDONE. Open $jenkins and sign in as admin." -ForegroundColor Green
