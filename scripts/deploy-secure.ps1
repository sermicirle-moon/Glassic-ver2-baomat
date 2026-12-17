$ErrorActionPreference = "Stop"
$ProjectRoot = Split-Path -Parent $PSScriptRoot
$K8sDir = Join-Path $ProjectRoot "infra\k8s\k8s-secure"

Write-Host "==========================================================" -ForegroundColor Green
Write-Host "  DEPLOYING SECURE ENVIRONMENT (namespace: glassic-secure)" -ForegroundColor Green
Write-Host "==========================================================" -ForegroundColor Green

kubectl apply -f (Join-Path $K8sDir "namespace.yaml")

# Sinh khoa ngau nhien 256-bit (32 bytes hex) cho JWT_KEY va mat khau DB (khong luu plaintext trong YAML/Git)
$rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
$jwtBytes = New-Object byte[] 32
$rng.GetBytes($jwtBytes)
$JwtKey = ($jwtBytes | ForEach-Object { $_.ToString("x2") }) -join ""

$dbBytes = New-Object byte[] 16
$rng.GetBytes($dbBytes)
$DbPass = ($dbBytes | ForEach-Object { $_.ToString("x2") }) -join ""
$DbUrl = "postgresql://glassic_sec:${DbPass}@postgres-srv:5432/glassic_db?schema=public"

Write-Host "`n[1/3] Creating Kubernetes Secrets (jwt-secret, db-secret)..." -ForegroundColor Cyan
kubectl delete secret jwt-secret db-secret -n glassic-secure --ignore-not-found | Out-Null
kubectl create secret generic jwt-secret -n glassic-secure --from-literal=JWT_KEY=$JwtKey
kubectl create secret generic db-secret -n glassic-secure `
    --from-literal=POSTGRES_USER=glassic_sec `
    --from-literal=POSTGRES_PASSWORD=$DbPass `
    --from-literal=POSTGRES_DB=glassic_db `
    --from-literal=DATABASE_URL=$DbUrl

Write-Host "`n[2/3] Applying hardened Kubernetes manifests..." -ForegroundColor Cyan
kubectl apply -f (Join-Path $K8sDir "postgres-depl.yaml")
kubectl apply -f (Join-Path $K8sDir "server-depl.yaml")
kubectl apply -f (Join-Path $K8sDir "client-depl.yaml")
kubectl apply -f (Join-Path $K8sDir "ingress-srv.yaml")

Write-Host "`n[3/3] Restarting & waiting for all Secure pods to become Ready..." -ForegroundColor Cyan
kubectl rollout restart deployment/postgres-depl deployment/server-depl deployment/client-depl -n glassic-secure
kubectl rollout status deployment/postgres-depl -n glassic-secure --timeout=120s
kubectl rollout status deployment/server-depl   -n glassic-secure --timeout=180s
kubectl rollout status deployment/client-depl   -n glassic-secure --timeout=180s

Write-Host "`nPods in glassic-secure:" -ForegroundColor Green
kubectl get pods -n glassic-secure
Write-Host "`nDe mo web ban Secure tren trinh duyet, chay:" -ForegroundColor Yellow
Write-Host "  kubectl port-forward -n glassic-secure svc/client-srv 3002:3000" -ForegroundColor White
