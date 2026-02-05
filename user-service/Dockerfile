FROM eclipse-temurin:17-jdk-alpine as builder
WORKDIR /app

# Copy parent pom and common module
COPY pom.xml .
COPY common common/

# Copy user-service
COPY user-service user-service/

# Build the application
RUN apk add --no-cache maven
RUN mvn clean install -DskipTests

FROM eclipse-temurin:17-jre-alpine
WORKDIR /app

# Copy the jar from builder
COPY --from=builder /app/user-service/target/user-service-1.0.0.jar app.jar

EXPOSE 8082

ENTRYPOINT ["java", "-jar", "app.jar"]
