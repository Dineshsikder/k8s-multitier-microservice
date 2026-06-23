#!/bin/bash
# Quick cleanup script to remove all resources

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

NAMESPACE="employee-app"

echo -e "${YELLOW}========================================${NC}"
echo -e "${YELLOW}Cleaning up Employee App${NC}"
echo -e "${YELLOW}========================================${NC}"
echo ""

# Confirm deletion
read -p "Are you sure you want to delete namespace '$NAMESPACE'? (yes/no): " confirm

if [ "$confirm" != "yes" ]; then
    echo "Cleanup cancelled."
    exit 0
fi

echo ""
echo -e "${YELLOW}Deleting namespace: ${NAMESPACE}${NC}"
kubectl delete namespace ${NAMESPACE} --wait=true

echo ""
echo -e "${YELLOW}Verifying cleanup...${NC}"
sleep 5

if kubectl get namespace ${NAMESPACE} > /dev/null 2>&1; then
    echo -e "${RED}✗ Namespace still exists${NC}"
    exit 1
else
    echo -e "${GREEN}✓ Namespace deleted successfully${NC}"
fi

echo ""
echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}✓ Cleanup Complete!${NC}"
echo -e "${GREEN}========================================${NC}"
echo ""
echo "All resources in the '${NAMESPACE}' namespace have been deleted."
echo ""
