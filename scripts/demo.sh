#!/usr/bin/env bash
set -euo pipefail
mkdir -p evidencias
IMG=zentinel-store
kubectl create namespace zentinel --dry-run=client -o yaml | kubectl apply -f -
kubectl config set-context --current --namespace=zentinel
kubectl argo rollouts dashboard >/dev/null 2>&1 &
sleep 5

field() { kubectl get rollout "$1" -o jsonpath="{$2}"; }

# esperar <rollout> <fase> [paso]
esperar() {
  for _ in $(seq 90); do
    if [ "$(field "$1" .status.phase)" = "$2" ] && { [ -z "${3:-}" ] || [ "$(field "$1" .status.currentStepIndex)" = "$3" ]; }; then
      sleep 5; return 0
    fi
    sleep 3
  done
  echo "Tiempo agotado: $1 $2 ${3:-}"; kubectl argo rollouts get rollout "$1"; return 1
}

# evidencia <nombre> <rollout>
evidencia() {
  { echo "\$ kubectl argo rollouts get rollout $2"; kubectl argo rollouts get rollout "$2" --no-color; } | tee "evidencias/$1.txt"
  node scripts/shot.js term "evidencias/$1-consola.png" "evidencias/$1.txt"
  node scripts/shot.js panel "evidencias/$1-panel.png" "$2" || echo "Sin captura del panel para $1"
}

# app <nombre> <recurso>
app() {
  kubectl port-forward "$2" 8080:3000 >/dev/null 2>&1 &
  local pf=$!
  sleep 4
  node scripts/shot.js app "evidencias/$1.png" "http://localhost:8080${3:-/}"
  kill $pf; wait $pf 2>/dev/null || true
}
pod_de() { kubectl get pods -l app="$1" -o jsonpath="{range .items[?(@.spec.containers[0].image=='$IMG:$2')]}{.metadata.name}{'\n'}{end}" | head -n1; }

R=zentinel-canary
kubectl apply -f canary/rollout.yaml
esperar $R Healthy;   evidencia 01-canary-v1 $R
kubectl argo rollouts set image $R app=$IMG:2.0.0
esperar $R Paused 1;  evidencia 02-canary-20 $R
app 02b-canary-app-v2 "pod/$(pod_de $R 2.0.0)"
kubectl argo rollouts promote $R
esperar $R Paused 3;  evidencia 03-canary-40 $R
kubectl argo rollouts promote $R
esperar $R Paused 5;  evidencia 04-canary-60 $R
kubectl argo rollouts promote $R
esperar $R Paused 7;  evidencia 05-canary-80 $R
kubectl argo rollouts promote $R
esperar $R Healthy;   evidencia 06-canary-100 $R
kubectl argo rollouts set image $R app=$IMG:3.0.0
esperar $R Paused 1;  evidencia 07-canary-fallo-20 $R
app 08-canary-errores "pod/$(pod_de $R 3.0.0)" /catalogo
kubectl port-forward "pod/$(pod_de $R 3.0.0)" 8081:3000 >/dev/null 2>&1 & PF=$!; sleep 4
{ echo '$ curl -i http://localhost:8081/api/system/info   (pod de la version 3.0.0)'; curl -si http://localhost:8081/api/system/info; echo; } > evidencias/08b-api-500.txt
kill $PF; node scripts/shot.js term evidencias/08b-api-500.png evidencias/08b-api-500.txt
kubectl argo rollouts abort $R
esperar $R Degraded;  evidencia 09-canary-abort $R
kubectl argo rollouts undo $R
esperar $R Healthy;   evidencia 10-canary-restaurado $R

R=zentinel-bluegreen
activo() { kubectl get svc zentinel-active -o jsonpath='{.spec.selector.rollouts-pod-template-hash}'; }
kubectl apply -f bluegreen/rollout.yaml
esperar $R Healthy;   evidencia 11-bg-v1 $R
kubectl argo rollouts set image $R app=$IMG:2.0.0
esperar $R Paused;    evidencia 12-bg-preview $R
app 13-bg-app-preview "pod/$(pod_de $R 2.0.0)"
kubectl argo rollouts promote $R
esperar $R Healthy;   evidencia 14-bg-v2-activo $R
V2=$(activo)
kubectl argo rollouts undo $R
for _ in $(seq 60); do
  [ "$(activo)" != "$V2" ] && break
  [ "$(field $R .status.phase)" = Paused ] && kubectl argo rollouts promote $R
  sleep 3
done
[ "$(activo)" != "$V2" ]
esperar $R Healthy;   evidencia 15-bg-rollback $R
