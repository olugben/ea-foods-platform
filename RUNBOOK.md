# EA Foods Platform – Operations Runbook

## 1. Purpose

This runbook documents the operational procedures for deploying, monitoring, troubleshooting and recovering the EA Foods platform.

The platform consists of two containerised services running on Amazon EKS:

- **orders-api:** Django application that reads orders from Amazon RDS for MySQL.
- **notify-svc:** Node.js application that logs notification requests.

### Infrastructure components

| Component | AWS / Technology |
|---|---|
| Container orchestration | Amazon EKS |
| Container registry | Amazon ECR |
| Database | Amazon RDS for MySQL |
| Database credentials | AWS Secrets Manager |
| Load balancing | AWS Application Load Balancer |
| TLS certificates | AWS Certificate Manager |
| Monitoring | Amazon CloudWatch |
| Infrastructure management | Terraform |
| Deployment automation | GitHub Actions |

### Environments

| Configuration | Staging | Production |
|---|---|---|
| EKS cluster | ea-foods-staging | ea-foods-production |
| Kubernetes namespace | ea-foods-staging | ea-foods-production |
| RDS instance | ea-foods-staging-mysql | ea-foods-production-mysql |
| AWS region | eu-north-1 | eu-north-1 |
| Backup retention | 7 days | 14 days |
| RDS Multi-AZ | No | Yes |

---

## 2. Incident Response Principles

When an incident occurs:

1. Identify the affected service and environment.
2. Check application health and Kubernetes pod status.
3. Inspect application and infrastructure logs.
4. Determine whether the issue is application-related, infrastructure-related or database-related.
5. Apply the appropriate recovery procedure.
6. Verify that the service has recovered.
7. Document the incident, its cause and the corrective action.

Avoid making unrelated infrastructure changes during an active incident.

Do not delete or replace production database resources as an initial troubleshooting action.

---

## 3. Deployment Verification

### 3.1 Connect to the EKS cluster

Set the target environment:

**Staging**

```bash
export AWS_REGION=eu-north-1
export CLUSTER_NAME=ea-foods-staging
export NAMESPACE=ea-foods-staging
```

**Production**

```bash
export AWS_REGION=eu-north-1
export CLUSTER_NAME=ea-foods-production
export NAMESPACE=ea-foods-production
```

Configure kubectl:

```bash
aws eks update-kubeconfig \
  --region "$AWS_REGION" \
  --name "$CLUSTER_NAME"
```

Confirm connectivity:

```bash
kubectl get nodes
kubectl get pods -n "$NAMESPACE"
```

All expected worker nodes should be Ready, and the application pods should eventually reach Running and Ready states.

### 3.2 Verify application deployments

Check deployment status:

```bash
kubectl get deployments -n "$NAMESPACE"
```

Check individual application deployments:

```bash
kubectl rollout status deployment/orders-api \
  -n "$NAMESPACE"

kubectl rollout status deployment/notify-svc \
  -n "$NAMESPACE"
```

Check pod health:

```bash
kubectl get pods -n "$NAMESPACE" -o wide
```

Check services:

```bash
kubectl get services -n "$NAMESPACE"
```

### 3.3 Verify application health

The services expose health endpoints:

| Service | Endpoint |
|---|---|
| orders-api | GET /health |
| orders-api | GET /ready |
| notify-svc | GET /health |

The readiness endpoint for orders-api also checks database connectivity.

Check application logs:

```bash
kubectl logs deployment/orders-api \
  -n "$NAMESPACE" \
  --tail=100

kubectl logs deployment/notify-svc \
  -n "$NAMESPACE" \
  --tail=100
```

For a specific pod:

```bash
kubectl logs <POD_NAME> -n "$NAMESPACE"
```

For a previously terminated container:

```bash
kubectl logs <POD_NAME> \
  -n "$NAMESPACE" \
  --previous
```

### 3.4 Verify the application endpoint

After the ALB Ingress and HTTPS certificate have been configured:

```bash
curl -f https://<APPLICATION_DOMAIN>/orders
curl -f https://<APPLICATION_DOMAIN>/notify
```

Check the Ingress:

```bash
kubectl get ingress -n "$NAMESPACE"
```

Check its events:

```bash
kubectl describe ingress ea-foods-ingress \
  -n "$NAMESPACE"
```

A successful deployment should have healthy Kubernetes pods, functioning application endpoints and healthy ALB targets.

---

## 4. Database Point-in-Time Recovery (PITR)

### 4.1 Purpose

Amazon RDS automated backups support point-in-time recovery.

PITR allows the database to be restored to a specific point within the available backup retention window.

This is useful in situations such as:

- Accidental deletion or modification of records.
- Application bugs that corrupt database records.
- Incorrect database migrations.
- Unintended SQL operations.
- Data corruption discovered after the original operation.

### 4.2 Backup configuration

The Terraform database module configures automated backups.

| Setting | Staging | Production |
|---|---|---|
| Backup retention | 7 days | 14 days |
| Backup window | 02:00–03:00 UTC | 02:00–03:00 UTC |
| Storage encryption | Enabled | Enabled |
| Multi-AZ | Disabled | Enabled |
| Deletion protection | Disabled | Enabled |

Production retains backups for 14 days to provide a longer recovery window for operational mistakes and delayed incident discovery.

Staging retains backups for 7 days to provide sufficient recovery capability while limiting backup storage costs.

### 4.3 Identify the recovery timestamp

Before initiating a restore:

1. Identify when the unwanted database operation occurred.
2. Determine the last known good point before that operation.
3. Confirm that the desired timestamp is within the available backup retention window.
4. Obtain approval before performing a production recovery.

Use UTC timestamps.

For example:

```text
2026-12-01T10:30:00Z
```

Check the database backup and recovery information:

```bash
aws rds describe-db-instances \
  --db-instance-identifier ea-foods-production-mysql \
  --region eu-north-1 \
  --query 'DBInstances[0].{
    Status:DBInstanceStatus,
    Earliest:EarliestRestorableTime,
    Latest:LatestRestorableTime,
    Endpoint:Endpoint.Address,
    BackupRetention:BackupRetentionPeriod
  }'
```

Confirm that the desired recovery timestamp is between the earliest and latest restorable times.

### 4.4 Restore the database to a new RDS instance

**Important:** PITR creates a new RDS database instance. It does not overwrite the existing database.

This allows the original database to remain available for investigation and comparison until recovery is verified.

Identify the existing database subnet group and security group:

```bash
aws rds describe-db-instances \
  --db-instance-identifier ea-foods-production-mysql \
  --region eu-north-1 \
  --query 'DBInstances[0].{
    SubnetGroup:DBSubnetGroup.DBSubnetGroupName,
    SecurityGroups:VpcSecurityGroups[*].VpcSecurityGroupId,
    Class:DBInstanceClass
  }'
```

Use those values in the recovery command.

```bash
aws rds restore-db-instance-to-point-in-time \
  --source-db-instance-identifier ea-foods-production-mysql \
  --target-db-instance-identifier ea-foods-production-mysql-recovery \
  --restore-time "2026-12-01T10:30:00Z" \
  --db-subnet-group-name <DATABASE_SUBNET_GROUP> \
  --vpc-security-group-ids <RDS_SECURITY_GROUP_ID> \
  --no-publicly-accessible \
  --region eu-north-1
```

Replace the timestamp and resource placeholders with verified values.

The restored database must remain in the private database subnets and must not be publicly accessible.

For production, also ensure the restored instance has the intended instance class and availability configuration before switching application traffic.

### 4.5 Wait for the restored database

Monitor the recovery operation:

```bash
aws rds describe-db-instances \
  --db-instance-identifier ea-foods-production-mysql-recovery \
  --region eu-north-1 \
  --query 'DBInstances[0].DBInstanceStatus'
```

Wait until the database status becomes:

```text
available
```

Alternatively:

```bash
aws rds wait db-instance-available \
  --db-instance-identifier ea-foods-production-mysql-recovery \
  --region eu-north-1
```

Retrieve the new endpoint:

```bash
aws rds describe-db-instances \
  --db-instance-identifier ea-foods-production-mysql-recovery \
  --region eu-north-1 \
  --query 'DBInstances[0].Endpoint.Address' \
  --output text
```

Do not redirect application traffic until the restored database has been verified.

### 4.6 Verify the restored database

Verify:

- Database availability.
- Database connectivity from the application network.
- Expected database and table existence.
- Expected records at the recovery timestamp.
- Application database credentials.
- Application read operations.

Where possible, perform these checks using a controlled database client or an application test connection.

The original database must remain intact during this verification stage.

### 4.7 Redirect the application to the recovered database

Once recovery is approved, update the orders-api database configuration.

The application uses the following configuration:

| Variable | Purpose |
|---|---|
| DB_HOST | RDS endpoint |
| DB_PORT | MySQL port |
| DB_NAME | Application database |
| DB_USER | Database username |
| DB_SECRET_ARN | Secrets Manager secret ARN |
| AWS_REGION | AWS region |

Update the Kubernetes ConfigMap with the recovered database endpoint and the appropriate secret ARN:

```bash
kubectl edit configmap orders-api-config \
  -n "$NAMESPACE"
```

Update the database secret reference as required by the restored RDS instance. Confirm the credentials and secret ARN before restarting the application.

Restart the orders API:

```bash
kubectl rollout restart deployment/orders-api \
  -n "$NAMESPACE"
```

Wait for the new pods:

```bash
kubectl rollout status deployment/orders-api \
  -n "$NAMESPACE" \
  --timeout=300s
```

Verify readiness:

```bash
kubectl get pods -n "$NAMESPACE"

kubectl logs deployment/orders-api \
  -n "$NAMESPACE" \
  --tail=100
```

Run application health and database connectivity checks.

### 4.8 Complete the recovery

After the recovered application is functioning:

1. Confirm that the expected application data is available.
2. Verify that orders-api can read from MySQL.
3. Verify application health and ALB target health.
4. Monitor application logs and database metrics.
5. Document the recovery timestamp and actions taken.
6. Retain the original database until the recovery has been formally accepted.

Do not immediately delete the original database. Its retention should follow the incident investigation and data recovery approval process.

---

## 5. Application Release Rollback

### 5.1 Purpose

Application images are built and published to Amazon ECR using Git commit SHA tags.

For example:

```text
<ACCOUNT_ID>.dkr.ecr.eu-north-1.amazonaws.com/ea-foods-production-orders-api:<COMMIT_SHA>
```

Immutable image tags provide traceability and allow a previously successful application version to be redeployed.

A rollback is required when a new release introduces issues such as:

- Application crashes.
- Increased HTTP 5xx responses.
- Failed readiness or liveness probes.
- Unexpected application behaviour.
- Database connectivity problems introduced by application changes.
- Significant performance degradation.

### 5.2 Identify the previous successful release

Inspect deployment history:

```bash
kubectl rollout history deployment/orders-api \
  -n "$NAMESPACE"

kubectl rollout history deployment/notify-svc \
  -n "$NAMESPACE"
```

Inspect the currently deployed image:

```bash
kubectl get deployment orders-api \
  -n "$NAMESPACE" \
  -o jsonpath='{.spec.template.spec.containers[0].image}'

kubectl get deployment notify-svc \
  -n "$NAMESPACE" \
  -o jsonpath='{.spec.template.spec.containers[0].image}'
```

Identify the previous known-good Git commit SHA from the deployment history or successful GitHub Actions run.

Confirm that the corresponding image exists in the environment's ECR repository before proceeding.

### 5.3 Roll back orders-api

Set the previous image tag:

```bash
export PREVIOUS_COMMIT_SHA=<PREVIOUS_COMMIT_SHA>
```

For production:

```bash
kubectl set image deployment/orders-api \
  orders-api=<ACCOUNT_ID>.dkr.ecr.eu-north-1.amazonaws.com/ea-foods-production-orders-api:$PREVIOUS_COMMIT_SHA \
  -n ea-foods-production
```

For staging, use the staging ECR repository and namespace instead.

### 5.4 Roll back notify-svc

For production:

```bash
kubectl set image deployment/notify-svc \
  notify-svc=<ACCOUNT_ID>.dkr.ecr.eu-north-1.amazonaws.com/ea-foods-production-notify-svc:$PREVIOUS_COMMIT_SHA \
  -n ea-foods-production
```

For staging, use the corresponding staging ECR repository.

### 5.5 Monitor the rollback

Wait for the deployment to complete:

```bash
kubectl rollout status deployment/orders-api \
  -n "$NAMESPACE" \
  --timeout=300s

kubectl rollout status deployment/notify-svc \
  -n "$NAMESPACE" \
  --timeout=300s
```

Check pod status:

```bash
kubectl get pods -n "$NAMESPACE"
```

Inspect application logs:

```bash
kubectl logs deployment/orders-api \
  -n "$NAMESPACE" \
  --tail=100

kubectl logs deployment/notify-svc \
  -n "$NAMESPACE" \
  --tail=100
```

### 5.6 Verify service recovery

Verify:

- Both deployments have successfully completed.
- All expected pods are Ready.
- orders-api can connect to RDS.
- notify-svc responds to health checks.
- Application endpoints return expected responses.
- ALB targets are healthy.
- CloudWatch error metrics have returned to acceptable levels.

Do not consider the rollback complete until application behaviour has been verified.

### 5.7 Rollback failure

If the previous image also fails:

1. Inspect pod events and application logs.
2. Confirm that the image exists in ECR.
3. Check database availability and connectivity.
4. Check Kubernetes resource availability.
5. Investigate whether the issue is related to infrastructure or a database migration.

If the previous image cannot start because the database schema has changed, application image rollback alone may not restore service.

Database schema changes should therefore be designed to remain compatible with the previous application release wherever possible.

Escalate the incident if the previous release cannot be restored safely.

---

## 6. Troubleshooting Procedures

### 6.1 Pods stuck in CrashLoopBackOff

Inspect pods:

```bash
kubectl get pods -n "$NAMESPACE"
```

Inspect the failing pod:

```bash
kubectl describe pod <POD_NAME> \
  -n "$NAMESPACE"
```

Check previous container logs:

```bash
kubectl logs <POD_NAME> \
  -n "$NAMESPACE" \
  --previous
```

Common causes:

- Application startup errors.
- Missing environment variables.
- Invalid database configuration.
- Incorrect Secrets Manager permissions.
- Database connectivity failures.
- Container resource limits.

### 6.2 Orders API cannot connect to MySQL

Check the RDS status:

```bash
aws rds describe-db-instances \
  --db-instance-identifier ea-foods-production-mysql \
  --region eu-north-1
```

Check application configuration:

```bash
kubectl describe configmap orders-api-config \
  -n "$NAMESPACE"
```

Check the application logs:

```bash
kubectl logs deployment/orders-api \
  -n "$NAMESPACE" \
  --tail=200
```

Verify:

- The RDS instance is available.
- The database endpoint is correct.
- The database security group permits TCP port 3306 from the EKS node security group.
- The database username and secret are correct.
- The workload IAM role has permission to retrieve the intended Secrets Manager secret.
- The Kubernetes service account is associated with the intended IAM identity.

Never print database passwords or secret contents into terminal logs or incident reports.

### 6.3 ALB targets are unhealthy

Inspect the Ingress:

```bash
kubectl describe ingress ea-foods-ingress \
  -n "$NAMESPACE"
```

Check Kubernetes services:

```bash
kubectl get services -n "$NAMESPACE"
```

Check application pods:

```bash
kubectl get pods -n "$NAMESPACE" -o wide
```

Verify:

- The AWS Load Balancer Controller is running.
- The Ingress references the correct Kubernetes services.
- The health check path is correct.
- The service target port matches the application port.
- Security groups permit the required traffic.
- The application health endpoint returns HTTP 200.

### 6.4 High CPU utilization

Check Kubernetes resource usage:

```bash
kubectl top nodes
kubectl top pods -n "$NAMESPACE"
```

Inspect pod resource limits:

```bash
kubectl describe deployment orders-api \
  -n "$NAMESPACE"

kubectl describe deployment notify-svc \
  -n "$NAMESPACE"
```

Use CloudWatch Container Insights to investigate node and container CPU metrics.

If CPU utilization remains high, investigate application workload patterns, inefficient operations and resource sizing before increasing capacity.

---

## 7. Monitoring and Alert Response

CloudWatch collects EKS control-plane, application and infrastructure logs and Container Insights metrics.

The monitoring module configures alarms for:

| Alarm | Response |
|---|---|
| ELB 5xx errors | Investigate ALB, Ingress and upstream services |
| Target 5xx errors | Inspect application logs and request failures |
| Unhealthy targets | Check pod readiness, service endpoints and health checks |
| High node CPU | Investigate workload utilization and node capacity |

### Initial investigation

When an alarm fires:

1. Identify the environment and affected resource.
2. Check the alarm metric and time window.
3. Inspect relevant CloudWatch log groups.
4. Inspect Kubernetes pod and node status.
5. Determine whether the issue is isolated to one application or affects the entire cluster.
6. Apply the appropriate recovery procedure.

An alarm indicates a condition requiring investigation; it does not automatically establish the root cause.

---

## 8. Operational Safety and Recovery Considerations

- Never commit AWS credentials, database passwords or application secrets.
- Do not expose RDS publicly.
- Do not use mutable image tags such as `latest` for production releases.
- Preserve the previous known-good image until the new release has been verified.
- Require approval before production deployments and database recovery.
- Do not delete the original database during PITR recovery.
- Verify application and database compatibility before rolling back.
- Record recovery timestamps, image SHAs and affected resources.
- Validate Terraform changes before applying infrastructure modifications.

---

## 9. Recovery Completion Checklist

### Application rollback

- [ ] Previous known-good image identified.
- [ ] Previous image exists in ECR.
- [ ] Application image rolled back.
- [ ] Kubernetes rollout completed successfully.
- [ ] Application pods are Ready.
- [ ] Database connectivity verified.
- [ ] Application health endpoints verified.
- [ ] ALB targets healthy.
- [ ] CloudWatch metrics reviewed.

### Database point-in-time recovery

- [ ] Incident and recovery timestamp identified.
- [ ] Recovery timestamp within backup retention window.
- [ ] Production recovery approved.
- [ ] New RDS instance restored successfully.
- [ ] Database remains private.
- [ ] Database contents verified.
- [ ] Correct credentials and secret configuration confirmed.
- [ ] Application redirected to the recovered database.
- [ ] Application readiness verified.
- [ ] Original database retained until recovery acceptance.
- [ ] Incident and recovery actions documented.

---

## 10. Known Operational Limitations

The following items require completion or validation before the procedures can be considered fully exercised in AWS:

1. Complete Secrets Manager runtime integration and IAM permissions for both environments.
2. Configure the production application workload identity.
3. Connect environment-specific ACM certificates to the ALB Ingress.
4. Ensure the deployment workflows apply the Ingress manifest.
5. Verify that the deployment pipeline gates production releases on successful staging validation.
6. Perform an actual staging rollback test.
7. Perform a staging database PITR exercise before relying on the procedure for production recovery.
8. Verify that CloudWatch alarms and notification mechanisms behave as intended.

These are implementation and validation tasks, not reasons to omit the recovery procedures from the operational documentation.

---

## 11. Recovery Strategy Summary

| Failure scenario | Recovery approach |
|---|---|
| Bad application release | Redeploy previous immutable ECR image |
| Application pod failure | Kubernetes restarts the failed container; investigate logs |
| Database connectivity failure | Check RDS, security groups, credentials and workload IAM |
| Accidental database changes | Restore RDS to a new instance using PITR |
| Unhealthy ALB targets | Investigate Ingress, service endpoints and application health |
| High CPU | Inspect Container Insights and Kubernetes resource usage |

**Recovery principle:** Restore application availability first where possible, preserve the original database during data recovery, and verify every recovery action before declaring the incident resolved.