#!/bin/bash
# Kubernetes deployment automation script

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
NAMESPACE="employee-app"
DOCKER_USERNAME="${1:-}"
VERSION="${2:-1.0.0}"
KUBECONFIG_CONTEXT=""

# Parse arguments
parse_arguments() {
    if [ -z "$DOCKER_USERNAME" ]; then
        echo -e "${RED}Error: Docker Hub username is required${NC}"
        echo "Usage: $0 <docker-username> [version]"
        echo "Example: $0 myusername 1.0.0"
        exit 1
    fi
}

# Verify prerequisites
verify_prerequisites() {
    echo -e "${BLUE}Verifying prerequisites...${NC}"
    
    # Check kubectl
    if ! command -v kubectl &> /dev/null; then
        echo -e "${RED}✗ kubectl not found. Please install kubectl.${NC}"
        exit 1
    fi
    echo -e "${GREEN}✓ kubectl is installed${NC}"
    
    # Check cluster connectivity
    if ! kubectl cluster-info > /dev/null 2>&1; then
        echo -e "${RED}✗ Cannot connect to Kubernetes cluster${NC}"
        exit 1
    fi
    echo -e "${GREEN}✓ Connected to Kubernetes cluster${NC}"
    
    # Check current context
    CURRENT_CONTEXT=$(kubectl config current-context)
    echo -e "${GREEN}✓ Current context: ${CURRENT_CONTEXT}${NC}"
    
    # Verify NGINX Ingress
    if ! kubectl get namespace ingress-nginx > /dev/null 2>&1; then
        echo -e "${YELLOW}⚠ NGINX Ingress Controller not found${NC}"
        echo -e "${YELLOW}  You may need to install it separately${NC}"
    else
        echo -e "${GREEN}✓ NGINX Ingress Controller found${NC}"
    fi
    
    echo ""
}

# Create directory structure if needed
create_structure() {
    if [ ! -d "kubernetes" ]; then
        echo -e "${RED}✗ kubernetes directory not found${NC}"
        exit 1
    fi
}

# Update deployment YAML with correct image
update_deployment_yaml() {
    echo -e "${BLUE}Updating deployment YAML...${NC}"
    
    DEPLOYMENT_FILE="kubernetes/09-api-deployment.yaml"
    
    if [ ! -f "$DEPLOYMENT_FILE" ]; then
        echo -e "${RED}✗ Deployment file not found: $DEPLOYMENT_FILE${NC}"
        exit 1
    fi
    
    # Create backup
    cp "$DEPLOYMENT_FILE" "$DEPLOYMENT_FILE.bak"
    
    # Update image reference
    sed -i "s|YOUR_DOCKER_HUB_USERNAME|${DOCKER_USERNAME}|g" "$DEPLOYMENT_FILE"
    
    echo -e "${GREEN}✓ Deployment YAML updated${NC}"
}

# Deploy resources in order
deploy() {
    echo ""
    echo -e "${YELLOW}========================================${NC}"
    echo -e "${YELLOW}Starting Kubernetes Deployment${NC}"
    echo -e "${YELLOW}========================================${NC}"
    echo ""
    
    # Step 1: Namespace
    echo -e "${BLUE}[1/11] Creating namespace...${NC}"
    kubectl apply -f kubernetes/01-namespace.yaml
    sleep 2
    echo -e "${GREEN}✓ Namespace created${NC}"
    echo ""
    
    # Step 2: ConfigMap
    echo -e "${BLUE}[2/11] Creating ConfigMap...${NC}"
    kubectl apply -f kubernetes/02-configmap.yaml
    sleep 1
    echo -e "${GREEN}✓ ConfigMap created${NC}"
    echo ""
    
    # Step 3: Secrets
    echo -e "${BLUE}[3/11] Creating Secrets...${NC}"
    kubectl apply -f kubernetes/03-secret.yaml
    sleep 1
    echo -e "${GREEN}✓ Secrets created${NC}"
    echo ""
    
    # Step 4: Storage
    echo -e "${BLUE}[4/11] Setting up storage...${NC}"
    kubectl apply -f kubernetes/04-storage.yaml
    kubectl apply -f kubernetes/05-pvc.yaml
    sleep 2
    
    echo -e "${BLUE}   Waiting for PVC to be bound...${NC}"
    kubectl wait --for=jsonpath='{.status.phase}'=Bound \
      pvc/postgres-pvc -n ${NAMESPACE} --timeout=120s 2>/dev/null || true
    
    echo -e "${GREEN}✓ Storage configured${NC}"
    echo ""
    
    # Step 5: Database Service
    echo -e "${BLUE}[5/11] Creating database service...${NC}"
    kubectl apply -f kubernetes/06-database-service.yaml
    sleep 1
    echo -e "${GREEN}✓ Database service created${NC}"
    echo ""
    
    # Step 6: Database Deployment
    echo -e "${BLUE}[6/11] Deploying database...${NC}"
    kubectl apply -f kubernetes/07-database-deployment.yaml
    
    echo -e "${BLUE}   Waiting for database pod to be ready...${NC}"
    kubectl wait --for=condition=ready pod -l app=postgres \
      -n ${NAMESPACE} --timeout=300s 2>/dev/null || true
    
    sleep 5
    echo -e "${GREEN}✓ Database deployed${NC}"
    echo ""
    
    # Step 7: API Service
    echo -e "${BLUE}[7/11] Creating API service...${NC}"
    kubectl apply -f kubernetes/08-api-service.yaml
    sleep 1
    echo -e "${GREEN}✓ API service created${NC}"
    echo ""
    
    # Step 8: API Deployment
    echo -e "${BLUE}[8/11] Deploying API service (4 replicas)...${NC}"
    kubectl apply -f kubernetes/09-api-deployment.yaml
    
    echo -e "${BLUE}   Waiting for API deployment to be ready...${NC}"
    kubectl wait --for=condition=available --timeout=300s \
      deployment/employee-api -n ${NAMESPACE} 2>/dev/null || true
    
    sleep 5
    echo -e "${GREEN}✓ API service deployed${NC}"
    echo ""
    
    # Step 9: HPA
    echo -e "${BLUE}[9/11] Setting up Horizontal Pod Autoscaler...${NC}"
    kubectl apply -f kubernetes/10-hpa.yaml
    sleep 1
    echo -e "${GREEN}✓ HPA configured${NC}"
    echo ""

    # BackendConfig for GKE Ingress health checks
    echo -e "${BLUE}Applying BackendConfig for Ingress health checks...${NC}"
    kubectl apply -f kubernetes/12-backendconfig.yaml
    sleep 1
    echo -e "${GREEN}✓ BackendConfig configured${NC}"
    echo ""
    
    # Step 10: Ingress
    echo -e "${BLUE}[10/11] Creating Ingress...${NC}"
    kubectl apply -f kubernetes/11-ingress.yaml
    sleep 2
    echo -e "${GREEN}✓ Ingress created${NC}"
    echo ""
    
    # Step 11: Verification
    echo -e "${BLUE}[11/11] Verifying deployment...${NC}"
    echo ""
}

# Display deployment status
show_status() {
    echo -e "${YELLOW}Namespace:${NC}"
    kubectl get namespace ${NAMESPACE}
    echo ""
    
    echo -e "${YELLOW}Pods:${NC}"
    kubectl get pods -n ${NAMESPACE}
    echo ""
    
    echo -e "${YELLOW}Services:${NC}"
    kubectl get svc -n ${NAMESPACE}
    echo ""
    
    echo -e "${YELLOW}PVC:${NC}"
    kubectl get pvc -n ${NAMESPACE}
    echo ""
    
    echo -e "${YELLOW}Ingress:${NC}"
    kubectl get ingress -n ${NAMESPACE}
    echo ""
    
    echo -e "${YELLOW}HPA:${NC}"
    kubectl get hpa -n ${NAMESPACE}
    echo ""
}

# Display next steps
show_next_steps() {
    echo -e "${GREEN}========================================${NC}"
    echo -e "${GREEN}✓ Deployment Complete!${NC}"
    echo -e "${GREEN}========================================${NC}"
    echo ""
    
    echo -e "${BLUE}Next Steps:${NC}"
    echo ""
    
    echo "1. Add to /etc/hosts (macOS/Linux):"
    echo "   sudo bash -c 'echo \"127.0.0.1 employee-api.local\" >> /etc/hosts'"
    echo ""
    
    echo "2. Port forward for local testing:"
    echo "   kubectl port-forward -n ${NAMESPACE} svc/employee-api-service 8080:80"
    echo ""
    
    echo "3. Test API endpoints:"
    echo "   curl http://localhost:8080/health"
    echo "   curl http://localhost:8080/api/employees"
    echo "   curl http://localhost:8080/api/stats"
    echo ""
    
    echo "4. Watch HPA scaling:"
    echo "   kubectl get hpa -n ${NAMESPACE} -w"
    echo ""
    
    echo "5. View logs:"
    echo "   kubectl logs -f -n ${NAMESPACE} deployment/employee-api"
    echo "   kubectl logs -f -n ${NAMESPACE} deployment/postgres"
    echo ""
    
    echo "6. Test self-healing (delete a pod):"
    echo "   kubectl delete pod -n ${NAMESPACE} <pod-name>"
    echo ""
    
    echo "7. Clean up when done:"
    echo "   kubectl delete namespace ${NAMESPACE}"
    echo ""
}

# Main execution
main() {
    parse_arguments
    verify_prerequisites
    create_structure
    update_deployment_yaml
    deploy
    show_status
    show_next_steps
}

# Error handler
trap 'echo -e "${RED}✗ Deployment failed${NC}"; exit 1' ERR

# Run main function
main
