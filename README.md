# AWS and Cloud Operations Scripts

This repository contains shell and CloudFormation examples for monitoring AWS
workloads, checking application deployments, and deploying EC2 instances behind
an Application Load Balancer.

## Repository contents

| File | Purpose |
| --- | --- |
| [`alb-ec2-fast-health.yaml`](alb-ec2-fast-health.yaml) | CloudFormation template for an internet-facing Application Load Balancer, EC2 Auto Scaling group, security groups, health checks, and target deregistration delay. |
| [`alb-target-health-watch.sh`](alb-target-health-watch.sh) | Polls the health of every target in an ELBv2 target group and prints state, reason, and description. |
| [`ec2-java25-tomcat-docker-user-data.sh`](ec2-java25-tomcat-docker-user-data.sh) | EC2 user-data script that installs Java 25, Apache Tomcat, and Docker on Amazon Linux 2023. |
| [`ec2-memory-check-user-data.sh`](ec2-memory-check-user-data.sh) | EC2 user-data script that installs a memory-check service and seven-day systemd timer. |
| [`spring-boot-log-cleanup.sh`](spring-boot-log-cleanup.sh) | Removes Spring Boot log files older than a configurable retention period from an EC2 log directory. |
| [`predeploy-check.sh`](predeploy-check.sh) | Runs Spring Boot build/tests, SonarQube quality-gate, GitHub Actions history, and CloudFormation validation checks before deployment. |
| [`request-spike-check.sh`](request-spike-check.sh) | Compares consecutive two-hour CloudWatch request sums for AWS and Kubernetes metrics and reports spikes. |
| [`PREDEPLOY.md`](PREDEPLOY.md) | Detailed predeployment and fast-health-configuration examples. |

## Prerequisites

Requirements vary by script:

- Bash and standard Unix utilities
- AWS CLI for scripts that use AWS APIs
- Configured AWS credentials with the permissions required by the selected operation
- Python 3 for `predeploy-check.sh`
- Java and Maven or Gradle for `predeploy-check.sh`
- GitHub CLI (`gh`) and Actions-read permission for `predeploy-check.sh`
- SonarQube access and a token that can read project quality-gate status
- `systemd` on an EC2 Linux instance for the memory-check timer
- Amazon Linux 2023 and outbound access to its package repositories and Apache downloads for `ec2-java25-tomcat-docker-user-data.sh`

Configure AWS CLI credentials using environment variables, an AWS profile, or
instance/task IAM credentials. Do not commit access keys or tokens.

## Install Java 25, Tomcat, and Docker on EC2

The user-data script supports Amazon Linux 2023. In the EC2 launch wizard,
select an Amazon Linux 2023 AMI, expand **Advanced details**, and paste the full
contents of [`ec2-java25-tomcat-docker-user-data.sh`](ec2-java25-tomcat-docker-user-data.sh)
into the **User data** field. The instance needs outbound access to the Amazon
Linux package repositories and Apache's archive site during its first boot.

The script installs Amazon Corretto 25, Docker, and Apache Tomcat 10.1.42. It
verifies Tomcat's published SHA-512 checksum, creates a dedicated `tomcat`
service account, and enables both the Docker and Tomcat systemd services.
Tomcat listens on port 8080; add an inbound security-group rule for that port
only if clients need access, and restrict the source to trusted networks. The
script does not expose the Docker daemon over the network.

To select another Tomcat 10.1.x release, edit the `TOMCAT_VERSION` default near
the top of the user-data script. For command-line launches, pass the same script
with `--user-data file://ec2-java25-tomcat-docker-user-data.sh`.

## Monitor ALB target health

Deploy [`alb-ec2-fast-health.yaml`](alb-ec2-fast-health.yaml) with an existing
VPC, at least two public subnets for the load balancer, private or public
instance subnets, and an AMI that serves the application:

```bash
aws cloudformation deploy \
  --template-file alb-ec2-fast-health.yaml \
  --stack-name fast-ec2-alb \
  --parameter-overrides \
    VpcId=vpc-0123456789abcdef0 \
    PublicSubnets=subnet-11111111,subnet-22222222 \
    InstanceSubnets=subnet-33333333,subnet-44444444 \
    ImageId=ami-0123456789abcdef0 \
    ApplicationPort=8080 \
    HealthCheckPath=/health
```

The template uses HTTP health checks every five seconds, two successes for
healthy status, two failures for unhealthy status, ELB-based Auto Scaling
health checks, and a 10-second deregistration delay by default.

Read the target group ARN from the stack output and pass it to the watcher:

```bash
TARGET_GROUP_ARN="$(aws cloudformation describe-stacks \
  --stack-name fast-ec2-alb \
  --query 'Stacks[0].Outputs[?OutputKey==`TargetGroupArn`].OutputValue' \
  --output text)"

./alb-target-health-watch.sh \
  --target-group-arn "$TARGET_GROUP_ARN" \
  --interval-seconds 5
```

The AWS identity needs `elasticloadbalancing:DescribeTargetHealth`.

## Install the EC2 memory check

Use the script as EC2 instance user data when the instance is launched:

```bash
aws ec2 run-instances \
  --image-id ami-0123456789abcdef0 \
  --instance-type t3.micro \
  --key-name my-key \
  --user-data file://ec2-memory-check-user-data.sh \
  # Add networking, IAM, security group, and other launch parameters.
```

The user-data script:

- Creates `/usr/local/sbin/ec2-memory-check.sh`
- Creates `ec2-memory-check.service`
- Enables `ec2-memory-check.timer`
- Logs checks to `/var/log/ec2-memory-check.log`

The timer starts checking seven days after boot and then every seven days of
uptime. The check reports `ALERT` at 80 percent memory usage or higher and
`OK` below that threshold. Root access is required because the script writes
under `/usr/local`, `/etc/systemd`, and `/var/log`.

The threshold is fixed in the script and can be changed at installation time by
editing the `threshold=80` line in
`ec2-memory-check-user-data.sh`.

## Clean up Spring Boot logs on EC2

Run [`spring-boot-log-cleanup.sh`](spring-boot-log-cleanup.sh) with the
application's log directory. It removes regular files named `*.log` or
`*.log.*` whose modification time is older than 15 days; use `--dry-run` to
preview the files first:

```bash
./spring-boot-log-cleanup.sh \
  --log-dir /var/log/my-spring-boot-app \
  --retention-days 15 \
  --dry-run
```

Omit `--dry-run` to delete the listed files. To run the cleanup daily at 02:00
with cron, add an entry like the following, adjusting the script and log paths
and running it as a user that can remove those logs:

```cron
0 2 * * * /path/to/spring-boot-log-cleanup.sh --log-dir /var/log/my-spring-boot-app --retention-days 15
```

## Check for request spikes

Before running the spike detector, replace the placeholders in
`request-spike-check.sh`:

```bash
CLOUD_DIMENSIONS=("Name=LoadBalancer,Value=app/REPLACE_WITH_LOAD_BALANCER")
K8S_NAMESPACE="REPLACE_WITH_K8S_METRIC_NAMESPACE"
K8S_METRIC="REPLACE_WITH_K8S_REQUEST_METRIC"
K8S_DIMENSIONS=("Name=ClusterName,Value=REPLACE_WITH_CLUSTER")
```

The cloud dimension should match the ALB dimension from the AWS
`AWS/ApplicationELB` `RequestCount` metric. The Kubernetes settings should match
a custom CloudWatch metric published by the cluster.

Run it with AWS credentials that allow `cloudwatch:GetMetricStatistics`:

```bash
./request-spike-check.sh
```

The script uses two completed, UTC-aligned two-hour windows. It reports `SPIKE`
when the increase is at least 100 requests and the latest sum is at least 1.5
times the previous sum.

## Run predeployment checks

`predeploy-check.sh` is a deployment gate; it validates existing inputs and
build state but does not deploy infrastructure.

It performs these checks:

1. Detects Maven or Gradle and runs `clean verify` or `clean build`
2. Requires at least one Java test report and at least one executed test
3. Queries SonarQube for a passing project quality gate
4. Finds an earlier successful GitHub Actions run for the configured workflow
   and branch
5. Calls CloudFormation template validation and summary APIs

Run it from the application checkout:

```bash
APP_DIR=/path/to/spring-boot-app \
CFN_TEMPLATE_FILE=infra/application.yaml \
SONAR_HOST_URL=https://sonarqube.example.com \
SONAR_TOKEN="$SONAR_TOKEN" \
SONAR_PROJECT_KEY=my-spring-boot-app \
PREVIOUS_BUILD_WORKFLOW="Build" \
PREVIOUS_BUILD_BRANCH=main \
GITHUB_REPOSITORY=owner/repository \
GITHUB_RUN_ID=123456 \
./predeploy-check.sh
```

In GitHub Actions, `GITHUB_REPOSITORY`, `GITHUB_RUN_ID`, `GITHUB_WORKFLOW`,
and `GITHUB_REF_NAME` are supplied automatically.

The runner needs:

- Maven/Gradle or their wrappers
- Java
- Python 3
- `curl`
- GitHub CLI (`gh`)
- AWS CLI (`aws`)
- AWS CloudFormation validation permission
- GitHub Actions-read permission
- SonarQube quality-gate-read permission

Store credentials in CI secrets or environment variables. No credential values
need to be committed to the repository.

See [`PREDEPLOY.md`](PREDEPLOY.md) for the original usage examples and deployment
details.
