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
