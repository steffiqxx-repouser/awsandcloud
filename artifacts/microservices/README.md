# Microservices

A collection of Java/Spring Boot projects exploring microservice architectures and related backend patterns. Each project is an independent Maven application; there is no root-level aggregator build.

## Projects

| Directory | Purpose / components |
| --- | --- |
| [`atm-cqrs/`](atm-cqrs/) | ATM account example using CQRS: an account command service publishes account events through an outbox, and an account query service consumes events to maintain a read model. Uses Kafka and PostgreSQL. |
| [`document-platform/`](document-platform/) | Document-processing services: document upload and persistence, event-driven indexing with Kafka and OpenSearch, malware scanning (including a ClamAV scanner), and a notification service. PostgreSQL is used by several services. |
| [`hospital-system/`](hospital-system/) | Hospital example with an appointment service and gateway, alongside a separate hospital monolith for comparison. |
| [`RegistryAuditManagementsystem/`](RegistryAuditManagementsystem/) | Registry/employee management application built with Spring MVC and JPA, with PostgreSQL configuration and a rate-limiting filter/service. |
| [`audit-report-app/`](audit-report-app/) | Spring MVC and Thymeleaf audit-report application with Spring Security, JPA, and MariaDB. |

## Technology

- Java (projects currently target Java 25)
- Spring Boot and Spring Data JPA
- Maven; each application includes the Maven Wrapper (`mvnw` / `mvnw.cmd`)
- PostgreSQL and MariaDB, depending on the project
- Kafka and OpenSearch in the document platform; Kafka in the ATM CQRS example

## Prerequisites

- JDK 25
- Docker or locally running instances of any external services required by the application you want to run (for example, PostgreSQL, MariaDB, Kafka, or OpenSearch)

Check the selected project's `pom.xml` and `src/main/resources/application.properties` or `application.yml` for its exact dependencies and configuration. This repository does not currently provide a shared environment setup or root-level orchestration file.

## Build and test

Run Maven commands from an individual application directory. For example:

```bash
cd atm-cqrs/account-command-service
./mvnw test
./mvnw package
```

On Windows, use `mvnw.cmd` instead. To work with another application, change into its directory (for example, `document-platform/document-service` or `hospital-system/appointment-service`) and run the same commands. Some tests or application startup paths may require their configured external services.

## Run an application

From the chosen application's directory, use the Maven Wrapper:

```bash
./mvnw spring-boot:run
```

Configure database, Kafka, OpenSearch, and other service connections using that application's configuration files before starting it. The services are separate applications and may need to be started independently.

## API examples

Each Maven application directory contains a `postman_collection.json` that can be imported into Postman and a `curl-commands.cmd` with Windows Command Prompt one-liners. The examples use the configured server port where one is specified and otherwise use Spring Boot's default port, `8080`. Update sample IDs and payloads to match your local data. Event-driven services without HTTP routes have an empty collection and a note in the curl file.

## Repository layout

```text
.
├── RegistryAuditManagementsystem/
├── atm-cqrs/
│   ├── account-command-service/
│   └── account-query-service/
├── audit-report-app/
├── document-platform/
│   ├── document-service/
│   ├── indexing-service/
│   ├── malware-service/
│   └── notification-service/
└── hospital-system/
    ├── appointment-service/
    ├── hospital-gateway/
    └── hospital-monolith/
```

## Notes

- Build and run each service from its own directory; Maven Wrapper scripts are included in the projects.
- Service ports, credentials, and infrastructure settings are defined in the corresponding application configuration and may need to be supplied locally.
- No license is currently specified in the repository.
