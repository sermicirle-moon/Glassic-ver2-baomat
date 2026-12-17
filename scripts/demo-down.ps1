param(
    [switch]$KeepImages
)

$ErrorActionPreference = "Continue"

Write-Host "==========================================================" -ForegroundColor Yellow
Write-Host "  CLEANING UP SECURITY DEMO (glassic-vuln & glassic-secure)" -ForegroundColor Yellow
Write-Host "==========================================================" -ForegroundColor Yellow

# 1. Dung cac tien trinh port-forward cua rieng demo nay (neu con sot)
Write-Host "`n[1/4] Stopping demo port-forward processes (if any)..." -ForegroundColor Cyan
Get-CimInstance Win32_Process -Filter "Name = 'kubectl.exe'" -ErrorAction SilentlyContinue |
    Where-Object { $_.CommandLine -match "glassic-vuln|glassic-secure" } |
    ForEach-Object {
        Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue
        Write-Host "  Stopped kubectl port-forward PID $($_.ProcessId)" -ForegroundColor DarkGray
    }

# 2. Xoa 2 namespace demo tren Kubernetes (khong dong toi default hay glassic-ver2)
Write-Host "`n[2/4] Deleting Kubernetes demo namespaces (glassic-vuln, glassic-secure)..." -ForegroundColor Cyan
kubectl delete namespace glassic-vuln glassic-secure --ignore-not-found

# 3. Xoa 4 image demo + build cache (GIU NGUYEN xenlulozo/glassic-* cho glassic-ver2 va cac project khac)
if (-not $KeepImages) {
    Write-Host "`n[3/4] Removing demo images (baomat-*:vuln, baomat-*:secure)..." -ForegroundColor Cyan
    $demoImages = @(
        "baomat-server:vuln",
        "baomat-client:vuln",
        "baomat-server:secure",
        "baomat-client:secure"
    )
    foreach ($img in $demoImages) {
        docker rmi -f $img 2>$null | Out-Null
    }
    Write-Host "  Da giu nguyen cac image cua glassic-ver2 (xenlulozo/glassic-*) va cac project khac." -ForegroundColor Green
} else {
    Write-Host "`n[3/4] Giu lai 4 image demo (-KeepImages) de chay lai nhanh lan sau." -ForegroundColor DarkGray
}

Write-Host "`n[4/4] Pruning dangling images & Build Cache..." -ForegroundColor Cyan
docker image prune -f | Out-Null
docker builder prune -af | Out-Null

Write-Host "`n=== Docker Disk Usage After Cleanup ===" -ForegroundColor Green
docker system df

Write-Host "`nHoan tat don dep! Voi sparseVhd=true da bat, Windows se tu dong thu hoi dung luong trong." -ForegroundColor Green
