# lab-private-vpc-ssm

**Private networking + VPC interface endpoints + SSM Session Manager access to a fully private EC2 instance — no NAT, no bastion, no SSH keys, no inbound exposure.**

A self-directed DevOps/SRE lab demonstrating FedRAMP-flavored secure operator access patterns, built end-to-end in Terraform. Operator access to a private host is proven over VPC interface endpoints, and every session is captured to a KMS-encrypted CloudWatch audit trail.

---

## Architecture
AWS Account <ACCOUNT_ID> / us-east-1
## Security posture (NIST 800-53 control families exercised)

| Control | Implementation |
|---------|----------------|
| **SC-7** (Boundary Protection) | Private subnet, no IGW/NAT, no 0.0.0.0/0 route. All egress via VPC endpoints. |
| **AC-17 / AC-3** (Remote Access / Access Enforcement) | No SSH, no bastion, no inbound ports. Access only via SSM Session Manager, IAM-gated. |
| **IA-2** (Identification & Authentication) | No static credentials on instance. EC2 assumes role via IMDSv2; creds auto-rotate hourly. |
| **AU-2 / AU-3 / AU-12** (Audit Events / Content / Generation) | Every session keystroke + output captured to CloudWatch with operator identity, target, timestamp. |
| **AU-9** (Protection of Audit Info) | Log group encrypted at rest with a customer-managed KMS key scoped via encryption-context condition. |
| **SC-12 / SC-13** (Key Management / Cryptographic Protection) | CMK with automatic annual rotation enabled. |

## Resources created

- 1x VPC, 1x private subnet, 1x route table (+ association)
- 2x security groups (instance / endpoints) with reciprocal 443 rules
- 4x interface endpoints (ssm, ssmmessages, ec2messages, logs) + 1x S3 gateway endpoint
- 1x t3.micro EC2 (AL2023, IMDSv2-only, encrypted gp3 root)
- IAM role + instance profile + managed-policy attachment + custom log-writer policy
- 1x KMS CMK (+ alias) for session-log encryption
- 1x CloudWatch log group (KMS-encrypted, 30-day retention)
- 1x SSM Session Manager preferences document

## Cost profile

Designed to stay within strict lab cost rules. The only metered resources are 4 interface endpoints (~\$0.01/hr each) and one t3.micro. A full working session runs well under \$0.20. **No NAT gateway** (the entire point — endpoints replace it). S3 gateway endpoint is free. `terraform destroy` at session end returns the account to zero.

## How to run

```bash
terraform init
terraform plan -out=tfplan
terraform apply tfplan
# ... connect via: aws ssm start-session --target $(terraform output -raw instance_id)
terraform destroy
```

Prereqs: Terraform >= 1.9, AWS CLI v2, the [Session Manager plugin](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-working-with-install-plugin.html).

---

## RCA / Findings — the part that matters

This lab worked on the first try for the network + compute layers (Phases 1–4). The audit-logging layer (Phase 5) did NOT, and debugging it surfaced five findings that are the real value of this exercise. Documented honestly because silent-failure debugging is the actual job.

### Finding 1 — Air-gapped subnets need a VPC endpoint for EVERY API the workload touches

Enabling CloudWatch session logging silently added a runtime dependency on `logs.us-east-1.amazonaws.com`. The subnet had no route to it and no `logs` endpoint, so the SSM agent's `DescribeLogGroups` call timed out. **The SSM trio (ssm/ssmmessages/ec2messages) is necessary but not sufficient — any feature you turn on may need its own endpoint.** Fix: added `com.amazonaws.us-east-1.logs` interface endpoint.

### Finding 2 — Session Manager's "encryption is not set up" error is misleading

The agent emits *"We couldn't start the session because encryption is not set up on the selected CloudWatch Logs log group"* whenever it cannot **validate** the log group — including when the failure is pure network unreachability that has nothing to do with encryption. This false signal led to two wrong fixes (KMS key policy, encryption flag) before the agent log revealed the truth. **Lesson: the error surfaced to the user is often several layers removed from the root cause.**

### Finding 3 — `logs:DescribeLogGroups` must be scoped to `Resource: "*"`

It is a list-style API call that AWS does not allow to be scoped to a single log-group ARN. The SSM agent calls it at session-init to verify the target log group exists. Scoping it to the log-group ARN (the intuitive least-privilege move) causes it to fail. It needs its own statement with `Resource = "*"`.

### Finding 4 — Interface endpoints resolve via DNS before they accept connections

Immediately after creation, `getent hosts logs.us-east-1.amazonaws.com` returned the correct private IP (10.50.0.x) while a TCP connection to that IP:443 still timed out. ~60 seconds later the same connection completed in 17ms. **Always raw-port-test (`/dev/tcp/IP/443`) before concluding there is a config problem — DNS readiness != connection readiness.**

### Finding 5 (meta) — Read the agent log FIRST

`/var/log/amazon/ssm/amazon-ssm-agent.log`, pulled via `AWS-RunShellScript` Run Command (which does NOT depend on the session-streaming pipeline), gave ground truth in one shot after three wrong guesses from the surfaced error. When a managed agent fails silently, its own log is the fastest path to root cause. Run Command is the operator back-door for diagnostics when the interactive path is broken.

## Evidence

See [`evidence/`](evidence/):
- `session-audit-log.json` — a captured session showing operator identity, target, and full keystroke trail
- `route-table.txt` — proof the private route table has only the local route + S3 prefix-list (no internet route)
- `endpoints.txt` — inventory of all five endpoints in `available` state

## GovCloud notes (for production translation)

This builds in commercial AWS. In `aws-us-gov`: service names become `com.amazonaws.us-gov-west-1.<svc>`; use FIPS endpoints where required; verify service availability per-region (not all commercial services exist in GovCloud); endpoints would typically span 2-3 AZs for HA rather than the single-AZ used here for lab cost control.
