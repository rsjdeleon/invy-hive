#!/bin/bash

# Deploy all Kubernetes resources

echo "Deploying InvyHive Microservices to Kubernetes..."

# Create namespace and configmaps
echo "Creating namespace and configurations..."
kubectl apply -f kubernetes/configmaps.yaml

# Deploy MySQL databases
echo "Deploying MySQL databases..."
kubectl apply -f kubernetes/mysql-auth-deployment.yaml
kubectl apply -f kubernetes/mysql-user-deployment.yaml

# Wait for MySQL to be ready
echo "Waiting for MySQL databases to be ready..."
kubectl wait --for=condition=ready pod -l app=mysql-auth -n invyhive --timeout=120s
kubectl wait --for=condition=ready pod -l app=mysql-user -n invyhive --timeout=120s

# Deploy microservices
echo "Deploying microservices..."
kubectl apply -f kubernetes/auth-service-deployment.yaml
kubectl apply -f kubernetes/user-service-deployment.yaml
kubectl apply -f kubernetes/api-gateway-deployment.yaml

# Wait for services to be ready
echo "Waiting for services to be ready..."
kubectl wait --for=condition=ready pod -l app=auth-service -n invyhive --timeout=120s
kubectl wait --for=condition=ready pod -l app=user-service -n invyhive --timeout=120s
kubectl wait --for=condition=ready pod -l app=api-gateway -n invyhive --timeout=120s

echo ""
echo "Deployment completed!"
echo ""
echo "Check status with:"
echo "  kubectl get pods -n invyhive"
echo "  kubectl get svc -n invyhive"
echo ""
echo "Access the API Gateway:"
echo "  kubectl get svc api-gateway -n invyhive"
