# Code Keeper infrastructure

Staging and production deploy the same platform through shared Terraform modules.
Run Terraform from an environment directory using `-chdir`; the repository root is
no longer a deployment entry point. These configurations are for fresh deployments,
not migration of the former single environment.

```text
modules/platform/        # Connects networking, compute, security_identity, services
environments/staging/    # Staging provider, backend, inputs, outputs, provider lock
environments/production/ # Production provider, backend, inputs, outputs, provider lock
```

## Environment separation

Both environments use the same AWS account, `eu-west-2`, and availability zones
`eu-west-2a` and `eu-west-2b`. Each has its own VPC, ECS cluster and hosts, database
containers, RabbitMQ, load balancer, API Gateway, Cognito pool, logs, and secrets.
The architecture and capacity settings remain the same in both deployments.

| Setting         | Staging                                 | Production                                 |
| --------------- | --------------------------------------- | ------------------------------------------ |
| Resource prefix | `code-keeper-staging`                   | `code-keeper-production`                   |
| State key       | `code-keeper/staging/terraform.tfstate` | `code-keeper/production/terraform.tfstate` |
| VPC             | `10.0.0.0/16`                           | `10.1.0.0/16`                              |
| Public subnets  | `10.0.10.0/24`, `10.0.11.0/24`          | `10.1.10.0/24`, `10.1.11.0/24`             |
| Private subnets | `10.0.20.0/24`, `10.0.21.0/24`          | `10.1.20.0/24`, `10.1.21.0/24`             |
| Private DNS     | `code-keeper-staging.local`             | `code-keeper-production.local`             |
| Secret prefix   | `/code-keeper/staging`                  | `/code-keeper/production`                  |

Environment names are fixed in each root module. Use only the `default` Terraform
workspace; directory selection determines the environment. The two deployments
share neither Terraform state nor application data. Separate states and runtime
IAM roles provide separation within the account, not an AWS account boundary.

The platform derives names from the project and environment. Provider default tags
identify the project and environment; Auto Scaling tags also propagate to EC2 hosts.
Internal database, container, and queue names remain local to their deployment.

## Prerequisites and state bucket

- Terraform `>= 1.15.8`. The pipeline pins Terraform `1.15.8` for repeatable jobs.
- AWS provider `~> 6.0`, currently locked to `6.61.0` in both environment directories.
  Commit both lock files and update them together when intentionally upgrading.
- AWS credentials for the target account, supplied through an AWS profile or the
  standard AWS credential environment variables. Never put credentials in backend files.
- AWS CLI; Bash and Python 3 for the optional Cognito helper.
- Published application container images and three distinct secret values per environment.

The existing bucket `cloud-design-remote-state` in `eu-west-2` stores both states
under separate keys. It is managed outside these deployments so destroying an
environment does not destroy the bucket. Before the first backend initialization,
check ownership, region, versioning, and blocked public access:

```bash
aws sts get-caller-identity
aws s3api head-bucket --bucket cloud-design-remote-state --expected-bucket-owner YOUR_ACCOUNT_ID
aws s3api get-bucket-location --bucket cloud-design-remote-state
aws s3api get-bucket-versioning --bucket cloud-design-remote-state
aws s3api get-public-access-block --bucket cloud-design-remote-state
```

Replace `YOUR_ACCOUNT_ID` with the account ID from the identity check. The location
must be `eu-west-2`, versioning status should be `Enabled`, and all four public-access
block settings should be `true`. Configure missing settings on the existing bucket
before deploying.

Both backends enable encryption and S3 locking (`use_lockfile = true`). Backend
credentials need `s3:ListBucket` for the environment prefix, `s3:GetObject` and
`s3:PutObject` on that environment's state object, and `s3:GetObject`, `s3:PutObject`,
and `s3:DeleteObject` on its `<state-key>.tflock` object. No DynamoDB table is needed.
See the [Terraform S3 backend documentation](https://developer.hashicorp.com/terraform/language/backend/s3).

## Configuration and secrets

Each environment commits a complete `terraform.tfvars.example` template. It includes
network settings, full image references, and obvious password placeholders. The
placeholders are examples, not usable credentials.

Before using an environment, create its ignored local configuration:

```bash
cp environments/staging/terraform.tfvars.example environments/staging/terraform.tfvars
cp environments/production/terraform.tfvars.example environments/production/terraform.tfvars
```

Edit each new `terraform.tfvars` and replace all three password placeholders. Keep
different passwords for staging and production. Terraform automatically loads the
file from the selected environment directory. The real files match `*.tfvars` in
`.gitignore`, while the `*.tfvars.example` templates remain committed.

The image settings are:

- `api_gateway_image`
- `inventory_image`
- `billing_image`

They initially use the existing `helazzou/<service>:latest` references only to create
a new service. Replace those bootstrap values with published tags or digests before
the first deployment. After creation, each application pipeline deploys commit-SHA
images and owns the service's running task-definition revision. Never replace password
placeholders inside the committed example files. The GitLab pipeline receives complete
configuration through protected file-type CI/CD variables.

Passwords are required and marked sensitive. Terraform stores them in SSM SecureString
parameters ending in `/billing_db/password`, `/inventory_db/password`, and
`/rabbitmq/password` under the environment prefix. ECS task definitions receive
parameter ARNs; their execution role can read only those three parameters.
Sensitive values are still stored in Terraform state and saved plans, so protect both.
Existing SSM `ignore_changes = [value]` behavior is retained: changing an input after
creation does not rotate the stored password. Password rotation is separate work.

## Validate without deploying

Run these commands from the infrastructure repository:

```bash
terraform fmt -check -recursive
terraform -chdir=environments/staging init -backend=false -input=false -lockfile=readonly
terraform -chdir=environments/staging validate
terraform -chdir=environments/production init -backend=false -input=false -lockfile=readonly
terraform -chdir=environments/production validate
bash -n aws_init.sh
```

These checks do not contact the AWS backend or create resources. Initialization may
download providers. Validation checks Terraform configuration, not AWS permissions,
quotas, image availability, or application health.

## GitLab infrastructure pipeline

The committed `.gitlab-ci.yml` implements this promotion flow:

```text
Init -> Validate -> Plan -> Apply staging -> Approval -> Apply production
```

Merge request pipelines run only `format`, `validate_staging`, and
`validate_production`. They do not receive AWS credentials and cannot plan or apply.
On the protected default branch, the pipeline initializes both remote backends,
validates the configuration, and creates separate staging and production plans.
Staging applies automatically from its saved plan. Production waits for the blocking
`approve_production` job and then applies the production plan created by the same
pipeline; it never creates a replacement plan during apply.

Configure the following variables under **Settings > CI/CD > Variables** in the
infrastructure GitLab project:

| Variable                | GitLab type | Required settings                            |
| ----------------------- | ----------- | -------------------------------------------- |
| `AWS_ACCESS_KEY_ID`     | Variable    | Protected and masked/hidden                  |
| `AWS_SECRET_ACCESS_KEY` | Variable    | Protected and masked/hidden                  |
| `AWS_SESSION_TOKEN`     | Variable    | Optional; protected and masked/hidden        |
| `STAGING_TFVARS`        | File        | Protected; complete staging variable file    |
| `PRODUCTION_TFVARS`     | File        | Protected; complete production variable file |

The public AWS region is defined as `eu-west-2` directly in `.gitlab-ci.yml`.
Build each file variable from the matching `terraform.tfvars.example`, replace all
password placeholders, and use published immutable application image tags or digests.
Use different passwords for the two environments. File variables are temporary files
inside their jobs; their contents are not committed or printed by the pipeline.

Plan jobs publish the binary plan and a readable `*-plan.txt` under the job's
**Artifacts** section. Artifacts are restricted to Developer access or higher and
expire after 3 days. Review the production text plan before approving it. If its
artifact expires, rerun the default-branch pipeline to generate and review a fresh
plan.

Protect the default branch and the `production` GitLab environment. Allow only the
designated Maintainers or stakeholders to run the production approval job. Staging
and production apply jobs use separate resource groups, while Terraform's S3 lock
files protect the state from concurrent writes.

Protected environments require a GitLab Premium or Ultimate license. On GitLab
CE/Free, the approval job remains blocking, but environment-specific approver access
is unavailable; restrict default-branch merge permission and project membership to
the intended approvers instead.

Terraform handles deletions through the normal pipeline: remove the resource from
configuration, review the delete action in both saved plans, merge the change, and
let it promote through staging and the production approval. The pipeline deliberately
does not provide a full-environment destroy job.

## Application deployment ownership

Terraform creates every application task definition and ECS service, including
environment variables, SSM secret references, logging, networking, health checks,
and execution roles. The application pipelines then own which revision each service
runs. The three services therefore ignore drift in `task_definition`; this prevents
a later infrastructure apply from rolling a service back to an older image.

Each application deployment starts from the latest active task definition in its
environment, preserves its configuration, changes only the matching container image,
and registers a new revision. Consequently, a Terraform change to task-definition
configuration creates a new baseline but does not immediately restart the service.
The next successful application deployment picks up that baseline and activates it.

Application services use a rolling deployment with 100% minimum and 200% maximum
healthy capacity. With desired count one, ECS keeps the old task until the new task
passes its container and load-balancer health checks. The deployment circuit breaker
automatically rolls back an unhealthy revision, and the application job verifies that
the requested revision—not a rolled-back revision—is the completed primary deployment.

## Plan and deploy one environment

After creating and completing staging's local `terraform.tfvars`, initialize its
backend and confirm the workspace:

```bash
terraform -chdir=environments/staging init -input=false -lockfile=readonly
terraform -chdir=environments/staging workspace show
terraform -chdir=environments/staging plan -input=false -out=deploy.tfplan
terraform -chdir=environments/staging show deploy.tfplan
```

The workspace must be `default`. Review the plan before applying the saved artifact:

```bash
terraform -chdir=environments/staging apply deploy.tfplan
terraform -chdir=environments/staging output
```

After staging is verified, create and complete production's own local
`terraform.tfvars`, then run:

```bash
terraform -chdir=environments/production init -input=false -lockfile=readonly
terraform -chdir=environments/production workspace show
terraform -chdir=environments/production plan -input=false -out=deploy.tfplan
terraform -chdir=environments/production show deploy.tfplan
```

Review production's plan and approve it before running:

```bash
terraform -chdir=environments/production apply deploy.tfplan
terraform -chdir=environments/production output
```

Saved plans belong to their environment and should not be copied between roots. The
GitLab pipeline enforces the same sequence and applies only its saved plan artifacts.

All previous output names remain available. New outputs identify the environment,
region, ECS cluster, and application service names:

```bash
terraform -chdir=environments/staging output -raw api_gateway_url
terraform -chdir=environments/staging output -raw ecs_cluster_name
terraform -chdir=environments/staging output -json application_service_names
```

The service map keys are `api_gateway`, `inventory`, and `billing`. Replace `staging`
with `production` to retrieve production's values.

## Local Cognito test helper

After deploying and initializing the selected backend:

```bash
export TEST_EMAIL='your-test-email@example.com'
read -rsp 'Cognito test password: ' TEST_PASSWORD; echo
export TEST_PASSWORD
bash aws_init.sh staging
unset TEST_EMAIL TEST_PASSWORD
```

The password must satisfy the Cognito pool policy. The helper reads the selected
environment's outputs and region, creates and confirms a test user if needed, then
prints tokens for manual API testing. An existing confirmed user must use its existing
password. Use `production` explicitly to target production. This helper changes
Cognito users and prints credentials; run it locally, not in pipeline logs. It fails
on missing state and never falls back to the first AWS resource with a matching name.

## Acceptance checks after configuration and deployment

Before applying, compare both plans: resource types and capacity should match, while
resource names, VPC CIDRs, secret paths, DNS, and backend keys should differ. Confirm
each task definition uses its environment's image, DNS, and parameter references.
Once a baseline is deployed, application image changes should go through the
corresponding application pipeline. Changing a Terraform image input creates a new
baseline task-definition revision, but intentionally does not change the running ECS
service revision; production's configuration and state remain unchanged.

After deployment, check distinct API endpoints and Cognito pools, successful API and
messaging flows, and isolated application data. Verify each execution role's SSM
policy lists only its own parameter ARNs and both S3 state objects exist. Deployment
and runtime verification are separate from local configuration validation.

## Destroy one environment

Make sure the selected environment's local `terraform.tfvars` exists and initialize
its backend first. To remove staging, review a destroy plan and then apply that exact plan:

```bash
terraform -chdir=environments/staging plan -destroy -input=false -out=destroy.tfplan
terraform -chdir=environments/staging show destroy.tfplan
terraform -chdir=environments/staging apply destroy.tfplan
```

For production, use `environments/production` in all three commands with its local
variable file present. This deletes the selected environment's resources and may delete its data.
It does not target the other environment or the shared S3 bucket. Local state files,
variable overrides, Terraform caches, and saved plans are ignored by Git.
