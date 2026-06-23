#!/usr/bin/env bash
set -euo pipefail

NAMESPACE="employee-app"
API_LABEL="app=employee-api"
DB_LABEL="app=postgres"
API_SERVICE="employee-api-service"
LOCAL_PORT="8080"

if ! command -v kubectl >/dev/null 2>&1; then
  echo "kubectl is required but not found"
  exit 1
fi

echo "=== Demo Start ==="

echo "[1/10] Context and namespace check"
export USE_GKE_GCLOUD_AUTH_PLUGIN=True
kubectl config current-context
kubectl get ns "$NAMESPACE"

echo "[2/10] Start port-forward (for Zscaler/proxy-safe demo path)"
kubectl port-forward -n "$NAMESPACE" "svc/$API_SERVICE" "$LOCAL_PORT:80" >/tmp/employee-api-pf.log 2>&1 &
PF_PID=$!
cleanup() {
  if ps -p "$PF_PID" >/dev/null 2>&1; then
    kill "$PF_PID" >/dev/null 2>&1 || true
  fi
}
trap cleanup EXIT

for i in $(seq 1 20); do
  if curl -s "http://localhost:$LOCAL_PORT/health" >/dev/null 2>&1; then
    break
  fi
  sleep 1
done

echo "[3/10] Show deployed objects"
kubectl get all -n "$NAMESPACE"
kubectl get ingress -n "$NAMESPACE" -o wide
kubectl get pvc -n "$NAMESPACE"
kubectl get hpa -n "$NAMESPACE"

echo "[4/10] API responses from database"
curl -s "http://localhost:$LOCAL_PORT/health" && echo
curl -s "http://localhost:$LOCAL_PORT/api/employees" && echo
curl -s "http://localhost:$LOCAL_PORT/api/stats" && echo
curl -s "http://localhost:$LOCAL_PORT/api/employees/1" && echo

echo "[5/10] Rolling update strategy evidence"
kubectl get deployment employee-api -n "$NAMESPACE" -o yaml | grep -A 5 strategy

echo "[6/10] API self-healing demo"
API_POD=$(kubectl get pods -n "$NAMESPACE" -l "$API_LABEL" -o jsonpath='{.items[0].metadata.name}')
echo "Deleting API pod: $API_POD"
kubectl delete pod -n "$NAMESPACE" "$API_POD"
kubectl wait --for=condition=available deployment/employee-api -n "$NAMESPACE" --timeout=180s
kubectl get pods -n "$NAMESPACE" -l "$API_LABEL"

echo "[7/10] DB self-healing + persistence demo"
BASELINE=$(curl -s "http://localhost:$LOCAL_PORT/api/employees" | tr -d '\n')
DB_POD=$(kubectl get pods -n "$NAMESPACE" -l "$DB_LABEL" -o jsonpath='{.items[0].metadata.name}')
echo "Deleting DB pod: $DB_POD"
kubectl delete pod -n "$NAMESPACE" "$DB_POD"
kubectl wait --for=condition=ready pod -n "$NAMESPACE" -l "$DB_LABEL" --timeout=240s
AFTER=$(curl -s "http://localhost:$LOCAL_PORT/api/employees" | tr -d '\n')
if [[ "$BASELINE" == "$AFTER" ]]; then
  echo "Persistence check: PASS (employee data unchanged after DB pod recreation)"
else
  echo "Persistence check: CHECK MANUALLY (response changed)"
fi

echo "[8/10] Internal-only DB exposure evidence"
kubectl get svc -n "$NAMESPACE"

echo "[9/10] ConfigMap and Secret evidence"
kubectl get configmap db-config -n "$NAMESPACE" -o yaml
kubectl get secret db-secret -n "$NAMESPACE" -o yaml

echo "[10/10] FinOps evidence"
kubectl get deployment employee-api -n "$NAMESPACE" -o jsonpath='{.spec.template.spec.containers[0].resources}' ; echo
kubectl top pods -n "$NAMESPACE" || true

echo "=== Demo Complete ==="
