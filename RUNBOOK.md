# EA Foods – Operations Runbook

## 1. Application Health Checks

Check Kubernetes workloads:

```bash
kubectl get deployments,pods,services -n ea-foods-staging
```

Check application health:

```bash
curl https://YOUR_DOMAIN/orders/health
curl https://YOUR_DOMAIN/notify/health
```

Check application logs:

```bash
kubectl logs deployment/orders-api -n ea-foods-staging --tail=100
kubectl logs deployment/notify-svc -n ea-foods-staging --tail=100
```

## 2. Troubleshooting

**Pods failing to start**

```bash
kubectl describe pods -n ea-foods-staging
kubectl get events -n ea-foods-staging --sort-by=.lastTimestamp
```

Check:
- Container image and tag.
- Resource limits.
- Environment variables and secrets.
- Application logs.
- Readiness and liveness probe failures.

**Orders API database connection failure**

Check:
- RDS instance status.
- Database endpoint and credentials.
- Secrets Manager configuration.
- Security group access on port 3306.
- Application readiness endpoint `/ready`.

Do not expose database credentials in logs.

**HTTP 5xx errors**

Check application logs, pod status, ALB target health and database connectivity.

## 3. Bad Release Rollback

Identify the deployment revision:

```bash
kubectl rollout history deployment/orders-api -n ea-foods-staging
kubectl rollout history deployment/notify-svc -n ea-foods-staging
```

Roll back the affected service:

```bash
kubectl rollout undo deployment/orders-api -n ea-foods-staging
kubectl rollout undo deployment/notify-svc -n ea-foods-staging
```

Verify:

```bash
kubectl rollout status deployment/orders-api -n ea-foods-staging
kubectl rollout status deployment/notify-svc -n ea-foods-staging
kubectl get pods -n ea-foods-staging
```

Alternatively, redeploy the previous successful immutable image tag through the deployment pipeline.

Confirm application health before closing the incident.

## 4. RDS Point-in-Time Recovery

**Scenario:** Accidental data deletion, database corruption or unwanted database changes.

**Recovery procedure:**

1. Identify the affected RDS instance.
2. Determine the required recovery timestamp.
3. Open Amazon RDS in the AWS Console.
4. Select the database and choose `Actions → Restore to point in time`.
5. Select the recovery timestamp.
6. Restore to a new DB instance identifier.
7. Configure the restored instance in the private database subnets with the appropriate security group.
8. Wait for the restored instance to become available.
9. Validate recovered records.
10. Update the application database endpoint through Secrets Manager.
11. Restart or roll out the application deployments.
12. Verify database connectivity and application endpoints.

**AWS CLI example:**

```bash
aws rds restore-db-instance-to-point-in-time \
  --source-db-instance-identifier SOURCE_DB_IDENTIFIER \
  --target-db-instance-identifier RESTORED_DB_IDENTIFIER \
  --use-latest-restorable-time
```

Wait for recovery:

```bash
aws rds wait db-instance-available \
  --db-instance-identifier RESTORED_DB_IDENTIFIER
```

The restore creates a new DB instance. Do not delete the original database until recovery has been validated and approved.

## 5. Recovery Verification

- [ ] Restored database is available.
- [ ] Recovered records have been validated.
- [ ] Application database connectivity works.
- [ ] Application health endpoints return success.
- [ ] Kubernetes pods are healthy.
- [ ] ALB targets are healthy.
- [ ] Recovery actions are documented.

## 6. Operational Precautions

- Review Terraform plans before applying changes.
- Never commit credentials or expose secrets in logs.
- Preserve the original database during recovery.
- Verify backup retention regularly.
- Confirm AWS costs before provisioning infrastructure.
