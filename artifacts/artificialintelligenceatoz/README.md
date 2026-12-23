# FastAPI gateway to a gRPC microservice

This example exposes an HTTP inventory API backed by an asynchronous gRPC
service. The gateway checks stock for a SKU, forwards the request to gRPC, and
maps service errors to HTTP status codes. The sample gRPC server uses an
in-memory stock map so the example can run without external services.

## Run with Docker Compose

```sh
docker compose up --build
```

In another terminal:

```sh
curl 'http://localhost:8000/v1/inventory/SKU-RED-CHAIR?quantity=3'
```

The sample service returns stock for `SKU-RED-CHAIR` and `SKU-BLUE-DESK`.
Unknown SKUs return HTTP 404. `/healthz` checks that the HTTP gateway is
running; it does not assert that the gRPC service is reachable.

## Run locally

Requires Python 3.10+ and `pip`.

```sh
python -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
python -m grpc_tools.protoc -I. --python_out=. --grpc_python_out=. app/inventory.proto
```

Start the gRPC service in one terminal:

```sh
python -m examples.inventory_service
```

Start the FastAPI gateway in another:

```sh
uvicorn app.main:app --reload
```

Set `INVENTORY_GRPC_TARGET` to the gRPC host and port when it is not
`localhost:50051`. Run the integration tests with `pytest`.
