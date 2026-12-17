$ErrorActionPreference = "Continue"

function Get-RunningPod {
    param(
        [string]$Namespace,
        [string]$AppLabel
    )
    $pod = kubectl get pods -n $Namespace -l "app=$AppLabel" -o jsonpath="{.items[0].metadata.name}" 2>$null
    return $pod
}

Write-Host "==================================================================" -ForegroundColor Yellow
Write-Host "  SO SANH TRUC TIEP BAO MAT: glassic-vuln  vs  glassic-secure" -ForegroundColor Yellow
Write-Host "==================================================================" -ForegroundColor Yellow

# 1. Image Size Comparison
Write-Host "`n[1] KICH THUOC DOCKER IMAGE (Hardening Image)" -ForegroundColor Cyan
docker images --format "table {{.Repository}}\t{{.Tag}}\t{{.Size}}" | Where-Object { $_ -match "^REPOSITORY|^baomat-" }

# 2. Namespace Pod Security Admission
Write-Host "`n[2] POD SECURITY ADMISSION (Namespace Labels)" -ForegroundColor Cyan
Write-Host "  - glassic-vuln   :" (kubectl get ns glassic-vuln -o jsonpath="{.metadata.labels}" 2>$null) -ForegroundColor Red
Write-Host "  - glassic-secure :" (kubectl get ns glassic-secure -o jsonpath="{.metadata.labels}" 2>$null) -ForegroundColor Green

$vulnPod = Get-RunningPod -Namespace "glassic-vuln" -AppLabel "server"
$secPod  = Get-RunningPod -Namespace "glassic-secure" -AppLabel "server"

# 3. User / Privileges inside container
Write-Host "`n[3] USER CHAY CONTAINER (Non-root Check)" -ForegroundColor Cyan
if ($vulnPod) {
    $vulnId = kubectl exec -n glassic-vuln $vulnPod -- id 2>&1
    Write-Host "  - VULN   ($vulnPod): $vulnId" -ForegroundColor Red
} else {
    Write-Host "  - VULN   : Pod server chua chay" -ForegroundColor DarkGray
}
if ($secPod) {
    $secId = kubectl exec -n glassic-secure $secPod -- id 2>&1
    Write-Host "  - SECURE ($secPod): $secId" -ForegroundColor Green
} else {
    Write-Host "  - SECURE : Pod server chua chay" -ForegroundColor DarkGray
}

# 4. Read-only Root Filesystem test
Write-Host "`n[4] THU GHI FILE VAO ROOT FILESYSTEM (readOnlyRootFilesystem)" -ForegroundColor Cyan
if ($vulnPod) {
    $vulnWrite = kubectl exec -n glassic-vuln $vulnPod -- sh -c "touch /app/pwned.txt && ls -l /app/pwned.txt && rm -f /app/pwned.txt" 2>&1
    Write-Host "  - VULN   (GHI DUOC - NGUY HIEM): $vulnWrite" -ForegroundColor Red
}
if ($secPod) {
    $secWrite = kubectl exec -n glassic-secure $secPod -- sh -c "touch /app/pwned.txt" 2>&1
    Write-Host "  - SECURE (BI CHAN - AN TOAN)   : $secWrite" -ForegroundColor Green
}

# 5. Secret Exposure in Env vs Read-only Mounted Secret File
Write-Host "`n[5] QUAN LY SECRET (Env Plaintext vs Secret Volume 0400)" -ForegroundColor Cyan
if ($vulnPod) {
    $vulnJwtEnv = kubectl exec -n glassic-vuln $vulnPod -- sh -c "env | grep -E '^(JWT_KEY|DATABASE_URL)='" 2>&1
    Write-Host "  - VULN   (LO PLAINTEXT TRONG ENV):" -ForegroundColor Red
    $vulnJwtEnv | ForEach-Object { Write-Host "      $_" -ForegroundColor Red }
}
if ($secPod) {
    $secJwtEnv = kubectl exec -n glassic-secure $secPod -- sh -c "env | grep '^JWT_KEY=' || echo 'KHONG CO JWT_KEY trong env!'" 2>&1
    $secFilePerm = kubectl exec -n glassic-secure $secPod -- sh -c "ls -laL /run/secrets/jwt/JWT_KEY && echo -n 'Do dai JWT_KEY (hex chars): ' && wc -c < /run/secrets/jwt/JWT_KEY" 2>&1
    Write-Host "  - SECURE (KHONG LO JWT_KEY TRONG ENV + MOUNT CHI DOC 0400):" -ForegroundColor Green
    Write-Host "      Env check : $secJwtEnv" -ForegroundColor Green
    $secFilePerm | ForEach-Object { Write-Host "      File check: $_" -ForegroundColor Green }
}

# 6. ServiceAccount Token Automount Check
Write-Host "`n[6] SERVICE ACCOUNT TOKEN MOUNT (automountServiceAccountToken)" -ForegroundColor Cyan
if ($vulnPod) {
    $vulnSa = kubectl exec -n glassic-vuln $vulnPod -- sh -c "ls /var/run/secrets/kubernetes.io/serviceaccount/token 2>&1" 2>&1
    Write-Host "  - VULN   : $vulnSa" -ForegroundColor Red
}
if ($secPod) {
    $secSa = kubectl exec -n glassic-secure $secPod -- sh -c "ls /var/run/secrets/kubernetes.io/serviceaccount/token 2>&1" 2>&1
    Write-Host "  - SECURE : $secSa" -ForegroundColor Green
}

# 7. Web Endpoint Check (if port-forward is running)
Write-Host "`n[7] KIEM TRA TRUY CAP WEB QUA PORT-FORWARD" -ForegroundColor Cyan
foreach ($item in @(
    @{ Name = "VULN  "; Url = "http://localhost:3001"; Color = "Red" },
    @{ Name = "SECURE"; Url = "http://localhost:3002"; Color = "Green" }
)) {
    try {
        $resp = Invoke-WebRequest -Uri $item.Url -UseBasicParsing -TimeoutSec 3
        Write-Host "  - $($item.Name) ($($item.Url)): HTTP $($resp.StatusCode) OK" -ForegroundColor $item.Color
    } catch {
        Write-Host "  - $($item.Name) ($($item.Url)): Chua mo port-forward hoac chua san sang" -ForegroundColor DarkGray
    }
}

Write-Host "`n==================================================================" -ForegroundColor Yellow
