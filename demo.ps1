# Menu for the assignment demonstration.
Set-Location $PSScriptRoot
$controller = 'fa23-bse-011-jenkins-controller'
$agent = 'fa23-bse-011-jenkins-agent'
$file = Join-Path $PSScriptRoot 'app\validation.py'
$good = 'not name or not regNumber or not title or not url'
$bad = 'not name or not title or not url'

function Push-Change($from, $to, $message) {
    $text = [IO.File]::ReadAllText($file)
    if (-not $text.Contains($from)) { Write-Host 'Nothing to change (already in that state).'; return }
    [IO.File]::WriteAllText($file, $text.Replace($from, $to))
    git add app/validation.py
    git commit -m $message
    git push
    Write-Host 'Pushed. Jenkins polls every minute and will start a build.' -ForegroundColor Green
}

function Show-Evidence {
    New-Item -ItemType Directory -Force evidence | Out-Null
    & {
        '--- Containers'; docker ps --filter name=fa23-bse-011
        '--- CPU and memory limits'
        docker inspect -f '{{.Name}} memory={{.HostConfig.Memory}} nanocpus={{.HostConfig.NanoCpus}}' $controller $agent
        '--- Volumes'; docker volume ls --filter name=fa23-bse-011
        '--- Network'; docker network ls --filter name=fa23-bse-011
        '--- Agent workspace'; docker exec $agent ls -la /home/jenkins/agent/workspace/fa23-bse-011-assignment-pipeline
        '--- Resource usage'; docker stats --no-stream $controller $agent
    } | Tee-Object -FilePath evidence\docker-evidence.txt
}

while ($true) {
    Write-Host "`n1) Push DEFECT (build should fail)`n2) Push FIX (build should pass)`n3) Stop agent`n4) Start agent`n5) Docker evidence + stats`n0) Exit"
    switch (Read-Host 'Choose') {
        '1' { Push-Change $good $bad 'Demo: break registration number validation' }
        '2' { Push-Change $bad $good 'Fix registration number validation' }
        '3' { docker stop $agent }
        '4' { docker start $agent }
        '5' { Show-Evidence }
        '0' { return }
    }
}
