# Kafka to RabbitMQ bridge

This Spring Boot microservice forwards records from Kafka to RabbitMQ and only acknowledges a Kafka
record after RabbitMQ has:

1. accepted the publish (publisher confirm);
2. confirmed the positive broker acknowledgement; and
3. not been returned because the route was unroutable.

RabbitMQ messages are persistent and carry `x-kafka-topic`, `x-kafka-partition`, and
`x-kafka-offset` headers plus a correlation id derived from those values. The Kafka offset is
therefore committed only after successful RabbitMQ acceptance.

This is an at-least-once bridge. If the process crashes after RabbitMQ confirms a publish but before
the Kafka offset is committed, the record will be redelivered and RabbitMQ will receive it again.
The receiving RabbitMQ consumer should use the Kafka source identity as an idempotency/deduplication
key. RabbitMQ will otherwise retain it. Kafka remains the retry source; publishes that fail, time out,
or are returned are not acknowledged and are retried.

No Kafka or RabbitMQ instances are required for local compilation/tests. Broker endpoints are
temporary hardcoded defaults in `application.properties`:

```text
Kafka: localhost:9092
RabbitMQ: localhost:5672
source topic: source-topic
exchange: destination.exchange
routing key: destination
```

Run with:

```shell
mvn spring-boot:run
```

At runtime, RabbitMQ must have the destination exchange and a bound destination queue. The
application uses the `destination.exchange/destination` route and mandatory publishing.
