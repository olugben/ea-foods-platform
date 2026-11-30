# EA Foods – DevOps Engineer Take-Home Assignment

## Overview

Infrastructure and deployment setup for two services:

- `orders-api`: Django REST API backed by MySQL.
- `notify-svc`: Node.js notification service.

**Deployment platform:** AWS EKS, Amazon RDS, Amazon ECR, Terraform and GitHub Actions.

## Architecture

```mermaid
flowchart TB
    USER["Users / Internet"]
    DEV["Developer"]
    GH["GitHub Repository"]
    CI["GitHub Actions<br/>Tests, builds and Terraform plan"]
    ECR["Amazon ECR<br/>Container Images"]

    subgraph AWS["AWS Cloud"]
        subgraph VPC["VPC - Two Availability Zones"]
            subgraph PUBLIC["Public Subnets"]
                ALB["Application Load Balancer<br/>HTTPS with ACM"]
                NAT["NAT Gateway"]
            end

            subgraph PRIVATE["Private Application Subnets"]
                EKS["Amazon EKS<br/>Managed Node Group"]
                ING["Kubernetes Ingress"]
                ORD["orders-api<br/>Django Deployment"]
                NOTIFY["notify-svc<br/>Node.js Deployment"]
            end

            subgraph DATABASE["Private Database Subnets"]
                RDS["Amazon RDS<br/>MySQL"]
            end
        end

        SM["AWS Secrets Manager<br/>Database Credentials"]
    end

    DEV --> GH
    GH --> CI
    CI --> ECR
    CI --> EKS
    USER --> ALB
    ALB --> ING
    ING -->|"/orders"| ORD
    ING -->|"/notify"| NOTIFY
    ORD --> RDS
    ORD --> SM
    EKS --> NAT
    ECR --> EKS
```

## 1. Containers

- Multi-stage Dockerfiles for both services.
- Non-root container users.
- Small runtime images.
- Docker Compose runs both services and MySQL locally.
- Application health endpoints are implemented.

**Local execution:**

```bash
docker compose up --build
```

**Test:**

```bash
curl http://localhost:8000/health
curl http://localhost:8000/orders
curl http://localhost:3000/health
curl http://localhost:3000/notify
```

**Stop:**

```bash
docker compose down
```

## 2. Infrastructure as Code – AWS

Terraform uses reusable modules and separate environment configurations.

**Network**

- VPC across two Availability Zones.
- Public, private application and private database subnets.
- Internet Gateway and NAT Gateway.
- Kubernetes subnet tagging.

**Compute**

- Amazon EKS cluster.
- Managed worker node group in private subnets.
- Kubernetes Deployments and ClusterIP Services for both applications.
- Ingress configuration for `/orders` and `/notify`.

**Database**

- Amazon RDS MySQL.
- Private database subnets.
- Storage encryption.
- Seven-day automated backup retention.
- Database credentials managed through AWS Secrets Manager.

**Security**

- IAM roles for EKS and worker nodes.
- Security groups restricting application and database access.
- Restricted EKS public API access.
- Non-root application containers.

**Environment configuration**

Staging and production use the same Terraform module structure with separate environment configurations.

**Validation:**

```bash
terraform fmt -recursive
terraform init
terraform validate
terraform plan
```

Terraform validation and planning are completed. AWS resource deployment remains pending.

## 3. CI/CD

GitHub Actions workflows:

| Trigger | Action |
|---|---|
| Pull request | Application tests, Docker builds and Terraform validation |
| Merge to main | Build and push application images to ECR; deploy to staging |
| Manual production deployment | Approval-controlled production deployment |

**Image versioning**

- Images use Git commit SHA tags.
- Immutable tags support release identification and rollback.

**Deployment prerequisites**

- GitHub authentication and IAM permissions for AWS.
- ECR and EKS permissions for the deployment role.
- GitHub production environment reviewers.
- EKS cluster access for GitHub Actions.
- Production image repository and promotion configuration.



These prerequisites must be configured before executing the deployment workflows.

## 4. Monitoring and Reliability

- Application health and readiness endpoints.
- Kubernetes liveness and readiness probes.
- RDS automated backups with seven-day retention.
- Database point-in-time recovery procedure.
- Application rollback procedure using previous image versions.

See `RUNBOOK.md` for operational and recovery procedures.

## Design Decisions and Trade-offs

- EKS selected instead of ECS for Kubernetes orchestration and portability.
- RDS selected instead of self-managed MySQL on Kubernetes.
- One NAT Gateway is used in staging to reduce cost, with reduced availability as a trade-off.
- Seven-day RDS backup retention provides a recovery window while controlling storage costs.
- Immutable image tags support traceability and rollback.

## Estimated AWS Cost

Indicative staging estimate: **USD 220–280 per month**.

The estimate covers EKS, worker nodes, NAT Gateway, ALB, RDS and supporting services. Actual costs depend on usage, storage, data transfer and AWS regional pricing.

## With More Time
- Remote storage for terraform
- Test staging and production deployments in AWS.
- Add security scanning and automated integration tests.
- Improve production high availability and disaster recovery.
