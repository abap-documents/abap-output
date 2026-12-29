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

## 0.2.0

Add atomic recipient batches, validated queue recovery and explicit delivery receipts.

Use `mail_batch` with a separate stable ID for each recipient. Validate recipients against your application allowlist first. Persist `history( )` in a trusted, access-controlled store, then `restore` into a fresh instance under a lock. A snapshot contains sensitive attachments. Do not accept client-supplied snapshots. Call `confirm` only after verifying a delivery receipt. A remote call followed by a crash requires provider-side deduplication before retrying. Never infer delivery from acceptance.

### Optional durable worker

[worker/outbox.py](worker/outbox.py) is a separate Python integration for a trusted application host. It uses SQLite transactions, a server-supplied actor/destination allowlist, per-recipient delivery IDs and an append-only event history. STORE archives the payload in the same transaction. The mail helper assembles MIME with attachments; pass it the key of the job for a `Message-ID` that stays the same when a job is sent again. Bind MAIL, PRINT and DOWNLOAD to approved providers through the dispatch callback. Return False only for a definite rejection. Reconcile timeouts and abandoned claims with provider evidence before retrying. Serialize reconciliation with workers. Protect the database and backups, define retention and limit batch sizes for the host. This component has no public HTTP endpoint.

Run `python3 -m unittest discover -s worker`. See the test for the callback and receipt contract.

## 0.3.0

Create local MIME drafts and archive evidence from Studio project packages.

For trusted synthetic Studio ZIPs use `python3 worker/preview.py SO-4711-project.zip new-folder`. The destination must be new. This creates a local SQLite archive, event log and preview.eml with the available PDF, XML and Word files, up to 10 MiB together. It never sends mail. The MAIL entry remains accepted by a local writer and has no delivery receipt. Review attachments before any use. Do not process untrusted archives or production data with this demo.

## Document archive

From 0.5 `zabapdoc_cl_adoc_archive` and the local archive simulation are part of this package. They came unchanged from abap-document-archive, which is no longer needed. If abap-document-archive is installed in its own package, uninstall it before pulling 0.5, so that the class belongs to one package only. Calling code stays as it is.

Check a state transition with `zabapdoc_cl_adoc_archive=>transition` before recording an event. A draft can be approved, an approved or issued revision can be issued or cancelled. An empty result rejects the action. The class holds no data: versioning, retention and the event history are the caller's.

### Local simulation (Python 3.11+, SQLite 3.38+)

[worker/archive.py](worker/archive.py) is a single-operator archive for local use. Use a private database and synthetic files only. The actor is supplied by the caller. Database administrators can change the database. This is a local audit trail without authentication, legal retention guarantees or provider delivery. An issue records release of bytes to the caller. Repeating it reissues the same revision. Cancel before purge. Retention blocks early purge and events survive removal.

```python
from archive import Archive
from pathlib import Path
from preview import prepare

a = Archive("demo.db")
rev, sha = a.store("I42", Path("studio.zip").read_bytes(), "author")
a.record("I42", rev, sha, "reviewer", "approve")
with open("issued.zip","xb") as f:
    f.write(a.record("I42", rev, sha, "operator", "issue"))
prepare("issued.zip", "preview-folder")
a.export("I42", rev, sha, "evidence.zip")
a.db.close()
```

Run it from `worker/`, or add that folder to PYTHONPATH. `python3 -m unittest discover -s worker` covers the archive as well.
