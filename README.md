# Taller Argo Rollouts: Canary y Blue/Green

Autor: Erick Mateo Granda Delgado

Aplicación: Zentinel Store (React + Node/Express), tienda de Zentinel Labs.

Imágenes: v1 `zentinel-store:1.0.0`, v2 `:2.0.0` (banner verde) y `:3.0.0` defectuosa (la API responde 500).

El Canary usa 5 réplicas y no usa router de tráfico: cada 20 % equivale a 1 pod, y el reparto es aproximado según la proporción de pods.

## 1. Instalación (PowerShell, en la raíz del repositorio)

    powershell -ExecutionPolicy Bypass -File scripts\instalar.ps1
    $env:Path += ";$HOME\argo-bin"

Dashboard (en otra ventana): `& "$HOME\argo-bin\kubectl-argo-rollouts.exe" dashboard` y abrir http://localhost:3100

## 2. Canary

| Paso | Comando | Captura |
|---|---|---|
| Desplegar v1 | `kubectl apply -f canary/rollout.yaml` | 01: estado Healthy |
| Observar | `kubectl argo rollouts get rollout zentinel-canary --watch` | |
| Liberar v2 | `kubectl argo rollouts set image zentinel-canary app=zentinel-store:2.0.0` | 02: pausa en 20 % |
| Promover | `kubectl argo rollouts promote zentinel-canary` | 03: 40 %, 04: 60 %, 05: 80 %, 06: 100 % |
| Simular fallo | `kubectl argo rollouts set image zentinel-canary app=zentinel-store:3.0.0` | 07: pausa en 20 % |
| Ver errores | `kubectl port-forward svc/zentinel-canary 8080:80` y abrir http://localhost:8080 | 08: errores visibles |
| Rollback | `kubectl argo rollouts abort zentinel-canary` | 09: abortado, v2 estable |
| Dejar sano | `kubectl argo rollouts undo zentinel-canary` | 10: Healthy |

## 3. Blue/Green

| Paso | Comando | Captura |
|---|---|---|
| Desplegar v1 | `kubectl apply -f bluegreen/rollout.yaml` | 11: Healthy |
| Liberar v2 | `kubectl argo rollouts set image zentinel-bluegreen app=zentinel-store:2.0.0` | 12: pausado, activo v1 y preview v2 |
| Validar | `kubectl port-forward svc/zentinel-preview 8081:80` | 13: preview en http://localhost:8081 |
| Promover | `kubectl argo rollouts promote zentinel-bluegreen` | 14: v2 activo |
| Rollback | `kubectl argo rollouts undo zentinel-bluegreen` y luego `promote zentinel-bluegreen` si queda pausado | 15: v1 activo |

El `port-forward` se conecta a un pod fijo: reinícialo después de cada cambio de versión.

## Ejecución automática (GitHub Actions)

El flujo `.github/workflows/demo.yml` crea un clúster temporal con kind en un servidor de GitHub, ejecuta `scripts/demo.sh` y guarda en `evidencias/` la salida de los comandos y las capturas.
