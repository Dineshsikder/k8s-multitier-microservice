apiVersion: v1
kind: ConfigMap
metadata:
  name: deployment-script
  namespace: employee-app
data:
  deploy.sh: |
    #!/bin/bash
    set -e

    echo "=== Deploying Employee App to Kubernetes ==="
    echo ""

    echo "1. Creating namespace..."
    kubectl apply -f 01-namespace.yaml

    echo "2. Creating ConfigMap..."
    kubectl apply -f 02-configmap.yaml

    echo "3. Creating Secrets..."
    kubectl apply -f 03-secret.yaml

    echo "4. Setting up Storage..."
    kubectl apply -f 04-storage.yaml
    kubectl apply -f 05-pvc.yaml

    echo "5. Deploying Database..."
    kubectl apply -f 06-database-service.yaml
    kubectl apply -f 07-database-deployment.yaml

    echo "6. Waiting for database to be ready..."
    kubectl wait --for=condition=ready pod -l app=postgres -n employee-app --timeout=300s

    echo "7. Deploying API Service..."
    kubectl apply -f 08-api-service.yaml
    kubectl apply -f 09-api-deployment.yaml

    echo "8. Waiting for API to be ready..."
    kubectl wait --for=condition=available --timeout=300s deployment/employee-api -n employee-app

    echo "9. Setting up Autoscaling..."
    kubectl apply -f 10-hpa.yaml

    echo "9.1 Configuring BackendConfig for Ingress health checks..."
    kubectl apply -f 12-backendconfig.yaml

    echo "10. Setting up Ingress..."
    kubectl apply -f 11-ingress.yaml

    echo ""
    echo "=== Deployment Complete ==="
    echo ""
    echo "Checking deployment status..."
    kubectl get all -n employee-app
    echo ""
    echo "To access the API, port-forward:"
    echo "kubectl port-forward -n employee-app svc/employee-api-service 8080:80"
    echo ""
    echo "Then access: http://localhost:8080/api/employees"
