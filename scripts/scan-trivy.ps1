param(
    [ValidateSet("all", "vuln", "secure")]
    [string]$Target = "all"
)

$ErrorActionPreference = "Stop"
$ProjectRoot = Split-Path -Parent $PSScriptRoot
$VulnDir = Join-Path $ProjectRoot "reports\vuln"
$SecureDir = Join-Path $ProjectRoot "reports\secure"
New-Item -ItemType Directory -Force -Path $VulnDir, $SecureDir | Out-Null

if ($Target -eq "all" -or $Target -eq "vuln") {
    Write-Host "`n--- QUET BAN VULNERABLE -> reports/vuln/ ---" -ForegroundColor Red
    trivy image --scanners vuln,secret --severity HIGH,CRITICAL -o (Join-Path $VulnDir "trivy-server-vuln.txt") baomat-server:vuln
    trivy image --scanners vuln,secret --severity HIGH,CRITICAL -o (Join-Path $VulnDir "trivy-client-vuln.txt") baomat-client:vuln
    trivy config -o (Join-Path $VulnDir "trivy-k8s-vuln.txt") (Join-Path $ProjectRoot "infra\k8s\k8s-vuln")
    trivy config -o (Join-Path $VulnDir "trivy-dockerfile-server-vuln.txt") (Join-Path $ProjectRoot "server\Dockerfile.vuln")
    trivy config -o (Join-Path $VulnDir "trivy-dockerfile-client-vuln.txt") (Join-Path $ProjectRoot "client\Dockerfile.vuln")
}

if ($Target -eq "all" -or $Target -eq "secure") {
    Write-Host "`n--- QUET BAN SECURE -> reports/secure/ ---" -ForegroundColor Green
    trivy image --scanners vuln,secret --severity HIGH,CRITICAL -o (Join-Path $SecureDir "trivy-server-secure.txt") baomat-server:secure
    trivy image --scanners vuln,secret --severity HIGH,CRITICAL -o (Join-Path $SecureDir "trivy-client-secure.txt") baomat-client:secure
    trivy config -o (Join-Path $SecureDir "trivy-k8s-secure.txt") (Join-Path $ProjectRoot "infra\k8s\k8s-secure")
    trivy config -o (Join-Path $SecureDir "trivy-dockerfile-server-secure.txt") (Join-Path $ProjectRoot "server\Dockerfile.secure")
    trivy config -o (Join-Path $SecureDir "trivy-dockerfile-client-secure.txt") (Join-Path $ProjectRoot "client\Dockerfile.secure")
}

Write-Host "`nHoan tat! Ket qua duoc luu gon trong reports/vuln/ va reports/secure/." -ForegroundColor Cyan
