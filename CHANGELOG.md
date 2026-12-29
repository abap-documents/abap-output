# Changes

## 0.5.1

- `worker/outbox.py`: `submit` refuses a mail address with a character outside ASCII (`jürgen@example.com`) or an empty part (`a@b..com`). Such a job was accepted, and the message had an encoded address in its `To` header that no provider can deliver. Write an international domain in its ASCII form (`xn--...`).
- `worker/outbox.py`: the message of `mail` has the `Date` header every mail needs. Pass the key of the job as fourth argument to give each attempt the same `Message-ID`, so that a mailbox can recognize a message sent twice.
- `examples/standard.abap`: an attachment keeps its file name and extension, it arrived as a `.BIN` file. A subject of more than 50 characters is no longer cut.

## 0.5.0

Include the document archive: `zabapdoc_cl_adoc_archive` and the local simulation `worker/archive.py` move here unchanged from abap-document-archive 0.1.0. Migration: remove that package before pulling this release. Calling code needs no change.

Fixes:

- `enqueue` refuses a file whose `mime` holds a line break. The type becomes a header of the message, as the name and the subject do, and a line break in it could add a header.
- `enqueue` refuses a mail with several addresses in its destination (`a@example.com;b@example.com`), as `mail_batch` does: neither the state nor a receipt of the job could tell them apart. It also refuses an ID with a line break and the file names `.` and `..`. A destination without `@`, such as a distribution list the adapter knows, is taken as before.
- `restore` refuses a snapshot that `history` cannot have written: a failed job without a message, and a queued or accepted one with a message.
- `worker/outbox.py`: a job whose adapter returns neither `True` nor `False` is `uncertain`, with the type of the answer in its log, and waits for `reconcile`. It stayed in `sending` without an entry.
- `worker/archive.py`: an `export` that is refused (unknown version, wrong digest) no longer leaves an empty ZIP behind that blocks the next attempt.
- `worker/preview.py`: a package whose number the outbox refuses as a file name (it starts with `-` or `.`, or is no text) is refused before the target folder is created. The same holds for a package whose documents together exceed the 10 MiB of the outbox.
- `worker/outbox.py`: `submit` refuses a subject with any line boundary of Unicode (for example a vertical tab or U+2028), not only CR and LF. The mail library refuses such a header, so the job was accepted but could never be sent. A file type outside ASCII is refused as well.
- `examples/standard.abap`: the recipient is converted to the type of the address parameter.

## 0.4.0

Accept Studio packages with up to 64 entries and 64 MB expanded size in the local preview.

## 0.3.0

Create local MIME drafts and archive evidence from Studio project packages.

## 0.2.0

Add atomic recipient batches, validated queue recovery and explicit delivery receipts.

## 0.1.0

Delivery queue and output adapters. Initial release with synthetic tests.
