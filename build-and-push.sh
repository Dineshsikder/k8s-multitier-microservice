#!/bin/bash
# Docker build and push script

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Default values
DOCKER_USERNAME="${1:-}"
VERSION="${2:-1.0.0}"
REGISTRY="docker.io"

# Validate input
if [ -z "$DOCKER_USERNAME" ]; then
    echo -e "${RED}Error: Docker Hub username is required${NC}"
    echo "Usage: $0 <docker-username> [version]"
    echo "Example: $0 myusername 1.0.0"
    exit 1
fi

echo -e "${YELLOW}========================================${NC}"
echo -e "${YELLOW}Docker Build & Push Script${NC}"
echo -e "${YELLOW}========================================${NC}"
echo ""
echo "Registry: $REGISTRY"
echo "Username: $DOCKER_USERNAME"
echo "Version: $VERSION"
echo ""

# Verify Docker is running
echo -e "${YELLOW}[1/5] Checking Docker daemon...${NC}"
if ! docker ps > /dev/null 2>&1; then
    echo -e "${RED}Error: Docker daemon is not running${NC}"
    exit 1
fi
echo -e "${GREEN}✓ Docker daemon is running${NC}"
echo ""

# Build API image
echo -e "${YELLOW}[2/5] Building API service image...${NC}"
cd api-service
docker build \
    --progress=plain \
    -t ${DOCKER_USERNAME}/employee-api:${VERSION} \
    -t ${DOCKER_USERNAME}/employee-api:latest \
    .

if [ $? -eq 0 ]; then
    echo -e "${GREEN}✓ API service image built successfully${NC}"
else
    echo -e "${RED}✗ Failed to build API service image${NC}"
    exit 1
fi
cd ..
echo ""

# Build Database image
echo -e "${YELLOW}[3/5] Building database image...${NC}"
cd database
docker build \
    --progress=plain \
    -t ${DOCKER_USERNAME}/employee-db:${VERSION} \
    -t ${DOCKER_USERNAME}/employee-db:latest \
    .

if [ $? -eq 0 ]; then
    echo -e "${GREEN}✓ Database image built successfully${NC}"
else
    echo -e "${RED}✗ Failed to build database image${NC}"
    exit 1
fi
cd ..
echo ""

# List built images
echo -e "${YELLOW}[4/5] Built images:${NC}"
docker images | grep ${DOCKER_USERNAME}/employee-
echo ""

# Prompt for Docker Hub login and push
echo -e "${YELLOW}[5/5] Pushing images to Docker Hub...${NC}"
read -p "Do you want to push images to Docker Hub? (y/n) " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    echo "Logging in to Docker Hub..."
    docker login
    
    echo ""
    echo -e "${YELLOW}Pushing API image...${NC}"
    docker push ${DOCKER_USERNAME}/employee-api:${VERSION}
    docker push ${DOCKER_USERNAME}/employee-api:latest
    echo -e "${GREEN}✓ API image pushed${NC}"
    echo ""
    
    echo -e "${YELLOW}Pushing Database image...${NC}"
    docker push ${DOCKER_USERNAME}/employee-db:${VERSION}
    docker push ${DOCKER_USERNAME}/employee-db:latest
    echo -e "${GREEN}✓ Database image pushed${NC}"
    echo ""
else
    echo -e "${YELLOW}Skipped pushing to Docker Hub${NC}"
fi

echo ""
echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}Build & Push Complete!${NC}"
echo -e "${GREEN}========================================${NC}"
echo ""
echo "Next steps:"
echo "1. Update kubernetes/09-api-deployment.yaml"
echo "   - Replace YOUR_DOCKER_HUB_USERNAME with: ${DOCKER_USERNAME}"
echo ""
echo "2. Deploy to Kubernetes:"
echo "   cd kubernetes && kubectl apply -f 01-namespace.yaml && ..."
echo ""
echo "Docker Hub URLs:"
echo "  API:      ${REGISTRY}/${DOCKER_USERNAME}/employee-api:${VERSION}"
echo "  Database: ${REGISTRY}/${DOCKER_USERNAME}/employee-db:${VERSION}"
echo ""
