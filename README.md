# Employee Multi-Tier Kubernetes Architecture

## 📋 Overview

This project demonstrates a production-ready, enterprise-grade multi-tier microservice architecture on Kubernetes with the following components:

- **API Service Tier**: Node.js Express application with connection pooling (4 pods, HPA 4-10)
- **Database Tier**: PostgreSQL with persistent storage (1 pod with data persistence)
- **Container Orchestration**: Kubernetes with rolling updates, HPA, self-healing, and FinOps optimization
- **External Access**: GKE-compatible Ingress manifest and external service access
- **Security**: Kubernetes Secrets for sensitive data, ConfigMap for configuration

### 🎯 Key Features

✅ **Self-Healing**: Automatic pod restart on failure  
✅ **Horizontal Pod Autoscaling**: Dynamic scaling between 4-10 pods  
✅ **Rolling Updates**: Zero-downtime deployments  
✅ **Data Persistence**: PostgreSQL data survives pod deletions  
✅ **Security**: Non-root user, encrypted secrets, read-only filesystem  
✅ **Performance**: Connection pooling, health checks, graceful shutdown  
✅ **Cost Optimization**: Resource limits, HPA, and scaling recommendations  

## 🏗️ Architecture Diagram

```
┌─────────────────────────────────────────────────────────┐
│                        Internet                         │
└───────────────┬─────────────────────────────────────────┘
                │
        ┌───────▼────────┐
        │   Ingress      │
        │  (nginx)       │
        └───────┬────────┘
                │
   ┌────────────┼────────────┐
   │            │            │
   │   ┌────────▼────────┐   │
   │   │ API Pod 1       │   │
   │   │ :3000           │   │
   │   └────────┬────────┘   │
   │   ┌────────▼────────┐   │
   │   │ API Pod 2       │   │ Deployment (4 replicas)
   │   │ :3000           │   │ RollingUpdate Strategy
   │   └────────┬────────┘   │ HPA: 4-10 pods
   │   ┌────────▼────────┐   │ Resource: CPU 70%, Mem 80%
   │   │ API Pod 3       │   │
   │   │ :3000           │   │
   │   └────────┬────────┘   │
   │   ┌────────▼────────┐   │
   │   │ API Pod 4       │   │
   │   │ :3000           │   │
   │   └────────┬────────┘   │
   │            │            │
   └────────────┼────────────┘
        ┌───────▼────────────┐
        │ API Service        │
        │ ClusterIP          │
        └───────┬────────────┘
                │
        ┌───────▼────────────┐
        │ DB Service         │
        │ postgres-service   │
        │ ClusterIP (Internal)
        └───────┬────────────┘
                │
        ┌───────▼────────────┐
        │ PostgreSQL Pod     │
        │ 1 Replica          │
        │ Recreate Strategy  │
        └───────┬────────────┘
                │
        ┌───────▼────────────┐
        │ PersistentVolume   │
        │ 10Gi Storage       │
        │ Data Persistence   │
        └────────────────────┘
```

## 🚀 Quick Start (Automated)

For the fastest setup, use the provided automation scripts:

### Option 1: Fully Automated (Recommended)

```bash
# 1. Build and push Docker images to Docker Hub
cd api-service
npm install
cd ..
./build-and-push.sh your_docker_username 1.0.0

# 2. Deploy to Kubernetes
./deploy.sh your_docker_username 1.0.0

# 3. Port forward to test locally (required for vpn user)
kubectl port-forward -n employee-app svc/employee-api-service 8080:80

# 4. Test the API
curl http://localhost:8080/api/employees
```

### Option 2: Manual Setup (Step by Step)

#### Prerequisites

- Kubernetes cluster (1.24+)
- kubectl configured
- Docker installed
- Docker Hub account
- Ingress support enabled in the target cluster

### Cloud Authentication and Cluster Access

#### GKE (Used in this project)

```bash
# Install and initialize gcloud once
gcloud auth login
gcloud config set project YOUR_GCP_PROJECT_ID

# Enable GKE auth plugin for kubectl
export USE_GKE_GCLOUD_AUTH_PLUGIN=True

# Get cluster credentials
gcloud container clusters get-credentials YOUR_CLUSTER_NAME \
        --zone YOUR_ZONE \
        --project YOUR_GCP_PROJECT_ID

# Verify context and access
kubectl config current-context
kubectl get ns
```

#### If you deploy on another cloud (what to change)

1. EKS (AWS)

```bash
aws configure
aws eks update-kubeconfig --region YOUR_REGION --name YOUR_CLUSTER_NAME
kubectl config current-context
```

2. AKS (Azure)

```bash
az login
az account set --subscription YOUR_SUBSCRIPTION_ID
az aks get-credentials --resource-group YOUR_RG --name YOUR_CLUSTER_NAME
kubectl config current-context
```

3. Ingress manifest changes by cloud
- GKE: keep `spec.ingressClassName: gce` in `kubernetes/11-ingress.yaml`
- EKS with AWS Load Balancer Controller: set class/annotations for ALB (for example `alb`)
- AKS with NGINX Ingress: set class to `nginx`

4. StorageClass changes by cloud
- GKE: `standard` (already used)
- EKS: typically `gp2` or `gp3`
- AKS: typically `managed-csi` or `managed-premium`

5. Do not change these across clouds
- Service names (`employee-api-service`, `postgres-service`)
- ConfigMap/Secret wiring
- HPA and deployment strategies
- API and DB application code

### Step 1: Build Docker Images

```bash
# Build API service image
cd api-service
docker build -t YOUR_DOCKER_HUB_USERNAME/employee-api:1.0.0 .

# Build Database image
cd ../database
docker build -t YOUR_DOCKER_HUB_USERNAME/employee-db:1.0.0 .

# Push to Docker Hub
docker push YOUR_DOCKER_HUB_USERNAME/employee-api:1.0.0
docker push YOUR_DOCKER_HUB_USERNAME/employee-db:1.0.0
```

### Step 2: Update Kubernetes Manifests

Edit `kubernetes/09-api-deployment.yaml` and replace:
```yaml
image: YOUR_DOCKER_HUB_USERNAME/employee-api:1.0.0
```

Also update database deployment with correct image if using custom image.

### Step 3: Deploy to Kubernetes

```bash
cd kubernetes

# Deploy all resources
kubectl apply -f 01-namespace.yaml
kubectl apply -f 02-configmap.yaml
kubectl apply -f 03-secret.yaml
kubectl apply -f 05-pvc.yaml
kubectl apply -f 06-database-service.yaml
kubectl apply -f 07-database-deployment.yaml

# Wait for database
kubectl wait --for=condition=ready pod -l app=postgres -n employee-app --timeout=300s

# Deploy API
kubectl apply -f 08-api-service.yaml
kubectl apply -f 09-api-deployment.yaml
kubectl apply -f 10-hpa.yaml
kubectl apply -f 11-ingress.yaml
```

For local clusters using a manual hostPath PV, apply `04-storage.yaml` before `05-pvc.yaml`.
For GKE, do not apply `04-storage.yaml`.

## 📊 Verify Deployment

```bash
# Check all resources
kubectl get all -n employee-app

# Check pods
kubectl get pods -n employee-app -w

# Check services
kubectl get svc -n employee-app

# Check PVC
kubectl get pvc -n employee-app

# Check Ingress
kubectl get ingress -n employee-app
```

## 🔗 Access the API

### Option 1: Port Forward (Development) (required for vpn user only)

```bash
kubectl port-forward -n employee-app svc/employee-api-service 8080:80
```

Then access: `http://localhost:8080`

Note: In corporate networks with Zscaler (or similar proxy/tunnel tools), direct access to Kubernetes API server or ingress IP may reset intermittently. In that case, use port-forward for stable demo and validation.

### Option 2: Using Ingress (Production)

Add to `/etc/hosts`:
```
130.211.31.229 employee-api.local
```

Then access: `http://employee-api.local`

If your ingress IP changes, update `/etc/hosts` with the new IP.

### Option 3: Current GKE Endpoint

Current external API URL:

`http://130.211.31.229`

Use host header with the ingress IP:

```bash
curl -H "Host: employee-api.local" http://130.211.31.229/api/employees
```

## 🎬 Final Demo Script (One-Liner)

Use this single command for recording (recommended for Zscaler-restricted networks):

```bash
bash scripts/final-demo.sh
```

What it covers automatically:
1. Pre-checks and context validation.
2. Port-forward (if you use any vpn like zscalar) startup to `localhost:8080`.
3. Object status (`get all`, ingress, PVC, HPA).
4. API calls (`/health`, `/api/employees`, `/api/stats`, `/api/employees/1`).
5. Rolling update strategy display.
6. API self-healing (delete one API pod and verify recreation).
7. DB self-healing + persistence check (delete DB pod and verify data still available).
8. Internal-only DB service verification.
9. ConfigMap and Secret evidence.
10. FinOps evidence (resources + `kubectl top pods`).

## 📡 API Endpoints

### Health Check
```bash
curl http://localhost:8080/health
```

Response:
```json
{
  "status": "healthy",
  "timestamp": "2024-01-15T10:30:00.000Z",
  "service": "employee-api",
  "version": "1.0.0"
}
```

### Get All Employees
```bash
curl http://localhost:8080/api/employees
```

### Get Employee by ID
```bash
curl http://localhost:8080/api/employees/1
```

### Get Statistics
```bash
curl http://localhost:8080/api/stats
```

## 🔄 Demonstrating Kubernetes Features

### 1. Self-Healing

```bash
# List pods
kubectl get pods -n employee-app

# Delete an API pod
kubectl delete pod -n employee-app <pod-name>

# Watch it recreate automatically
kubectl get pods -n employee-app -w
```

### 2. Rolling Updates

```bash
# Update API image
kubectl set image deployment/employee-api \
  employee-api=YOUR_DOCKER_HUB_USERNAME/employee-api:2.0.0 \
  -n employee-app

# Watch the rolling update
kubectl rollout status deployment/employee-api -n employee-app
```

### 3. Data Persistence

```bash
# Insert sample data via API if needed
# Delete database pod
kubectl delete pod -n employee-app <postgres-pod-name>

# Wait for it to restart
kubectl get pods -n employee-app -w

# Verify data still exists
curl http://localhost:8080/api/employees
```

### 4. Horizontal Pod Autoscaling

```bash
# Watch HPA status
kubectl get hpa -n employee-app -w

# Generate load to trigger scaling
kubectl run -it --rm load-generator --image=busybox /bin/sh
# Inside the pod, run:
# while sleep 0.01; do wget -q -O- http://employee-api-service.employee-app/api/employees; done
```

## 📊 Resource Utilization

### CPU and Memory Allocation

**API Service (Per Pod):**
- Request: 100m CPU, 128Mi Memory
- Limit: 200m CPU, 256Mi Memory

**Database Service:**
- Request: 250m CPU, 256Mi Memory
- Limit: 500m CPU, 512Mi Memory

**Total for 4 API pods + 1 DB:**
- Total Request: 650m CPU, 768Mi Memory
- Total Limit: 1300m CPU, 1.5Gi Memory

## 💰 FinOps: Cost Optimization Opportunities

### 1. **Resource Right-Sizing**
- **Current**: 4 pods with 100m CPU/128Mi memory each
- **Opportunity**: Use HPA to scale down to 2 pods during off-peak hours
- **Savings**: ~50% reduction in pod costs during low traffic periods
- **Implementation**: Configure HPA with time-based schedules using CronJobs

### 2. **Spot Instances/Preemptible VMs**
- **Current**: Using regular on-demand nodes
- **Opportunity**: Run API tier on spot instances (70-90% cheaper)
- **Savings**: ~$200-300/month for typical workload
- **Implementation**: Add node affinity to schedule API pods on spot nodes

### 3. **Storage Optimization**
- **Current**: 10Gi PVC allocated for database
- **Opportunity**: Implement automated backups and cleanup; use snapshot-based storage
- **Savings**: ~$3-5/month per Gi if optimized
- **Implementation**: Add retention policies and use cheaper storage classes

### 4. **Container Image Optimization** (Bonus)
- **Current**: Multi-stage build (good start)
- **Opportunity**: Further reduce image size (remove unnecessary layers)
- **Savings**: Faster deployment, reduced storage, faster pulls

### 5. **Reserved Instances**
- **Current**: On-demand instances
- **Opportunity**: Commit to 1-3 year reservations for baseline capacity
- **Savings**: 30-40% discount for predictable workloads

## 🔐 Security Features

### 1. **Secret Management**
- Database password stored in Kubernetes Secrets (base64 encoded in etcd)
- Not visible in pod definitions or environment

### 2. **Network Policies**
- Database service only accessible within cluster (ClusterIP)
- API service exposed via Ingress with TLS support

### 3. **RBAC**
- Namespace isolation
- Minimal permissions per service

### 4. **Security Context**
- Non-root user for API service
- Read-only root filesystem where possible
- No privilege escalation

## 📝 Configuration Management

### ConfigMap (Non-sensitive)
```yaml
DB_HOST: "postgres-service"
DB_PORT: "5432"
DB_NAME: "employeedb"
DB_USER: "dbuser"
```

### Secrets (Sensitive)
```yaml
DB_PASSWORD: "<base64-encoded-value>"
POSTGRES_PASSWORD: "<base64-encoded-value>"
```

## 🐛 Troubleshooting

### API Pod Not Starting
```bash
kubectl logs -n employee-app deployment/employee-api
kubectl describe pod -n employee-app <pod-name>
```

### Database Connection Issues
```bash
# Test connection from API pod
kubectl exec -it -n employee-app <api-pod> -- sh
# Inside pod: pg_isready -h postgres-service -U dbuser
```

### Persistence Issues
```bash
# Check PVC status
kubectl get pvc -n employee-app
kubectl describe pvc -n employee-app postgres-pvc

# Check PV status
kubectl get pv
kubectl describe pv postgres-pv
```

## 📦 Tech Stack

- **Language**: Node.js 18 (LTS)
- **Framework**: Express.js
- **Database**: PostgreSQL 15
- **Container Runtime**: Docker
- **Orchestration**: Kubernetes 1.24+
- **Ingress**: GKE Ingress Controller (gce)

## 🎯 Learning Outcomes

This project demonstrates:
- Multi-tier microservice architecture
- Containerization best practices
- Kubernetes deployments and rolling updates
- Persistent storage management
- Service-to-service communication
- Configuration management with ConfigMap/Secrets
- Horizontal Pod Autoscaling (HPA)
- Self-healing and fault tolerance
- FinOps cost optimization
- Production-ready practices

## 📚 References

- [Kubernetes Official Docs](https://kubernetes.io/docs/)
- [Kubernetes API Reference](https://kubernetes.io/docs/reference/)
- [GKE Ingress Documentation](https://cloud.google.com/kubernetes-engine/docs/concepts/ingress)
- [PostgreSQL Documentation](https://www.postgresql.org/docs/)
- [Node.js Best Practices](https://nodejs.org/en/docs/)

## 👨‍💻 Author & Repository

- **Repository**: [Link to GitHub](https://github.com/Dineshsikder/k8s-multitier-microservice.git)
- **Docker Hub Images**:
        - API: `dinesh9605/employee-api:1.0.0`
        - Database: `dinesh9605/employee-db:1.0.0`
- **Service API URL**: `http://130.211.31.229/api/employees` 
- **Service API URL**: `http://employee-api.local/api/employees`
- **Screen Recording**: [demo video link here](https://drive.google.com/file/d/1ZtML9E12e7J9OgXqJKxYgOoCDY5CzGSi/view?usp=sharing)

## 📄 License

MIT License - Feel free to use for educational purposes.

---

**Last Updated**: 2026-06-22
**Version**: 1.0.0
