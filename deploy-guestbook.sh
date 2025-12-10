#!/bin/bash

# Guestbook Application Deployment Script
# This script deploys the guestbook application to a specified namespace

set -e  # Exit on error

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

# Script directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Function to print colored messages
print_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Function to check if namespace exists
namespace_exists() {
    kubectl get namespace "$1" &>/dev/null
}

# Function to create namespace if it doesn't exist
create_namespace() {
    local namespace=$1
    if namespace_exists "$namespace"; then
        print_info "Namespace '$namespace' already exists"
    else
        print_info "Creating namespace '$namespace'..."
        kubectl create namespace "$namespace"
        print_info "Namespace '$namespace' created successfully"
    fi
}

# Function to deploy guestbook application
deploy_guestbook() {
    local namespace=$1
    
    print_info "Starting deployment to namespace: $namespace"
    echo ""
    
    # Create namespace if it doesn't exist
    create_namespace "$namespace"
    echo ""
    
    # Deploy Redis Leader Deployment
    print_info "Deploying Redis Leader Deployment..."
    kubectl apply -f "$SCRIPT_DIR/redis-leader-deployment.yaml" -n "$namespace"
    print_info "Waiting for Redis Leader Deployment to be ready..."
    kubectl rollout status deployment/redis-leader -n "$namespace" --timeout=120s || true
    
    # Deploy Redis Leader Service
    print_info "Deploying Redis Leader Service..."
    kubectl apply -f "$SCRIPT_DIR/redis-leader-service.yaml" -n "$namespace"
    echo ""
    
    # Deploy Redis Follower Deployment
    print_info "Deploying Redis Follower Deployment..."
    kubectl apply -f "$SCRIPT_DIR/redis-follower-deployment.yaml" -n "$namespace"
    print_info "Waiting for Redis Follower Deployment to be ready..."
    kubectl rollout status deployment/redis-follower -n "$namespace" --timeout=120s || true
    
    # Deploy Redis Follower Service
    print_info "Deploying Redis Follower Service..."
    kubectl apply -f "$SCRIPT_DIR/redis-follower-service.yaml" -n "$namespace"
    echo ""
    
    # Deploy Frontend Deployment
    print_info "Deploying Frontend Deployment..."
    kubectl apply -f "$SCRIPT_DIR/frontend-deployment.yaml" -n "$namespace"
    print_info "Waiting for Frontend Deployment to be ready..."
    kubectl rollout status deployment/frontend -n "$namespace" --timeout=120s || true
    
    # Deploy Frontend Service
    print_info "Deploying Frontend Service..."
    kubectl apply -f "$SCRIPT_DIR/frontend-service.yaml" -n "$namespace"
    echo ""
    
    print_info "Deployment completed successfully!"
    echo ""
    
    print_info "Current status:"
    kubectl get pods -n "$namespace"
    echo ""
    kubectl get services -n "$namespace"
    echo ""
    
    print_info "To access the frontend, use port-forward:"
    echo "  kubectl port-forward svc/frontend 8080:80 -n $namespace"
    echo ""
    print_info "Then open http://localhost:8080 in your browser"
}

# Function to clean up guestbook application
cleanup_guestbook() {
    local namespace=$1
    
    if ! namespace_exists "$namespace"; then
        print_warning "Namespace '$namespace' does not exist. Nothing to clean up."
        return
    fi
    
    print_warning "Cleaning up guestbook application in namespace: $namespace"
    echo ""
    
    # Delete frontend deployment and service
    print_info "Deleting frontend deployment and service..."
    kubectl delete deployment frontend -n "$namespace" --ignore-not-found=true
    kubectl delete service frontend -n "$namespace" --ignore-not-found=true
    echo ""
    
    # Delete Redis deployments and services
    print_info "Deleting Redis deployments and services..."
    kubectl delete deployment -l app=redis -n "$namespace" --ignore-not-found=true
    kubectl delete service -l app=redis -n "$namespace" --ignore-not-found=true
    echo ""
    
    print_info "Cleanup completed!"
    echo ""
    
    # Ask if user wants to delete the namespace
    read -p "Do you want to delete the namespace '$namespace'? (y/N): " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        print_info "Deleting namespace '$namespace'..."
        kubectl delete namespace "$namespace"
        print_info "Namespace '$namespace' deleted successfully"
    else
        print_info "Namespace '$namespace' kept intact"
    fi
}

# Function to show usage
show_usage() {
    echo "Usage: $0 <command> <namespace>"
    echo ""
    echo "Commands:"
    echo "  deploy    Deploy the guestbook application to the specified namespace"
    echo "  cleanup   Clean up the guestbook application from the specified namespace"
    echo ""
    echo "Examples:"
    echo "  $0 deploy guestbook-dev"
    echo "  $0 cleanup guestbook-dev"
    echo ""
}

# Main script logic
if [ $# -lt 2 ]; then
    print_error "Insufficient arguments"
    echo ""
    show_usage
    exit 1
fi

COMMAND=$1
NAMESPACE=$2

# Validate command
if [ "$COMMAND" != "deploy" ] && [ "$COMMAND" != "cleanup" ]; then
    print_error "Invalid command: $COMMAND"
    echo ""
    show_usage
    exit 1
fi

# Check if kubectl is available
if ! command -v kubectl &> /dev/null; then
    print_error "kubectl is not installed or not in PATH"
    exit 1
fi

# Execute command
case "$COMMAND" in
    deploy)
        deploy_guestbook "$NAMESPACE"
        ;;
    cleanup)
        cleanup_guestbook "$NAMESPACE"
        ;;
esac

