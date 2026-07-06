# DOCKER.md — eb-tomcat-snakes

## Overview

Java EE web application (Servlet/JSP) running on Apache Tomcat 9. Manages a movies database backed by PostgreSQL.

## Prerequisites

- Docker installed
- (Optional) A running PostgreSQL instance for full functionality

## Build

From the root of the extracted source directory:

```bash
docker build -t eb-tomcat-snakes .
```

## Run

### Without a database (application starts, DB features return "Connection Failed")

```bash
docker run -p 8080:8080 eb-tomcat-snakes
```

### With a PostgreSQL database

```bash
docker run -p 8080:8080 \
  -e RDS_HOSTNAME=<db-host> \
  -e RDS_PORT=5432 \
  -e RDS_DB_NAME=<db-name> \
  -e RDS_USERNAME=<db-user> \
  -e RDS_PASSWORD=<db-password> \
  eb-tomcat-snakes
```

Open [http://localhost:8080](http://localhost:8080) in a browser.

## Environment Variables

| Variable       | Required | Description                        |
|----------------|----------|------------------------------------|
| `RDS_HOSTNAME` | Yes      | PostgreSQL database hostname       |
| `RDS_PORT`     | No       | PostgreSQL port (default: 5432)    |
| `RDS_DB_NAME`  | Yes      | PostgreSQL database name           |
| `RDS_USERNAME` | Yes      | PostgreSQL database username       |
| `RDS_PASSWORD` | Yes      | PostgreSQL database password       |

> **Security:** For production deployments, inject `RDS_PASSWORD` and other credentials using:
> - **ECS:** [AWS Secrets Manager integration](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/secrets-envvar-secrets-manager.html)
> - **EKS:** [Secrets Manager or KMS encryption](https://docs.aws.amazon.com/eks/latest/userguide/security-k8s.html)

## Application Endpoints

| Path      | Description                        |
|-----------|------------------------------------|
| `/`       | Home page                          |
| `/movies` | Browse movies list                 |
| `/add`    | Add a new movie                    |
| `/search` | Search movies (health check path)  |

## Notes

- The application uses a multi-stage Docker build: stage 1 compiles the Java source and packages the WAR using Maven; stage 2 is the Tomcat runtime.
- The database seed file (`database-seed.json`) is included in the image at `/tmp/database-seed.json`. On first connection, if the `Movies` table does not exist, it will be created and seeded automatically.
- The application runs as a non-root `appuser` for security.
- Tomcat 9 is downloaded dynamically at build time from the Apache CDN (latest 9.x release).
