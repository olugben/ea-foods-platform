# EA Foods – DevOps Engineer Take-Home Assignment

## 1. Project Overview

This repository contains the containerisation, infrastructure-as-code and CI/CD foundation for two application services:

- **orders-api:** A Django REST API that exposes order endpoints and connects to MySQL.
- **notify-svc:** A Node.js service that exposes a notification endpoint and logs notification requests.

The platform is designed around AWS managed services and Kubernetes.

| Component | Technology |
|---|---|
| Orders API | Python, Django REST Framework, Gunicorn |
| Notification service | Node.js, Express, Pino |
| Database | Amazon RDS for MySQL |
| Containerisation | Docker, Docker Compose |
| Orchestration | Amazon EKS |
| Container registry | Amazon ECR |
| Infrastructure as Code | Terraform |
| Load balancing | AWS Load Balancer Controller and Application Load Balancer |
| Secrets management | AWS Secrets Manager |
| Monitoring | Amazon CloudWatch |
| CI/CD | GitHub Actions |

The implementation prioritises reusable infrastructure modules, environment separation, container security, private application and database networking, and traceable container image versions.

**Deployment status:** Terraform formatting, validation and planning have been performed. The AWS infrastructure has not been deployed as part of this submission. Consequently, live AWS connectivity, application deployment and production recovery have not been demonstrated.

---

## 2. Architecture

### Architecture diagram

```mermaid
flowchart TB
    USER[Users]
    DEV[Developer]
    GH[GitHub Repository]
    CI[GitHub Actions]
    ECR[Amazon ECR]

    subgraph AWS[AWS Cloud]
        subgraph VPC[VPC across two Availability Zones]
            subgraph PUBLIC[Public Subnets]
                ALB[Application Load Balancer]
                NAT[NAT Gateways]
            end

            subgraph PRIVATE[Private Application Subnets]
                EKS[Amazon EKS]
                LBC[AWS Load Balancer Controller]
                ING[Kubernetes Ingress]
                ORD[orders-api Deployment]
                NOTIFY[notify-svc Deployment]
            end

            subgraph DB[Private Database Subnets]
                RDS[Amazon RDS MySQL]
            end
        end

        SM[AWS Secrets Manager]
        CW[Amazon CloudWatch]
    end

    DEV --> GH
    GH --> CI
    CI --> ECR
    CI -. Deployment requires EKS access .-> EKS

    USER --> ALB
    ALB --> ING
    EKS --> LBC
    LBC -. Provisions and configures .-> ALB

    ING -->|orders path| ORD
    ING -->|notify path| NOTIFY

    ORD --> RDS
    SM -. Database credentials provisioned by RDS .-> ORD

    EKS --> CW
    ORD --> CW
    NOTIFY --> CW
    EKS --> NAT
    ECR -. Images pulled by workloads .-> EKS
```

### Request flow

1. A user sends a request to the application load balancer.
2. The AWS Load Balancer Controller manages the AWS load balancer based on the Kubernetes Ingress resource.
3. The Ingress routes requests to the appropriate Kubernetes Service.
4. The `orders-api` service handles order requests and communicates with RDS MySQL.
5. The `notify-svc` service handles notification requests and writes structured application logs.
6. Application and infrastructure logs are collected in CloudWatch.

The intended routes are:

| Path | Destination |
|---|---|
| `/orders` | Django orders API |
| `/notify` | Node.js notification service |

**Important deployment distinction:** Terraform provisions the VPC, EKS cluster, node group, RDS, ECR and supporting infrastructure. The AWS Load Balancer Controller is installed separately through the Terraform `addons` configuration. The Kubernetes Ingress is then responsible for requesting the application load balancer and its routing configuration.

The current infrastructure plan does not contain a provisioned ALB or ACM certificate. The ALB is expected to be created by the controller after the relevant Kubernetes resources are applied.

---

## 3. Repository Structure

```text
ea-foods-platform/
├── apps/
│   ├── orders-api/
│   │   ├── config/
│   │   ├── orders/
│   │   ├── Dockerfile
│   │   └── requirements.txt
│   │
│   └── notify-svc/
│       ├── src/
│       ├── tests/
│       ├── Dockerfile
│       └── package.json
│
├── infrastructure/
│   └── terraform/
│       ├── modules/
│       │   ├── network/
│       │   ├── security/
│       │   ├── database/
│       │   ├── ecr/
│       │   ├── eks/
│       │   ├── monitoring/
│       │   └── acm/
│       │
│       ├── environments/
│       │   ├── staging/
│       │   └── production/
│       │
│       └── addons/
│
├── kubernetes/
│   ├── ingress/
│   ├── namespace/
│   ├── orders-api/
│   └── notify-svc/
│
├── .github/
│   └── workflows/
│
├── docker-compose.yml
├── README.md
└── RUNBOOK.md
```

The Terraform modules contain reusable infrastructure definitions. The staging and production directories provide environment-specific configuration without duplicating the infrastructure code.

---

## 4. Containerisation

Both services have separate multi-stage Dockerfiles.

### orders-api

The Django service:

- Uses Python 3.12.
- Runs with Gunicorn.
- Connects to MySQL through environment-based configuration.
- Uses a non-root runtime user.
- Separates build dependencies from the final runtime image.
- Exposes port `8000`.

### notify-svc

The Node.js service:

- Uses Node.js 22 Alpine.
- Runs on Express.
- Uses Pino for structured logging.
- Uses a non-root runtime user.
- Installs production dependencies in the runtime image.
- Exposes port `3000`.

### Local development

Docker Compose starts the two services and a MySQL database.

Start the application:

```bash
docker compose up --build
```

Test the endpoints:

```bash
curl http://localhost:8000/health
curl http://localhost:8000/orders
curl http://localhost:3000/health
curl http://localhost:3000/notify
```

Stop the containers:

```bash
docker compose down
```

The local Compose configuration is intended for development and testing. It is separate from the AWS production infrastructure.

---

## 5. Infrastructure as Code

Terraform is organised into reusable modules and separate environment configurations.

### Network module

The network module provisions:

- One VPC per environment.
- Two Availability Zones.
- Two public subnets.
- Two private application subnets.
- Two private database subnets.
- An Internet Gateway.
- NAT Gateway resources and routing.
- Kubernetes subnet discovery tags.

The database subnets do not have a direct internet route.

### Environment network configuration

| Resource | Staging | Production |
|---|---|---|
| VPC CIDR | `10.20.0.0/16` | `10.30.0.0/16` |
| Availability Zones | 2 | 2 |
| Public subnets | 2 | 2 |
| Private application subnets | 2 | 2 |
| Database subnets | 2 | 2 |
| NAT Gateways | 1 | 2 |

Staging uses one NAT Gateway to reduce cost. Production uses one NAT Gateway per Availability Zone to reduce cross-AZ dependency and improve availability.

### EKS

Terraform provisions:

- An Amazon EKS cluster.
- A managed EC2 node group.
- Worker nodes in private subnets.
- Cluster and node IAM roles.
- Security group rules for cluster and node communication.
- EKS control-plane logging.
- EKS Pod Identity support.
- The CloudWatch observability add-on.
- IAM and Pod Identity configuration for the AWS Load Balancer Controller.

The node group uses On-Demand `t3.medium` instances.

| Setting | Staging | Production |
|---|---:|---:|
| Minimum nodes | 1 | 2 |
| Desired nodes | 2 | 3 |
| Maximum nodes | 3 | 6 |
| Node instance type | `t3.medium` | `t3.medium` |
| Kubernetes version | 1.33 | 1.33 |
| Public API endpoint | Restricted CIDR | Disabled |
| Private API endpoint | Enabled | Enabled |

Production uses a private-only EKS API endpoint. Administration and deployments therefore require a network path into the VPC, such as a VPN or an in-VPC deployment runner. This access path is not provisioned in the current submission.

### Database

The database module provisions Amazon RDS for MySQL.

Configuration includes:

- Private database subnet group.
- Storage encryption.
- GP3 storage.
- Automatic master password management through Secrets Manager.
- Automated backups.
- Database security group access restricted to the EKS node security group.

| Setting | Staging | Production |
|---|---:|---:|
| Instance class | `db.t3.micro` | `db.t3.small` |
| Allocated storage | 20 GB | 50 GB |
| Maximum allocated storage | 100 GB | 100 GB |
| Multi-AZ | No | Yes |
| Backup retention | 7 days | 14 days |
| Deletion protection | Disabled | Enabled |
| Final snapshot | Skipped | Required |

### Container registry

Two ECR repositories are created:

- `orders-api`
- `notify-svc`

Repository configuration includes:

- Immutable image tags.
- Image scanning on push.
- AES-256 encryption.
- Lifecycle rules for image retention.

The intended release identifier is the Git commit SHA, allowing a deployment to be associated with a specific source revision.

### Security

Security controls implemented in the infrastructure include:

- Private application and database subnets.
- Restricted database ingress.
- Security group separation between load balancer, worker nodes and database.
- IAM roles for EKS cluster and worker nodes.
- Pod Identity associations for supported workloads.
- Non-root application containers.
- Restricted staging EKS public API access.
- Private-only production EKS API access.

---

## 6. CI/CD

GitHub Actions is used to automate application validation and deployment workflows.

### Intended pipeline

| Event | Pipeline activity |
|---|---|
| Pull request | Application checks, tests, Docker image builds and Terraform validation/plan |
| Merge to `main` | Build and push application images to ECR, followed by staging deployment |
| Manual production deployment | Production deployment through an approval-controlled GitHub Environment |

### Image versioning

Images are tagged with the Git commit SHA.

Immutable image tags provide:

- Traceability between source code and deployed images.
- Protection against accidentally overwriting an existing release.
- Identification of previously deployed versions.
- A basis for rolling back to an earlier image.

### Deployment requirements

The deployment workflows require:

- AWS authentication from GitHub Actions.
- Appropriate IAM permissions.
- ECR push and pull permissions.
- EKS deployment permissions.
- Kubernetes cluster access.
- GitHub production environment approval configuration.

Production currently uses a private-only EKS API endpoint. A GitHub-hosted runner cannot reach this endpoint directly without private network connectivity. A VPN-connected or self-hosted runner inside the VPC is a future requirement.

The workflows must be treated as deployment automation awaiting AWS environment configuration and end-to-end verification. A successful Terraform plan is not evidence of a successful application deployment.

---

## 7. Monitoring and Reliability

### CloudWatch

Terraform creates CloudWatch log groups for:

- EKS control-plane logs.
- Application logs.
- Host logs.
- Dataplane logs.
- Performance logs.

The CloudWatch observability add-on is configured to collect container logs and Container Insights metrics.

### Alarms

The monitoring module defines alarms for:

| Alarm | Condition |
|---|---|
| Load balancer 5xx | ELB 5xx responses reach the configured threshold |
| Target 5xx | Application target 5xx responses reach the configured threshold |
| Unhealthy targets | At least one unhealthy target |
| Node CPU | Node CPU utilization reaches 80% |

The current alarms do not have notification actions configured. An SNS or equivalent notification integration is a future improvement.

### Application health

The services expose health endpoints for basic availability checks.

The Django service also exposes a readiness endpoint that checks database connectivity.

Kubernetes liveness and readiness probes are configured in the application manifests.

### Database recovery

RDS automated backups provide the basis for point-in-time recovery within the configured retention period.

The operational recovery procedure is documented in `RUNBOOK.md`. Actual restoration and application reconnection have not been tested against a deployed AWS database in this submission.

---

## 8. Rollback Strategy

Images are stored in ECR using immutable commit-based tags.

The intended rollback procedure is:

1. Identify the last known good image tag.
2. Update the affected Kubernetes Deployment to use that image.
3. Wait for the rollout to complete.
4. Check pod readiness and application health endpoints.
5. Review logs and confirm the service is functioning.

Example:

```bash
kubectl set image deployment/orders-api \
  orders-api=YOUR_ECR_REPOSITORY:PREVIOUS_COMMIT_SHA \
  -n ea-foods
```

Verify:

```bash
kubectl rollout status deployment/orders-api -n ea-foods
kubectl get pods -n ea-foods
```

The equivalent procedure applies to `notify-svc`.

This rollback strategy assumes the previous image remains available in ECR and the operator has access to the cluster.

See `RUNBOOK.md` for the operational procedure and recovery considerations.

---

## 9. Terraform Validation

Terraform formatting, initialization, validation and planning are used to check the infrastructure configuration.

Commands:

```bash
terraform fmt -recursive
terraform init -backend=false
terraform validate
terraform plan
```

The reviewed plans produced:

| Environment | Planned resources to add |
|---|---:|
| Staging | 63 |
| Production | 65 |

The additional production resources include the second NAT Gateway and Elastic IP.

No AWS resources were created as part of the planning exercise.

Terraform validation and planning demonstrate configuration consistency and the proposed resource changes. They do not prove that AWS deployment, application connectivity or recovery procedures work.

---

## 10. Design Decisions and Trade-offs

### EKS instead of ECS

EKS was selected to demonstrate Kubernetes workload orchestration, Deployments, Services, Ingress and Kubernetes-based release management.

The trade-off is increased operational complexity and cost compared with ECS Fargate.

### RDS instead of self-managed MySQL

RDS provides managed database operations, automated backups, storage encryption and Multi-AZ support without requiring database administration inside Kubernetes.

### Separate staging and production configurations

Both environments use the same Terraform modules but have different network ranges, database settings, node counts, backup retention and endpoint access settings.

This reduces code duplication while allowing environment-specific controls.

### Staging NAT cost optimisation

Staging uses one NAT Gateway to reduce recurring cost. Production uses two NAT Gateways to improve availability and reduce cross-AZ dependency.

### Immutable image tags

Commit SHA image tags make releases identifiable and allow previous application versions to be selected for rollback.

---

## 11. Known Limitations and Future Improvements

The following items are intentionally documented rather than represented as completed functionality.

| Area | Current state | Future improvement |
|---|---|---|
| HTTPS | ACM certificate is not provisioned in the current plan | Configure a domain, DNS validation and HTTPS listener |
| Database secret injection | RDS creates a managed secret, but application-side retrieval and injection are not demonstrated | Configure workload IAM permissions and Secrets Manager integration |
| Production EKS access | Private API endpoint is enabled without a provisioned private administrator or CI network path | Add VPN or private self-hosted runner |
| Monitoring notifications | CloudWatch alarms exist without notification actions | Add SNS or another alerting integration |
| ALB security group | Intended security group exists; attachment to the controller-managed ALB requires verification | Explicitly configure and verify the Ingress/controller security group |
| Terraform state | Remote state backend is not configured | Add encrypted remote state and state locking |
| Disaster recovery | Automated backups are configured; actual PITR restoration is not demonstrated | Perform and document a recovery test |
| Security scanning | ECR image scanning is enabled | Add dependency, container and IaC security scanning to CI |
| Kubernetes version | Version 1.33 is selected | Evaluate and upgrade to a currently supported EKS version |
| High availability | Production uses Multi-AZ RDS and two NAT Gateways | Add tested application disruption and disaster recovery procedures |

These limitations distinguish the current infrastructure foundation from a fully deployed production platform.

---

## 12. Estimated AWS Cost

The indicative staging estimate is **USD 220–280 per month**.

The estimate is intended as a planning range covering the principal infrastructure components:

- EKS control plane.
- EC2 worker nodes.
- NAT Gateway and data processing.
- Application Load Balancer.
- RDS MySQL.
- EBS and associated storage.
- CloudWatch logs and metrics.
- Supporting networking resources.

Actual cost depends on AWS regional pricing, uptime, storage, log ingestion, data transfer and workload utilisation.

Production will cost more because it uses two NAT Gateways, a larger RDS instance, Multi-AZ database deployment, more worker nodes and longer log and backup retention.

No AWS resources have been deployed for this submission, so these are estimates rather than measured costs.

---

## 13. With More Time

Further production improvements would include:

1. Configure ACM and HTTPS using a real domain.
2. Complete application access to the RDS-managed secret.
3. Provide private network access for production deployments.
4. Configure alert notifications and test alarm delivery.
5. Add encrypted remote Terraform state and locking.
6. Test database point-in-time recovery.
7. Add automated security and dependency scanning.
8. Perform staging and production deployment tests in AWS.
9. Review EKS version support and upgrade compatibility.
10. Add load testing, autoscaling and disaster recovery exercises.

---

## 14. Submission Scope

This submission provides the application source code, container definitions, Docker Compose configuration, reusable Terraform modules, environment configurations, Kubernetes manifests, CI/CD workflows and operational documentation.

The infrastructure has been validated and planned, but not applied to AWS. Features requiring real AWS resources, DNS configuration, credentials or private network connectivity are identified as prerequisites or future improvements rather than claimed as completed deployment results.
