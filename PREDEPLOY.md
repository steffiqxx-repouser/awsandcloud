# Spring Boot predeployment checks

`predeploy-check.sh` runs build and test checks for a Maven or Gradle Spring Boot
project, requires a passing SonarQube quality gate, confirms an earlier
successful GitHub Actions run, and validates a CloudFormation template. It is a
gate only; it does not deploy a stack or change ELB/Auto Scaling resources.

Run it from the application checkout (or set `APP_DIR` to that checkout):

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

`CFN_TEMPLATE_FILE` is resolved relative to `APP_DIR` when it is not absolute.
In GitHub Actions, `GITHUB_REPOSITORY`, `GITHUB_RUN_ID`, `GITHUB_WORKFLOW`, and
`GITHUB_REF_NAME` are provided automatically. `PREVIOUS_BUILD_WORKFLOW` and
`PREVIOUS_BUILD_BRANCH` can override the workflow and branch used to find the
prior successful run. The workflow token must be able to read Actions runs.

The runner needs Java and the project's Maven/Gradle build tool or wrapper,
Python 3, `curl`, GitHub CLI (`gh`), and AWS CLI (`aws`). AWS credentials must
allow CloudFormation template validation and summary retrieval. The SonarQube
token needs permission to read the project's quality gate. Keep tokens in
secrets, not in the repository.

## Fast EC2 load balancer health checks

`alb-ec2-fast-health.yaml` is a CloudFormation example for an Application Load
Balancer and EC2 Auto Scaling group. It probes targets every five seconds and
marks a target unhealthy after two failed checks. The Auto Scaling group uses
ELB health, so it replaces instances that remain unhealthy after the configured
startup grace period. Terminating instances are deregistered with a default
10-second connection-draining delay; adjust `DeregistrationDelaySeconds` if
your requests need more time to finish.

Deploy it with an AMI that already runs the application on `ApplicationPort`
and serves `HealthCheckPath`. Provide an existing VPC, at least two public
subnets for the ALB, and instance subnets in that VPC (private subnets are
recommended). For example:

```bash
aws cloudformation deploy \
  --template-file alb-ec2-fast-health.yaml \
  --stack-name fast-ec2-alb \
  --parameter-overrides \
    VpcId=vpc-0123456789abcdef0 \
    PublicSubnets=subnet-11111111,subnet-22222222 \
    InstanceSubnets=subnet-33333333,subnet-44444444 \
    ImageId=ami-0123456789abcdef0
```

Monitor registered target health in real time with the stack's `TargetGroupArn`
output. The watcher requires AWS CLI credentials with
`elasticloadbalancing:DescribeTargetHealth`:

```bash
./alb-target-health-watch.sh --target-group-arn "$TARGET_GROUP_ARN"
```

The watcher reports each target's current state, including `initial`, `healthy`,
`unhealthy`, and `draining`; it observes health only and does not deregister
targets itself.
