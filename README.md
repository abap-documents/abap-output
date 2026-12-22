# abap-output

Delivery queue and output adapters.

## Installation

No other document library is required.

Install this repository in its own package. Run `npm ci && npm test` for Standard and Cloud syntax and transpiled unit tests. CI also checks a downport. SAP activation, output devices and live services remain unverified.

## Dispatch

Subclass `zabapdoc_cl_adoc_output` and implement `deliver`. A blank result records acceptance. A message or a caught exception records failure. A separate ID is required for every destination. Use one job per recipient and a stable business ID. Check `enqueue` before dispatch. The queue lives in the instance and is limited to 1000 jobs and 10 MiB of files per job. Use a smaller business-specific batch size and persistent idempotency keys at the destination.

```abap
DATA(accepted) = queue->enqueue( VALUE #( id = `ORDER-42-PDF`
  channel = `MAIL` destination = `reader@example.invalid`
  subject = `Your order` html = files-html
  files = VALUE #( ( name = `order.pdf` mime = `application/pdf` content = files-pdf ) ) ) ).
IF accepted = abap_true.
  queue->dispatch( ).
  DATA(log) = queue->history( ).
ENDIF.
```

`dispatch( retry_failed = abap_true )` retries only failed deliveries alongside new work, with three total attempts per job. Acceptance does not guarantee delivery. Handle commits, authorizations and final delivery confirmation in the application. The core has no network access. The [Standard ABAP example](examples/standard.abap) is deliberately outside src. Validate and adapt it on the target system.
