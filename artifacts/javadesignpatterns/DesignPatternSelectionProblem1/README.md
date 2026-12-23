# A4 Printer Adapter

## Problem

The existing printer accepts only A3 and A5 paper. A client needs to submit
documents using the A4 printing interface without changing the printer.

## Pattern: Adapter

`A4PrinterAdapter` implements the client's `Printer` interface and wraps the
legacy printer. For A4 requests, it sends the job to the legacy printer on A3
media at 100% scale. The printed content keeps its original A4 size, with
unused space around it on the A3 sheet. A3 and A5 requests continue to go
directly to the legacy printer.

```text
Client -> Printer (A4PrinterAdapter) -> LegacyPrinter -> A3/A5 media
```

The demo simulates the driver by reporting the requested size, loaded media,
and scale. A real driver could use those same values to configure its print
job.

## Run

Requires JDK 17 or newer and Maven:

```bash
mvn test
mvn package
java -cp target/classes com.example.pattern.Main
```

The demo prints an A4 request adapted to A3 media at 100% scale, followed by
an A5 request printed natively.
