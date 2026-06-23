# Deployment & Execution Guide

## 📋 Pre-Deployment Checklist

- [ ] Docker installed and configured
- [ ] Kubernetes cluster running (1.24+)
- [ ] kubectl configured and connected to cluster
- [ ] NGINX Ingress Controller installed
- [ ] Docker Hub account with push access
- [ ] Sufficient disk space (~20GB for data, images)
- [ ] Network connectivity to docker.io and GitHub

## 🐳 Building Docker Images

### Build Locally

```bash
#!/bin/bash

# Set your Docker Hub username
DOCKER_USERNAME="your_dockerhub_username"
VERSION="1.0.0"

# Build API Service
echo "Building API service..."
cd api-service
docker build -t ${DOCKER_USERNAME}/employee-api:${VERSION} .
docker tag ${DOCKER_USERNAME}/employee-api:${VERSION} ${DOCKER_USERNAME}/employee-api:latest
echo "✓ API service built"

# Build Database
echo "Building database service..."
cd ../database
docker build -t ${DOCKER_USERNAME}/employee-db:${VERSION} .
docker tag ${DOCKER_USERNAME}/employee-db:${VERSION} ${DOCKER_USERNAME}/employee-db:latest
echo "✓ Database service built"

# List built images
echo ""
echo "Built images:"
docker images | grep ${DOCKER_USERNAME}
```

### Push to Docker Hub

```bash
#!/bin/bash

DOCKER_USERNAME="your_dockerhub_username"
VERSION="1.0.0"

# Login to Docker Hub
docker login

# Push images
echo "Pushing API image..."
docker push ${DOCKER_USERNAME}/employee-api:${VERSION}
docker push ${DOCKER_USERNAME}/employee-api:latest

echo "Pushing Database image..."
docker push ${DOCKER_USERNAME}/employee-db:${VERSION}
docker push ${DOCKER_USERNAME}/employee-db:latest

echo "✓ Images pushed successfully"
```

## 🚀 Kubernetes Deployment

### Full Deployment Script

```bash
#!/bin/bash
set -e

NAMESPACE="employee-app"
DOCKER_USERNAME="your_dockerhub_username"
API_IMAGE="${DOCKER_USERNAME}/employee-api:1.0.0"

echo "========================================="
echo "Starting Kubernetes Deployment"
echo "========================================="
echo ""

# Step 1: Namespace
echo "[1/11] Creating namespace..."
kubectl apply -f kubernetes/01-namespace.yaml
sleep 2

# Step 2: ConfigMap
echo "[2/11] Creating ConfigMap..."
kubectl apply -f kubernetes/02-configmap.yaml
sleep 1

# Step 3: Secrets
echo "[3/11] Creating Secrets..."
kubectl apply -f kubernetes/03-secret.yaml
sleep 1

# Step 4: Storage
echo "[4/11] Setting up storage..."
kubectl apply -f kubernetes/04-storage.yaml
kubectl apply -f kubernetes/05-pvc.yaml
sleep 2

# Wait for PVC
echo "   Waiting for PVC to be bound..."
kubectl wait --for=jsonpath='{.status.phase}'=Bound \
  pvc/postgres-pvc -n ${NAMESPACE} --timeout=60s || true

# Step 5: Database Service
echo "[5/11] Creating database service..."
kubectl apply -f kubernetes/06-database-service.yaml
sleep 1

# Step 6: Database Deployment
echo "[6/11] Deploying database..."
kubectl apply -f kubernetes/07-database-deployment.yaml

# Wait for database pod
echo "   Waiting for database pod to be ready..."
kubectl wait --for=condition=ready pod -l app=postgres \
  -n ${NAMESPACE} --timeout=300s

echo "   ✓ Database is ready"
sleep 5

# Step 7: API Service
echo "[7/11] Creating API service..."
kubectl apply -f kubernetes/08-api-service.yaml
sleep 1

# Step 8: Update API image in deployment
echo "[8/11] Updating API deployment image..."
# Ensure the image is correct before applying
sed -i "s|YOUR_DOCKER_HUB_USERNAME|${DOCKER_USERNAME}|g" kubernetes/09-api-deployment.yaml
kubectl apply -f kubernetes/09-api-deployment.yaml

# Wait for API deployment
echo "   Waiting for API deployment to be ready..."
kubectl wait --for=condition=available --timeout=300s \
  deployment/employee-api -n ${NAMESPACE}

echo "   ✓ API is ready"
sleep 5

# Step 9: HPA
echo "[9/11] Setting up Horizontal Pod Autoscaler..."
kubectl apply -f kubernetes/10-hpa.yaml
sleep 1

# Step 10: Ingress
echo "[10/11] Creating Ingress..."
kubectl apply -f kubernetes/11-ingress.yaml
sleep 2

# Step 11: Verification
echo "[11/11] Verifying deployment..."
echo ""

echo "Namespace:"
kubectl get namespace ${NAMESPACE}
echo ""

echo "Pods:"
kubectl get pods -n ${NAMESPACE}
echo ""

echo "Services:"
kubectl get svc -n ${NAMESPACE}
echo ""

echo "PVC:"
kubectl get pvc -n ${NAMESPACE}
echo ""

echo "Ingress:"
kubectl get ingress -n ${NAMESPACE}
echo ""

echo "HPA:"
kubectl get hpa -n ${NAMESPACE}
echo ""

echo "========================================="
echo "✓ Deployment Complete!"
echo "========================================="
echo ""
echo "Next steps:"
echo "1. Add to /etc/hosts:"
echo "   127.0.0.1 employee-api.local"
echo ""
echo "2. Port forward (for testing):"
echo "   kubectl port-forward -n ${NAMESPACE} svc/employee-api-service 8080:80"
echo ""
echo "3. Access API:"
echo "   http://localhost:8080/api/employees"
echo "   http://employee-api.local/api/employees"
echo ""
```

## 🔍 Post-Deployment Verification

### Health Check Script

```bash
#!/bin/bash

NAMESPACE="employee-app"
API_URL="http://localhost:8080"

echo "=== Verification Report ==="
echo ""

# 1. Pod Status
echo "1. Pod Status:"
kubectl get pods -n ${NAMESPACE}
echo ""

# 2. Test Health Endpoint
echo "2. API Health Check:"
curl -s ${API_URL}/health | jq . || echo "❌ Health check failed"
echo ""

# 3. Test Employees Endpoint
echo "3. Fetch Employees:"
curl -s ${API_URL}/api/employees | jq . || echo "❌ Employees endpoint failed"
echo ""

# 4. Test Stats Endpoint
echo "4. Statistics:"
curl -s ${API_URL}/api/stats | jq . || echo "❌ Stats endpoint failed"
echo ""

# 5. Resource Usage
echo "5. Resource Usage:"
kubectl top pods -n ${NAMESPACE} 2>/dev/null || echo "Metrics not available"
echo ""

# 6. HPA Status
echo "6. HPA Status:"
kubectl get hpa -n ${NAMESPACE}
echo ""

echo "=== Verification Complete ==="
```

## 🧪 Testing Scenarios

### Test 1: Self-Healing

```bash
#!/bin/bash

NAMESPACE="employee-app"

echo "=== Testing Self-Healing ==="
echo ""

# Get initial pod count
INITIAL_PODS=$(kubectl get pods -n ${NAMESPACE} -l app=employee-api --no-headers | wc -l)
echo "Initial API pods: ${INITIAL_PODS}"

# Delete a pod
POD_TO_DELETE=$(kubectl get pod -n ${NAMESPACE} -l app=employee-api -o name | head -1)
echo "Deleting pod: ${POD_TO_DELETE}"
kubectl delete ${POD_TO_DELETE} -n ${NAMESPACE}

# Watch for recreation
echo "Waiting for pod to recreate..."
sleep 5

NEW_PODS=$(kubectl get pods -n ${NAMESPACE} -l app=employee-api --no-headers | wc -l)
echo "Current API pods: ${NEW_PODS}"

if [ ${NEW_PODS} -eq ${INITIAL_PODS} ]; then
  echo "✓ Self-healing successful - pod was recreated"
else
  echo "❌ Self-healing failed"
fi
```

### Test 2: Data Persistence

```bash
#!/bin/bash

NAMESPACE="employee-app"

echo "=== Testing Data Persistence ==="
echo ""

# Get initial data
echo "1. Fetching employees before pod deletion..."
curl -s http://localhost:8080/api/employees | jq .count

# Delete database pod
DB_POD=$(kubectl get pod -n ${NAMESPACE} -l app=postgres -o name)
echo ""
echo "2. Deleting database pod: ${DB_POD}"
kubectl delete ${DB_POD} -n ${NAMESPACE}

# Wait for restart
echo "3. Waiting for database pod to restart..."
kubectl wait --for=condition=ready pod -l app=postgres \
  -n ${NAMESPACE} --timeout=300s

sleep 5

# Verify data
echo ""
echo "4. Fetching employees after pod deletion..."
curl -s http://localhost:8080/api/employees | jq .count

echo ""
echo "✓ Data persistence test complete"
```

### Test 3: Rolling Update

```bash
#!/bin/bash

NAMESPACE="employee-app"

echo "=== Testing Rolling Update ==="
echo ""

# Get current image
CURRENT_IMAGE=$(kubectl get deployment employee-api -n ${NAMESPACE} \
  -o jsonpath='{.spec.template.spec.containers[0].image}')

echo "Current image: ${CURRENT_IMAGE}"
echo ""

# Simulate version update (change tag to 1.1.0 or 'latest')
NEW_IMAGE="${CURRENT_IMAGE%:*}:1.1.0"
echo "Updating to: ${NEW_IMAGE}"

# Start rollout
kubectl set image deployment/employee-api \
  employee-api=${NEW_IMAGE} \
  -n ${NAMESPACE}

# Watch rollout
echo ""
echo "Watching rollout..."
kubectl rollout status deployment/employee-api -n ${NAMESPACE} -w
```

### Test 4: Load Testing & HPA

```bash
#!/bin/bash

NAMESPACE="employee-app"

echo "=== Testing HPA with Load ==="
echo ""

# Start load generator
echo "Starting load generator pod..."
kubectl run load-generator \
  --image=busybox:1.28 \
  --restart=Never \
  -n ${NAMESPACE} \
  -- /bin/sh -c "while sleep 0.01; do wget -q -O- http://employee-api-service/api/employees; done" &

LOAD_PID=$!

# Monitor HPA
echo "Monitoring HPA (press Ctrl+C to stop)..."
kubectl get hpa -n ${NAMESPACE} -w

# Cleanup
kill $LOAD_PID
kubectl delete pod load-generator -n ${NAMESPACE}
```

## 🛑 Cleanup

```bash
#!/bin/bash

NAMESPACE="employee-app"

echo "=== Cleaning Up ==="
echo ""

# Delete namespace (cascades to all resources)
echo "Deleting namespace: ${NAMESPACE}"
kubectl delete namespace ${NAMESPACE}

# Verify cleanup
echo "Verifying cleanup..."
sleep 5
kubectl get namespace ${NAMESPACE} 2>/dev/null && \
  echo "❌ Namespace still exists" || \
  echo "✓ Cleanup complete"
```

## 🐛 Troubleshooting

### API Pod Not Starting

```bash
# Check logs
kubectl logs -n employee-app deployment/employee-api

# Check pod events
kubectl describe pod -n employee-app <pod-name>

# Check resource constraints
kubectl top nodes
kubectl top pods -n employee-app
```

### Database Connection Failed

```bash
# Test database connectivity from API pod
kubectl exec -it -n employee-app <api-pod> -- sh
  
# Inside pod:
ping postgres-service
pg_isready -h postgres-service -U dbuser -d employeedb
psql -h postgres-service -U dbuser -d employeedb -c "SELECT 1"
```

### Ingress Not Working

```bash
# Check Ingress status
kubectl get ingress -n employee-app
kubectl describe ingress employee-api-ingress -n employee-app

# Check Ingress Controller logs
kubectl logs -n ingress-nginx -l app.kubernetes.io/name=ingress-nginx

# Test service endpoint
kubectl port-forward -n employee-app svc/employee-api-service 8080:80
```

## ☁️ GKE Execution Log (Actual Run)

This section documents the exact journey from GCP login to successful endpoint validation on GKE Autopilot.

### Environment Used

- Project ID: `project-519b421e-dabc-49c5-8f4`
- Cluster Name: `employee-gke`
- Region: `us-central1`
- Cluster Mode: GKE Autopilot
- Docker Images:
  - `dinesh9605/employee-api:1.0.0`
  - `dinesh9605/employee-db:1.0.0`

### End-to-End Command Flow

```bash
# 1) Install gcloud (snap requires classic)
sudo snap install google-cloud-cli --classic

# 2) Install GKE auth plugin
# Note: snap-based gcloud blocked component install, so standalone SDK path was used
cd /home/nagarro
tar -xzf NAGP_2026/k8s-microservice-project/google-cloud-cli-linux-x86_64.tar.gz
google-cloud-sdk/bin/gcloud components install gke-gcloud-auth-plugin --quiet
sudo cp /home/nagarro/google-cloud-sdk/bin/gke-gcloud-auth-plugin /usr/local/bin/

# 3) Login and set project
gcloud auth login
gcloud config set project project-519b421e-dabc-49c5-8f4

# 4) Connect kubeconfig to cluster
gcloud container clusters get-credentials employee-gke --region us-central1
export USE_GKE_GCLOUD_AUTH_PLUGIN=True
kubectl cluster-info

# 5) Deploy manifests (GKE-compatible order)
cd /home/nagarro/NAGP_2026/k8s-microservice-project/kubernetes
kubectl apply -f 01-namespace.yaml
kubectl apply -f 02-configmap.yaml
kubectl apply -f 03-secret.yaml
kubectl apply -f 05-pvc.yaml
kubectl apply -f 06-database-service.yaml
kubectl apply -f 07-database-deployment.yaml
kubectl apply -f 08-api-service.yaml
kubectl apply -f 09-api-deployment.yaml
kubectl apply -f 10-hpa.yaml
kubectl apply -f 11-ingress.yaml

# 6) Verify
kubectl get pods,svc,pvc,ingress,hpa -n employee-app
```

### Issues Faced, Why They Happened, and Resolutions

| Stage | Issue | Why It Happened | Resolution |
|------|-------|-----------------|------------|
| gcloud install | `snap` blocked normal install | `google-cloud-cli` snap uses classic confinement and needs explicit trust | Re-ran install with `--classic` |
| apt install | `Signed-By` conflict for Microsoft repo | Duplicate apt source entries with different keyrings | Disabled duplicate file (`microsoft-prod.list`) |
| plugin install | `Unable to locate package google-cloud-cli-gke-gcloud-auth-plugin` | apt sources did not contain Google Cloud apt repo package metadata | Installed plugin using standalone SDK components |
| component install | `You cannot perform this action ... managed by external package manager` | snap-managed gcloud prevents `gcloud components install` | Used extracted standalone SDK (`google-cloud-sdk/bin/gcloud`) |
| node visibility | `kubectl get nodes` returned `No resources found` | Autopilot provisions nodes only when workloads need capacity | Continued deployment; nodes appeared on demand |
| pvc scheduling | PVC stayed `Pending` and provisioning failed topology checks | `standard-rwo` (WaitForFirstConsumer + CSI topology) hit node topology issue during early scheduling | Changed PVC storage class to `standard` (Immediate), recreated PVC |
| api crash | `exec: "/sbin/dumb-init": no such file or directory` | Docker image ENTRYPOINT path mismatch in runtime image | Overrode deployment container command to `node server.js` |
| db schema missing | API returned `relation "employees" does not exist` | DB initially ran with `postgres:15-alpine` and then reused existing volume, so init scripts did not run | Switched DB image to `dinesh9605/employee-db:1.0.0`; deleted old PVC and redeployed DB |
| ingress warning | deprecated ingress annotation warning | `kubernetes.io/ingress.class` is deprecated | Updated to `spec.ingressClassName: gce` |

### Manifest Changes Applied for GKE

1. `kubernetes/05-pvc.yaml`
  - `storageClassName` changed from `standard-rwo` to `standard` during final stabilization.

2. `kubernetes/08-api-service.yaml`
  - `type` changed from `ClusterIP` to `LoadBalancer` for external API access.

3. `kubernetes/09-api-deployment.yaml`
  - Added `command: ["node", "server.js"]` to bypass invalid runtime entrypoint.

4. `kubernetes/07-database-deployment.yaml`
  - Image changed to `dinesh9605/employee-db:1.0.0` so init scripts and seed data run.

5. `kubernetes/11-ingress.yaml`
  - Migrated to GKE ingress class via `spec.ingressClassName: gce`.

### Final Successful State

```bash
kubectl get pods -n employee-app
# employee-api: 4/4 Running
# postgres: 1/1 Running

kubectl get svc -n employee-app
# employee-api-service: LoadBalancer with EXTERNAL-IP assigned
```

External API URL:

- `http://35.253.193.37`

Endpoint validation:

```bash
curl -s http://35.253.193.37/health
# healthy response returned

curl -s http://35.253.193.37/api/employees
# success: true, count: 8

curl -s http://35.253.193.37/api/stats
# success: true with aggregate stats
```

### Key Learnings

1. Snap-managed gcloud is fast to install, but plugin/component flows are easier with standalone SDK when advanced components are required.
2. GKE Autopilot can show temporary `No resources found` for nodes before scheduling.
3. Storage class behavior (`WaitForFirstConsumer` vs `Immediate`) can affect first-time scheduling outcomes.
4. PostgreSQL init scripts only run on first initialization of an empty data directory.

---

**Last Updated**: 2026-06-22
