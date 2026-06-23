# 🚀 Complete Setup Guide - Employee Kubernetes Multi-Tier Application

## 📋 Table of Contents

1. [Prerequisites](#prerequisites)
2. [Architecture Overview](#architecture-overview)
3. [Complete Setup Steps](#complete-setup-steps)
4. [Verification & Testing](#verification--testing)
5. [Demonstration Instructions](#demonstration-instructions)
6. [Cleanup](#cleanup)

---

## Prerequisites

### System Requirements
- **OS**: Linux, macOS, or Windows (WSL2)
- **RAM**: Minimum 4GB (8GB recommended for smooth operation)
- **Storage**: 20GB free space
- **Network**: Internet connectivity

### Required Tools

1. **Kubernetes Cluster** (1.24+)
   ```bash
   # Verify cluster
   kubectl cluster-info
   kubectl get nodes
   ```

2. **kubectl** (Kubernetes CLI)
   ```bash
   # Verify installation
   kubectl version --client
   ```

3. **Docker** (for building images)
   ```bash
   # Verify installation
   docker --version
   docker ps  # Verify daemon is running
   ```

4. **Docker Hub Account**
   - Create account at https://hub.docker.com
   - Get your username

5. **NGINX Ingress Controller** (for external access)
   ```bash
   # Check if installed
   kubectl get namespace ingress-nginx
   
   # If not installed, install it:
   kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/controller-v1.8.1/deploy/static/provider/cloud/deploy.yaml
   ```

### Optional Tools
- **curl** or **Postman** for API testing
- **htop** for monitoring resource usage
- **git** for version control

---

## Architecture Overview

### System Design

```
┌─────────────────────────────────────────────────────────┐
│              External Users (Internet)                   │
└────────────────────┬────────────────────────────────────┘
                     │ HTTP/HTTPS Request
                     ▼
        ┌────────────────────────────┐
        │  NGINX Ingress Controller  │
        │  (Routing & Load Balancing)│
        └────────────────┬───────────┘
                         │ employee-api.local
                         ▼
        ┌──────────────────────────────────────┐
        │  API Service (ClusterIP: 80 → 3000)  │
        │  (Internal Kubernetes Service)       │
        └────────────────┬─────────────────────┘
                         │ Round-Robin Load Balancing
        ┌────────────────┼────────────────────┐
        │                │                    │
        ▼                ▼                    ▼
    ┌────────┐      ┌────────┐          ┌────────┐
    │ API    │      │ API    │ ........  │ API    │
    │ Pod 1  │      │ Pod 2  │          │ Pod N  │
    │ :3000  │      │ :3000  │          │ :3000  │
    └────┬───┘      └────┬───┘          └────┬───┘
         │               │                   │
         └───────────────┼───────────────────┘
                         │ Connection Pool
                         ▼
        ┌────────────────────────────────────┐
        │  DB Service (ClusterIP: 5432)      │
        │  (Internal Only - No Ingress)      │
        └────────────────┬───────────────────┘
                         │ postgres-service DNS
                         ▼
        ┌────────────────────────────────────┐
        │  PostgreSQL Pod (1 Replica)        │
        │  Port: 5432                        │
        └────────────────┬───────────────────┘
                         │ Read/Write Data
                         ▼
        ┌────────────────────────────────────┐
        │  PersistentVolume (10Gi)           │
        │  Data Persistence Layer            │
        │  Survives Pod Restarts             │
        └────────────────────────────────────┘
```

### Component Details

| Component | Type | Replicas | Strategy | Storage |
|-----------|------|----------|----------|---------|
| API Service | Deployment | 4-10 (HPA) | RollingUpdate | None |
| Database | Deployment | 1 | Recreate | 10Gi PVC |

---

## Complete Setup Steps

### Step 1: Clone or Download the Project

```bash
# If using git
git clone <your-repo-url>
cd k8s-microservice-project

# Or if downloading as zip
unzip k8s-microservice-project.zip
cd k8s-microservice-project
```

### Step 2: Verify Project Structure

```bash
ls -la

# Expected structure:
# api-service/                 ← Node.js API application
# database/                    ← PostgreSQL setup
# kubernetes/                  ← Kubernetes manifests
# docs/                        ← Documentation
# build-and-push.sh           ← Docker build script
# deploy.sh                    ← Kubernetes deployment script
# cleanup.sh                   ← Cleanup script
# README.md                    ← Main documentation
```

### Step 3: Build Docker Images

```bash
# Set your Docker username
export DOCKER_USERNAME="your_docker_username"

# Option A: Using the automated script (Recommended)
chmod +x build-and-push.sh
./build-and-push.sh $DOCKER_USERNAME 1.0.0

# Option B: Manual build
cd api-service
docker build -t $DOCKER_USERNAME/employee-api:1.0.0 .
cd ../database
docker build -t $DOCKER_USERNAME/employee-db:1.0.0 .
cd ..
```

**What this does:**
- Builds optimized Docker images from the Dockerfiles
- Tags them with your Docker username
- Outputs images ready for pushing

### Step 4: Push Images to Docker Hub

```bash
# Login to Docker Hub
docker login

# Push images
docker push $DOCKER_USERNAME/employee-api:1.0.0
docker push $DOCKER_USERNAME/employee-db:1.0.0

# Verify push
docker search $DOCKER_USERNAME/employee-api
```

**Why push to Docker Hub:**
- Kubernetes cluster needs to pull these images
- Docker Hub is accessible from most clusters
- Images are versioned and persistent

### Step 5: Update Kubernetes Manifests

```bash
cd kubernetes

# Option A: Using the automated script (Recommended)
cd ..
./deploy.sh $DOCKER_USERNAME 1.0.0

# Option B: Manual update
# Edit 09-api-deployment.yaml and replace:
#   image: YOUR_DOCKER_HUB_USERNAME/employee-api:1.0.0
# with:
#   image: $DOCKER_USERNAME/employee-api:1.0.0
```

### Step 6: Deploy to Kubernetes

```bash
cd kubernetes

# Step 6a: Create namespace and configuration
kubectl apply -f 01-namespace.yaml
kubectl apply -f 02-configmap.yaml
kubectl apply -f 03-secret.yaml

# Step 6b: Setup storage
kubectl apply -f 04-storage.yaml
kubectl apply -f 05-pvc.yaml

# Step 6c: Deploy database
kubectl apply -f 06-database-service.yaml
kubectl apply -f 07-database-deployment.yaml

# Wait for database to be ready
echo "Waiting for database to be ready..."
kubectl wait --for=condition=ready pod -l app=postgres \
  -n employee-app --timeout=300s

# Step 6d: Deploy API service
kubectl apply -f 08-api-service.yaml
kubectl apply -f 09-api-deployment.yaml

# Wait for API to be ready
echo "Waiting for API to be ready..."
kubectl wait --for=condition=available --timeout=300s \
  deployment/employee-api -n employee-app

# Step 6e: Setup scaling and external access
kubectl apply -f 10-hpa.yaml
kubectl apply -f 11-ingress.yaml
```

**What each step deploys:**
1. **Namespace**: Isolates resources in `employee-app` namespace
2. **ConfigMap**: Stores database configuration (DB_HOST, DB_PORT, etc.)
3. **Secret**: Stores sensitive password (DB_PASSWORD)
4. **Storage**: PersistentVolume and PersistentVolumeClaim for data persistence
5. **Database**: PostgreSQL deployment with 1 replica
6. **API**: Node.js deployment with 4 replicas
7. **HPA**: Horizontal Pod Autoscaler (scales 4-10 pods based on CPU/Memory)
8. **Ingress**: NGINX Ingress for external access

---

## Verification & Testing

### Check Deployment Status

```bash
# 1. Check namespace
kubectl get namespace employee-app

# 2. Check pods (should see 4 API pods + 1 DB pod = 5 total)
kubectl get pods -n employee-app

# Expected output:
# NAME                             READY   STATUS    RESTARTS   AGE
# employee-api-xxxxx-xxxxx         1/1     Running   0          2m
# employee-api-xxxxx-xxxxx         1/1     Running   0          2m
# employee-api-xxxxx-xxxxx         1/1     Running   0          2m
# employee-api-xxxxx-xxxxx         1/1     Running   0          2m
# postgres-xxxxx-xxxxx             1/1     Running   0          3m

# 3. Check services
kubectl get svc -n employee-app

# Expected output:
# NAME                    TYPE        CLUSTER-IP      EXTERNAL-IP   PORT(S)
# employee-api-service    ClusterIP   10.96.xxx.xxx   <none>        80/TCP
# postgres-service        ClusterIP   10.96.xxx.xxx   <none>        5432/TCP

# 4. Check PersistentVolume and Claim
kubectl get pv,pvc -n employee-app

# 5. Check Ingress
kubectl get ingress -n employee-app

# 6. Check HPA
kubectl get hpa -n employee-app
```

### Test API Endpoints

```bash
# Option A: Port Forward (Easiest for Testing)
kubectl port-forward -n employee-app svc/employee-api-service 8080:80

# In another terminal, test endpoints:

# 1. Health check
curl http://localhost:8080/health

# Expected response:
# {
#   "status": "healthy",
#   "timestamp": "2024-01-15T10:30:00.000Z",
#   "service": "employee-api",
#   "version": "1.0.0"
# }

# 2. Get all employees
curl http://localhost:8080/api/employees

# Expected response:
# {
#   "success": true,
#   "count": 8,
#   "data": [
#     {
#       "id": 1,
#       "name": "Rajesh Kumar",
#       "email": "rajesh.kumar@company.com",
#       "department": "Engineering",
#       "salary": 85000
#     },
#     ...
#   ]
# }

# 3. Get employee by ID
curl http://localhost:8080/api/employees/1

# 4. Get statistics
curl http://localhost:8080/api/stats

# Expected response:
# {
#   "success": true,
#   "data": {
#     "total_employees": "8",
#     "average_salary": "77625",
#     "max_salary": "88000",
#     "min_salary": "68000",
#     "departments": "5"
#   }
# }
```

### Monitor Resource Usage

```bash
# Check resource metrics
kubectl top nodes
kubectl top pods -n employee-app

# Watch HPA in action
kubectl get hpa -n employee-app -w

# View pod logs
kubectl logs -n employee-app deployment/employee-api

# View database logs
kubectl logs -n employee-app deployment/postgres
```

---

## Demonstration Instructions

### Demonstration 1: Self-Healing

**Goal**: Show that Kubernetes automatically restarts failed pods

```bash
# Terminal 1: Watch pods
kubectl get pods -n employee-app -w

# Terminal 2: Delete an API pod
kubectl delete pod -n employee-app <pod-name>

# Terminal 3: Test API (verify it still works)
while true; do
  curl -s http://localhost:8080/api/employees | jq .count
  sleep 1
done

# Observe:
# - Pod is terminated
# - New pod is automatically created
# - API continues to respond (load balanced to other pods)
```

### Demonstration 2: Data Persistence

**Goal**: Show that database data survives pod deletion

```bash
# Terminal 1: Get initial employee count
curl http://localhost:8080/api/employees | jq .count

# Terminal 2: Delete database pod
kubectl delete pod -n employee-app -l app=postgres

# Terminal 3: Watch database pod restart
kubectl get pods -n employee-app -w

# Once pod is back, Terminal 2: Get employee count again
curl http://localhost:8080/api/employees | jq .count

# Observe:
# - Same employee count as before
# - Data was not lost despite pod deletion
```

### Demonstration 3: Rolling Updates

**Goal**: Show zero-downtime deployment updates

```bash
# Terminal 1: Watch pods
kubectl get deployment employee-api -n employee-app -w

# Terminal 2: Monitor API availability
while true; do
  if curl -s http://localhost:8080/health > /dev/null; then
    echo "$(date '+%H:%M:%S') - API is available"
  else
    echo "$(date '+%H:%M:%S') - API is DOWN"
  fi
  sleep 1
done

# Terminal 3: Trigger rolling update
# (Using image tag that exists or simulate with patch)
kubectl set image deployment/employee-api \
  employee-api=<new-image>:1.1.0 \
  -n employee-app

# Or simulate by triggering restart:
kubectl rollout restart deployment/employee-api -n employee-app

# Observe:
# - Pods restart one at a time
# - API never becomes unavailable
# - No dropped requests during update
```

### Demonstration 4: Horizontal Pod Autoscaling

**Goal**: Show dynamic scaling based on load

```bash
# Terminal 1: Watch HPA
kubectl get hpa -n employee-app -w

# Terminal 2: Generate load
kubectl run -it --rm load-generator \
  --image=busybox:1.28 \
  --restart=Never \
  -n employee-app \
  -- /bin/sh -c "while sleep 0.01; do wget -q -O- http://employee-api-service/api/employees; done"

# Observe:
# - Current replicas increase from 4 to more
# - Watch the TARGETS column (CPU/Memory usage)
# - Pods scale up when CPU/Memory crosses thresholds
# - Pods scale down when load decreases

# Stop the load generator:
# Ctrl+C in Terminal 2

# Pods will gradually scale back down
```

### Demonstration 5: Rolling Restart (Self-Healing During Restarts)

```bash
# Terminal 1: Continuous API testing
while true; do
  response=$(curl -s -w "%{http_code}" http://localhost:8080/api/employees)
  status_code="${response: -3}"
  echo "Status: $status_code at $(date '+%H:%M:%S')"
  sleep 2
done

# Terminal 2: Restart all API pods
kubectl rollout restart deployment/employee-api -n employee-app

# Observe:
# - Terminal 1 shows consistent 200 responses
# - No failed requests despite pod restarts
# - Zero downtime achieved through rolling strategy
```

---

## Cleanup

```bash
# Remove all resources
kubectl delete namespace employee-app

# Or use the cleanup script
chmod +x cleanup.sh
./cleanup.sh

# Verify cleanup
kubectl get namespace employee-app

# Delete Docker images (optional)
docker rmi $DOCKER_USERNAME/employee-api:1.0.0
docker rmi $DOCKER_USERNAME/employee-db:1.0.0
```

---

## Troubleshooting

### Pods Not Starting

```bash
# Check pod status
kubectl describe pod -n employee-app <pod-name>

# View logs
kubectl logs -n employee-app <pod-name>

# Check events
kubectl get events -n employee-app --sort-by='.lastTimestamp'
```

### API Not Responding

```bash
# Check service endpoints
kubectl get endpoints -n employee-app employee-api-service

# Test service connectivity
kubectl run -it --rm debug \
  --image=curlimages/curl:latest \
  --restart=Never \
  -n employee-app \
  -- sh

# Inside debug pod:
curl http://employee-api-service/health
curl http://postgres-service:5432  # Should fail gracefully
```

### Database Connection Failed

```bash
# Test database connection
kubectl exec -it -n employee-app <api-pod> -- sh

# Inside pod:
pg_isready -h postgres-service -U dbuser -d employeedb
```


## Quick Command Reference

```bash
# Setup & Deploy
./build-and-push.sh your_username 1.0.0
./deploy.sh your_username 1.0.0

# Monitor
kubectl get pods -n employee-app -w
kubectl top pods -n employee-app
kubectl logs -f -n employee-app deployment/employee-api

# Test
kubectl port-forward -n employee-app svc/employee-api-service 8080:80
curl http://localhost:8080/api/employees

# Clean Up
./cleanup.sh
```

---

**Last Updated**: 2026-01-15  
**Version**: 1.0.0
