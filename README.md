# InvyHive Microservices

A complete Spring Boot microservices architecture with Kubernetes support, featuring JWT authentication, PostgreSQL databases, and API Gateway routing.

## 🏗️ Architecture

```
┌──────────────────┐
│   API Gateway    │ :8080
│  (Port 8080)     │
└────────┬─────────┘
         │
    ┌────┴────┐
    │         │
    ▼         ▼
┌────────┐  ┌──────────┐
│  Auth  │  │   User   │
│Service │  │ Service  │
│ :8081  │  │  :8082   │
└───┬────┘  └────┬─────┘
    │            │
    ▼            ▼
┌──────────┐  ┌──────────┐
│  MySQL   │  │  MySQL   │
│ authdb   │  │ userdb   │
└──────────┘  └──────────┘
```

## 📦 Services

### 1. **API Gateway** (Port 8080)
- Spring Cloud Gateway for routing
- JWT token validation
- Request filtering and authentication
- CORS configuration

### 2. **Auth Service** (Port 8081)
- User registration and login
- JWT token generation
- Password encryption with BCrypt
- MySQL database (authdb)

### 3. **User Service** (Port 8082)
- User management (CRUD operations)
- JWT-protected endpoints
- MySQL database (userdb)

## 🚀 Quick Start

### Prerequisites
- Java 17+
- Maven 3.8+
- Docker & Docker Compose
- Kubernetes cluster (for K8s deployment)
- kubectl CLI (for K8s deployment)

### Local Development with Docker Compose

1. **Clone the repository**
```bash
git clone <repository-url>
cd invy-hive
```

2. **Build and run with Docker Compose**
```bash
docker-compose up --build
```

This will start:
- MySQL databases (ports 3306, 3307)
- Auth Service (port 8081)
- User Service (port 8082)
- API Gateway (port 8080)

### Building Services Individually

```bash
# Build all modules
mvn clean install

# Build specific service
cd auth-service
mvn clean package
```

## 🔐 API Endpoints

### Auth Service (via Gateway: http://localhost:8080)

**Register a new user**
```bash
curl -X POST http://localhost:8080/api/auth/register \
  -H "Content-Type: application/json" \
  -d '{
    "username": "john",
    "email": "john@example.com",
    "password": "password123"
  }'
```

**Login**
```bash
curl -X POST http://localhost:8080/api/auth/login \
  -H "Content-Type: application/json" \
  -d '{
    "username": "john",
    "password": "password123"
  }'
```

Response:
```json
{
  "token": "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...",
  "type": "Bearer",
  "username": "john",
  "email": "john@example.com"
}
```

### User Service (via Gateway: http://localhost:8080)

**Get all users** (requires authentication)
```bash
curl -X GET http://localhost:8080/api/users \
  -H "Authorization: Bearer YOUR_JWT_TOKEN"
```

**Get user by ID**
```bash
curl -X GET http://localhost:8080/api/users/1 \
  -H "Authorization: Bearer YOUR_JWT_TOKEN"
```

**Get user by username**
```bash
curl -X GET http://localhost:8080/api/users/username/john \
  -H "Authorization: Bearer YOUR_JWT_TOKEN"
```

**Delete user**
```bash
curl -X DELETE http://localhost:8080/api/users/1 \
  -H "Authorization: Bearer YOUR_JWT_TOKEN"
```

## ☸️ Kubernetes Deployment

### 1. Build Docker Images

```bash
chmod +x build-images.sh
./build-images.sh
```

### 2. Deploy to Kubernetes

```bash
# Create namespace, configmaps, and secrets
kubectl apply -f kubernetes/configmaps.yaml

# Deploy MySQL databases
kubectl apply -f kubernetes/mysql-auth-deployment.yaml
kubectl apply -f kubernetes/mysql-user-deployment.yaml

# Wait for databases to be ready
kubectl wait --for=condition=ready pod -l app=mysql-auth -n invyhive --timeout=120s
kubectl wait --for=condition=ready pod -l app=mysql-user -n invyhive --timeout=120s

# Deploy microservices
kubectl apply -f kubernetes/auth-service-deployment.yaml
kubectl apply -f kubernetes/user-service-deployment.yaml
kubectl apply -f kubernetes/api-gateway-deployment.yaml
```

### 3. Check Deployment Status

```bash
# Check all pods
kubectl get pods -n invyhive

# Check services
kubectl get svc -n invyhive

# Get API Gateway external IP
kubectl get svc api-gateway -n invyhive
```

### 4. Access the API Gateway

```bash
# Get the external IP/LoadBalancer
export GATEWAY_URL=$(kubectl get svc api-gateway -n invyhive -o jsonpath='{.status.loadBalancer.ingress[0].ip}')

# If using Minikube
minikube service api-gateway -n invyhive --url
```

### 5. Cleanup

```bash
kubectl delete namespace invyhive
```

## 🔧 Configuration

### Environment Variables

**Auth Service:**
- `DB_HOST`: MySQL host (default: localhost)
- `DB_PORT`: MySQL port (default: 3306)
- `DB_NAME`: Database name (default: authdb)
- `DB_USERNAME`: Database username (default: root)
- `DB_PASSWORD`: Database password (default: root)
- `JWT_SECRET`: Secret key for JWT signing
- `JWT_EXPIRATION`: Token expiration time in ms (default: 86400000 - 24 hours)

**User Service:**
- `DB_HOST`: MySQL host
- `DB_PORT`: MySQL port (default: 3306)
- `DB_NAME`: Database name (default: userdb)
- `DB_USERNAME`: Database username (default: root)
- `DB_PASSWORD`: Database password (default: root)
- `JWT_SECRET`: Secret key for JWT validation
- `AUTH_SERVICE_URL`: Auth service URL

**API Gateway:**
- `JWT_SECRET`: Secret key for JWT validation
- `AUTH_SERVICE_URL`: Auth service URL
- `USER_SERVICE_URL`: User service URL

## 🛠️ Development

### Project Structure

```
invy-hive/
├── pom.xml (parent)
├── common/                    # Shared DTOs and utilities
│   └── src/main/java/com/invyhive/common/dto/
├── auth-service/              # Authentication service
│   ├── Dockerfile
│   └── src/main/java/com/invyhive/authservice/
│       ├── entity/            # User entity
│       ├── repository/        # JPA repositories
│       ├── security/          # JWT utilities, security config
│       ├── service/           # Business logic
│       └── controller/        # REST endpoints
├── user-service/              # User management service
│   ├── Dockerfile
│   └── src/main/java/com/invyhive/userservice/
├── api-gateway/               # API Gateway
│   ├── Dockerfile
│   └── src/main/java/com/invyhive/gateway/
│       ├── config/            # Gateway routes
│       ├── filter/            # Authentication filter
│       └── security/          # JWT utilities
├── kubernetes/                # K8s deployment files
│   ├── configmaps.yaml
│   ├── auth-service-deployment.yaml
│   ├── user-service-deployment.yaml
│   ├── api-gateway-deployment.yaml
│   ├── mysql-auth-deployment.yaml
│   └── mysql-user-deployment.yaml
└── docker-compose.yml         # Local development setup
```

### Running Services Locally (without Docker)

1. **Start MySQL databases**
```bash
docker run -d -p 3306:3306 -e MYSQL_DATABASE=authdb -e MYSQL_ROOT_PASSWORD=root mysql:8.0
docker run -d -p 3307:3306 -e MYSQL_DATABASE=userdb -e MYSQL_ROOT_PASSWORD=root mysql:8.0
```

2. **Start Auth Service**
```bash
cd auth-service
mvn spring-boot:run
```

3. **Start User Service**
```bash
cd user-service
mvn spring-boot:run
```

4. **Start API Gateway**
```bash
cd api-gateway
mvn spring-boot:run
```

## 🔒 Security Features

- **JWT Authentication**: Stateless token-based authentication
- **BCrypt Password Encoding**: Secure password hashing
- **Role-Based Access Control**: User roles stored in database
- **API Gateway Authentication Filter**: Centralized authentication
- **Stateless Sessions**: No server-side session storage

## 📊 Database Schema

### Auth Service - Users Table
```sql
CREATE TABLE users (
    id BIGSERIAL PRIMARY KEY,
    username VARCHAR(50) UNIQUE NOT NULL,
    email VARCHAR(100) UNIQUE NOT NULL,
    password VARCHAR(255) NOT NULL,
    enabled BOOLEAN DEFAULT true,
    created_at TIMESTAMP,
    updated_at TIMESTAMP
);

CREATE TABLE user_roles (
    user_id BIGINT REFERENCES users(id),
    role VARCHAR(50)
);
```

## 🧪 Testing

### Health Checks

```bash
# Auth Service
curl http://localhost:8081/api/auth/health

# User Service
curl http://localhost:8082/api/users/health

# Via Gateway
curl http://localhost:8080/api/auth/health
```

## 📝 License

This project is licensed under the MIT License.

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch
3. Commit your changes
4. Push to the branch
5. Create a Pull Request

## 📧 Support

For issues and questions, please open an issue in the repository.
