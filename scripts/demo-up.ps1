param(
    [ValidateSet("both", "vuln", "secure")]
    [string]$Mode = "both",
    [switch]$SkipBuild,
    [switch]$NoPortForward
)

$ErrorActionPreference = "Stop"
$ProjectRoot = Split-Path -Parent $PSScriptRoot
$K8sVulnDir  = Join-Path $ProjectRoot "infra\k8s\k8s-vuln"

function Assert-ToolReady {
    docker info *> $null
    if ($LASTEXITCODE -ne 0) {
        Write-Host "[LOI] Docker Desktop chua chay. Hay mo Docker Desktop va cho trang thai Running roi thu lai." -ForegroundColor Red
        exit 1
    }

    kubectl cluster-info *> $null
    if ($LASTEXITCODE -ne 0) {
        Write-Host "[LOI] Kubernetes chua san sang. Kiem tra Kubernetes da bat trong Docker Desktop." -ForegroundColor Red
        exit 1
    }
}

function Invoke-BuildImage {
    param(
        [string]$DockerfilePath,
        [string]$Tag,
        [string]$ContextPath
    )
    Write-Host "`n  -> Building $Tag ..." -ForegroundColor Cyan
    docker build -f $DockerfilePath -t $Tag $ContextPath
    if ($LASTEXITCODE -ne 0) {
        Write-Host "[LOI] Build that bai cho image $Tag" -ForegroundColor Red
        exit 1
    }
}

function Deploy-Vuln {
    Write-Host "`n==========================================================" -ForegroundColor Red
    Write-Host "  DEPLOYING VULNERABLE ENVIRONMENT (namespace: glassic-vuln)" -ForegroundColor Red
    Write-Host "==========================================================" -ForegroundColor Red

    kubectl apply -f (Join-Path $K8sVulnDir "namespace.yaml")
    kubectl apply -f (Join-Path $K8sVulnDir "postgres-depl.yaml")
    kubectl apply -f (Join-Path $K8sVulnDir "server-depl.yaml")
    kubectl apply -f (Join-Path $K8sVulnDir "client-depl.yaml")
    kubectl apply -f (Join-Path $K8sVulnDir "ingress-srv.yaml")

    kubectl rollout restart deployment/postgres-depl deployment/server-depl deployment/client-depl -n glassic-vuln
    kubectl rollout status deployment/postgres-depl -n glassic-vuln --timeout=120s
    kubectl rollout status deployment/server-depl   -n glassic-vuln --timeout=180s
    kubectl rollout status deployment/client-depl   -n glassic-vuln --timeout=180s

    Write-Host "`nPods in glassic-vuln:" -ForegroundColor Red
    kubectl get pods -n glassic-vuln
}

Write-Host "==========================================================" -ForegroundColor Yellow
Write-Host "  GLASSIC SECURITY DEMO LAUNCHER (Mode: $Mode)" -ForegroundColor Yellow
Write-Host "==========================================================" -ForegroundColor Yellow

Assert-ToolReady

if (-not $SkipBuild) {
    Write-Host "`n[1/4] Building Docker images..." -ForegroundColor Yellow
    if ($Mode -eq "both" -or $Mode -eq "vuln") {
        Invoke-BuildImage -DockerfilePath (Join-Path $ProjectRoot "server\Dockerfile.vuln") -Tag "baomat-server:vuln" -ContextPath (Join-Path $ProjectRoot "server")
        Invoke-BuildImage -DockerfilePath (Join-Path $ProjectRoot "client\Dockerfile.vuln") -Tag "baomat-client:vuln" -ContextPath (Join-Path $ProjectRoot "client")
    }
    if ($Mode -eq "both" -or $Mode -eq "secure") {
        Invoke-BuildImage -DockerfilePath (Join-Path $ProjectRoot "server\Dockerfile.secure") -Tag "baomat-server:secure" -ContextPath (Join-Path $ProjectRoot "server")
        Invoke-BuildImage -DockerfilePath (Join-Path $ProjectRoot "client\Dockerfile.secure") -Tag "baomat-client:secure" -ContextPath (Join-Path $ProjectRoot "client")
    }

    Write-Host "`n[2/4] Anti-bloat: Don ngay Build Cache & dangling layers (<none>)..." -ForegroundColor Green
    docker image prune -f | Out-Null
    docker builder prune -af | Out-Null
} else {
    Write-Host "`n[1/4 - 2/4] Bo qua buoc build (-SkipBuild)." -ForegroundColor DarkGray
}

Write-Host "`n--- So sanh kich thuoc Docker Images (khong xep chong) ---" -ForegroundColor Cyan
docker images --format "table {{.Repository}}\t{{.Tag}}\t{{.Size}}" | Where-Object { $_ -match "^REPOSITORY|^baomat-" }

Write-Host "`n[3/4] Deploying Kubernetes namespaces..." -ForegroundColor Yellow
if ($Mode -eq "both" -or $Mode -eq "vuln") {
    Deploy-Vuln
}
if ($Mode -eq "both" -or $Mode -eq "secure") {
    & (Join-Path $PSScriptRoot "deploy-secure.ps1")
}

Write-Host "`n[4/4] Kiem tra dung luong Docker hien tai:" -ForegroundColor Cyan
docker system df

Write-Host "`n==========================================================" -ForegroundColor Green
Write-Host "  SAN SANG SO SANH 2 PHIEN BAN WEB" -ForegroundColor Green
Write-Host "==========================================================" -ForegroundColor Green
if ($Mode -eq "both" -or $Mode -eq "vuln") {
    Write-Host "  [VULNERABLE] http://localhost:3001  (namespace: glassic-vuln)" -ForegroundColor Red
}
if ($Mode -eq "both" -or $Mode -eq "secure") {
    Write-Host "  [SECURE]     http://localhost:3002  (namespace: glassic-secure)" -ForegroundColor Green
}
Write-Host "`n  Mo terminal thu 2 va chay lenh sau de doi chieu bao mat truc tiep:" -ForegroundColor Yellow
Write-Host "    .\scripts\demo-compare.ps1" -ForegroundColor White
Write-Host "  Sau khi quay demo xong, chay lenh sau de don sach (khong anh huong glassic-ver2):" -ForegroundColor Yellow
Write-Host "    .\scripts\demo-down.ps1" -ForegroundColor White

if ($NoPortForward) {
    Write-Host "`nDa bo qua port-forward (-NoPortForward)." -ForegroundColor DarkGray
    exit 0
}

Write-Host "`nDang mo port-forward (Nhan Ctrl+C de dung port-forward)..." -ForegroundColor Cyan
$jobs = @()
try {
    if ($Mode -eq "both" -or $Mode -eq "vuln") {
        $jobs += Start-Job -Name "pf-vuln" -ScriptBlock {
            kubectl port-forward -n glassic-vuln svc/client-srv 3001:3000
        }
    }
    if ($Mode -eq "both" -or $Mode -eq "secure") {
        $jobs += Start-Job -Name "pf-secure" -ScriptBlock {
            kubectl port-forward -n glassic-secure svc/client-srv 3002:3000
        }
    }

    Start-Sleep -Seconds 2
    foreach ($j in $jobs) {
        $out = Receive-Job -Job $j -ErrorAction SilentlyContinue
        if ($out) { $out | ForEach-Object { Write-Host "  [$($j.Name)] $_" } }
    }

    Write-Host "`nPort-forward dang chay. Hay mo trinh duyet tai cac dia chi phia tren." -ForegroundColor Green
    while ($true) {
        $running = $jobs | Where-Object { $_.State -eq "Running" }
        if ($running.Count -eq 0) {
            Write-Host "[CANH BAO] Port-forward da dung bat ngo." -ForegroundColor Yellow
            foreach ($j in $jobs) { Receive-Job -Job $j -ErrorAction SilentlyContinue }
            break
        }
        Start-Sleep -Seconds 2
    }
} finally {
    Write-Host "`nDang dong cac ket noi port-forward..." -ForegroundColor Yellow
    foreach ($j in $jobs) {
        Stop-Job -Job $j -ErrorAction SilentlyContinue
        Remove-Job -Job $j -Force -ErrorAction SilentlyContinue
    }
    Write-Host "Da dong port-forward. Pods K8s van dang chay; chay .\scripts\demo-down.ps1 de don sach khi xong." -ForegroundColor Cyan
}
