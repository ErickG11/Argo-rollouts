# Requisitos: Docker Desktop abierto, minikube y kubectl instalados
$ErrorActionPreference = "Stop"
function Check { if ($LASTEXITCODE -ne 0) { throw "El comando anterior fallo" } }

minikube start; Check
$ns = kubectl get namespace argo-rollouts --ignore-not-found
if (-not $ns) { kubectl create namespace argo-rollouts; Check }
kubectl apply --server-side --force-conflicts -n argo-rollouts -f https://github.com/argoproj/argo-rollouts/releases/latest/download/install.yaml; Check
kubectl rollout status deployment/argo-rollouts -n argo-rollouts --timeout=180s; Check

# Plugin de kubectl (binario oficial de Argo)
$dir = "$HOME\argo-bin"
New-Item -ItemType Directory -Force $dir | Out-Null
curl.exe -fL -o "$dir\kubectl-argo-rollouts.exe" https://github.com/argoproj/argo-rollouts/releases/latest/download/kubectl-argo-rollouts-windows-amd64; Check
$env:Path += ";$dir"
kubectl argo rollouts version; Check
docker build -t zentinel-store:1.0.0 --build-arg APP_VERSION=1.0.0 app/; Check
docker build -t zentinel-store:2.0.0 --build-arg APP_VERSION=2.0.0 --build-arg VITE_BANNER="Zentinel Store v2.0.0: nuevas ofertas" app/; Check
docker build -t zentinel-store:3.0.0 --build-arg APP_VERSION=3.0.0 --build-arg VITE_BANNER="Zentinel Store v3.0.0" --build-arg SIMULAR_FALLA=true app/; Check
foreach ($v in "1.0.0","2.0.0","3.0.0") { minikube image load "zentinel-store:$v"; Check }
$ns = kubectl get namespace zentinel --ignore-not-found
if (-not $ns) { kubectl create namespace zentinel; Check }
kubectl config set-context --current --namespace=zentinel; Check
Write-Host "Listo. Usa ESTA misma ventana para los siguientes comandos." -ForegroundColor Green
