#!/bin/bash

# Build all services
echo "Building all microservices..."

# Build images
docker build -t invyhive/auth-service:latest -f auth-service/Dockerfile .
docker build -t invyhive/user-service:latest -f user-service/Dockerfile .
docker build -t invyhive/api-gateway:latest -f api-gateway/Dockerfile .

echo "Build completed successfully!"
