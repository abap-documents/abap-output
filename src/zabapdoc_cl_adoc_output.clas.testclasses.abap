CLASS lcl_transport DEFINITION FINAL INHERITING FROM zabapdoc_cl_adoc_output.
  PROTECTED SECTION.
    METHODS deliver REDEFINITION.
ENDCLASS.
CLASS lcl_transport IMPLEMENTATION.
  METHOD deliver.
    CASE request-destination.
      WHEN `offline`.
        error = `No connection`.
      WHEN `broken`.
        " an adapter that raises instead of returning a message
        RAISE EXCEPTION TYPE cx_sy_zerodivide.
    ENDCASE.
  ENDMETHOD.
ENDCLASS.
CLASS ltcl_test DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.
  PRIVATE SECTION.
    METHODS batch FOR TESTING.
ENDCLASS.
CLASS ltcl_test IMPLEMENTATION.
  METHOD batch.
    DATA(q) = NEW lcl_transport( ).
    DATA(req) = VALUE zabapdoc_cl_adoc_output=>ty_request(
      id = `1` channel = `MAIL` destination = `offline` html = `test` ).
    cl_abap_unit_assert=>assert_true( q->enqueue( req ) ).
    cl_abap_unit_assert=>assert_false( q->enqueue( req ) ).
    req-id = `2`.
    req-destination = `user@example.invalid`.
    cl_abap_unit_assert=>assert_true( q->enqueue( req ) ).
    DO 4 TIMES.
      q->dispatch( abap_true ).
    ENDDO.
    DATA(jobs) = q->history( ).
    cl_abap_unit_assert=>assert_equals( act = jobs[ 1 ]-attempts exp = 3 ).
    cl_abap_unit_assert=>assert_equals( act = jobs[ 2 ]-attempts exp = 1 ).
    cl_abap_unit_assert=>assert_equals( act = jobs[ 2 ]-state exp = `ACCEPTED` ).
  ENDMETHOD.
ENDCLASS.

CLASS ltcl_receipts DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.
  PRIVATE SECTION.
    METHODS receipts FOR TESTING.
ENDCLASS.
CLASS ltcl_receipts IMPLEMENTATION.
  METHOD receipts.
    DATA(q) = NEW lcl_transport( ).
    DATA(mail) = VALUE zabapdoc_cl_adoc_output=>ty_request( channel = `MAIL` html = `Hi` ).
    DATA(to) = VALUE zabapdoc_cl_adoc_output=>ty_recipients( ( id = `1` address = `a@example.invalid` )
      ( id = `1` address = `b@example.invalid` ) ).
    cl_abap_unit_assert=>assert_false( q->mail_batch( request = mail recipients = to ) ).
    cl_abap_unit_assert=>assert_initial( q->history( ) ).
    to[ 2 ]-id = `2`.
    cl_abap_unit_assert=>assert_true( q->mail_batch( request = mail recipients = to ) ).
    q->dispatch( ).
    DATA(restart) = NEW lcl_transport( ).
    cl_abap_unit_assert=>assert_true( restart->restore( q->history( ) ) ).
    cl_abap_unit_assert=>assert_true( restart->confirm( id = `2` receipt = `ACK42` ) ).
    restart->dispatch( abap_true ).
    DATA(log) = restart->history( ).
    cl_abap_unit_assert=>assert_equals( act = log[ 2 ]-state exp = `DELIVERED` ).
    cl_abap_unit_assert=>assert_equals( act = log[ 1 ]-attempts exp = 1 ).
  ENDMETHOD.
ENDCLASS.

CLASS ltcl_headers DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.
  PRIVATE SECTION.
    METHODS mime_line_break FOR TESTING.
ENDCLASS.
CLASS ltcl_headers IMPLEMENTATION.
  METHOD mime_line_break.
    " the type of a file becomes a header of the message, as its name does
    DATA(q) = NEW lcl_transport( ).
    DATA(req) = VALUE zabapdoc_cl_adoc_output=>ty_request(
      id = `1` channel = `MAIL` destination = `user@example.invalid` html = `Hi`
      files = VALUE #(
        ( name = `order.pdf` mime = |application/pdf\r\nBcc: other@example.invalid| content = `25504446` ) ) ).
    cl_abap_unit_assert=>assert_false( q->enqueue( req ) ).
    req-files[ 1 ]-mime = |application/pdf\nX-Other: 1|.
    cl_abap_unit_assert=>assert_false( q->enqueue( req ) ).
    req-files[ 1 ]-mime = `application/pdf`.
    cl_abap_unit_assert=>assert_true( q->enqueue( req ) ).
  ENDMETHOD.
ENDCLASS.

CLASS ltcl_refused DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.
  PRIVATE SECTION.
    METHODS requests FOR TESTING.
    METHODS names FOR TESTING.
    METHODS mail_address FOR TESTING.
    METHODS snapshot_messages FOR TESTING.
    METHODS recipients FOR TESTING.
    METHODS snapshots FOR TESTING.
    METHODS receipts FOR TESTING.
    METHODS exception FOR TESTING.
ENDCLASS.
CLASS ltcl_refused IMPLEMENTATION.
  METHOD requests.
    DATA(q) = NEW lcl_transport( ).
    DATA(good) = VALUE zabapdoc_cl_adoc_output=>ty_request(
      id          = `1`
      channel     = `STORE`
      destination = `archive`
      files       = VALUE #( ( name = `order.pdf` mime = `application/pdf` content = `25504446` ) ) ).
    DATA(req) = good.
    CLEAR req-id.
    cl_abap_unit_assert=>assert_false( q->enqueue( req ) ).
    req = good.
    CLEAR req-destination.
    cl_abap_unit_assert=>assert_false( q->enqueue( req ) ).
    req = good.
    req-channel = `FAX`.
    cl_abap_unit_assert=>assert_false( q->enqueue( req ) ).
    " only a mail can do without a file, and only if it has a text
    req = good.
    req-html = `Hi`.
    CLEAR req-files.
    cl_abap_unit_assert=>assert_false( q->enqueue( req ) ).
    req-channel = `MAIL`.
    CLEAR req-html.
    cl_abap_unit_assert=>assert_false( q->enqueue( req ) ).
    req = good.
    req-subject = |Order\nBcc: other@example.invalid|.
    cl_abap_unit_assert=>assert_false( q->enqueue( req ) ).
    req = good.
    req-files[ 1 ]-name = `../order.pdf`.
    cl_abap_unit_assert=>assert_false( q->enqueue( req ) ).
    req = good.
    CLEAR req-files[ 1 ]-content.
    cl_abap_unit_assert=>assert_false( q->enqueue( req ) ).
    cl_abap_unit_assert=>assert_initial( q->history( ) ).
    cl_abap_unit_assert=>assert_true( q->enqueue( good ) ).
  ENDMETHOD.

  METHOD names.
    DATA(q) = NEW lcl_transport( ).
    DATA(req) = VALUE zabapdoc_cl_adoc_output=>ty_request(
      id          = `1`
      channel     = `STORE`
      destination = `archive`
      files       = VALUE #( ( name = `..` mime = `application/pdf` content = `25504446` ) ) ).
    " the names of the folder itself and of the one above it
    cl_abap_unit_assert=>assert_false( q->enqueue( req ) ).
    req-files[ 1 ]-name = `.`.
    cl_abap_unit_assert=>assert_false( q->enqueue( req ) ).
    req-files[ 1 ]-name = `..order.pdf`.
    " the ID goes into the names and the log of the destination
    req-id = |1\n2|.
    cl_abap_unit_assert=>assert_false( q->enqueue( req ) ).
    req-id = |1\r|.
    cl_abap_unit_assert=>assert_false( q->enqueue( req ) ).
    req-id = `1`.
    cl_abap_unit_assert=>assert_true( q->enqueue( req ) ).
  ENDMETHOD.

  METHOD mail_address.
    DATA(q) = NEW lcl_transport( ).
    DATA(req) = VALUE zabapdoc_cl_adoc_output=>ty_request(
      id          = `1`
      channel     = `MAIL`
      destination = `a@example.invalid;b@example.invalid`
      html        = `Hi` ).
    " two recipients in one job: neither the state nor a receipt tells who has got it
    cl_abap_unit_assert=>assert_false( q->enqueue( req ) ).
    req-destination = `a@example.invalid, b@example.invalid`.
    cl_abap_unit_assert=>assert_false( q->enqueue( req ) ).
    " a name the adapter knows, such as a distribution list, is no address
    req-destination = `SALES, NORTH`.
    cl_abap_unit_assert=>assert_true( q->enqueue( req ) ).
  ENDMETHOD.

  METHOD snapshot_messages.
    DATA(q) = NEW lcl_transport( ).
    DATA(jobs) = VALUE zabapdoc_cl_adoc_output=>ty_jobs( (
      request  = VALUE #(
        id          = `1`
        channel     = `MAIL`
        destination = `a@example.invalid`
        html        = `Hi` )
      attempts = 1
      state    = `FAILED` ) ).
    " a failed job has the message of its failure
    cl_abap_unit_assert=>assert_false( q->restore( jobs ) ).
    " an accepted one and a queued one have none
    jobs[ 1 ]-state = `ACCEPTED`.
    jobs[ 1 ]-message = `No connection`.
    cl_abap_unit_assert=>assert_false( q->restore( jobs ) ).
    jobs[ 1 ]-state = `QUEUED`.
    jobs[ 1 ]-attempts = 0.
    cl_abap_unit_assert=>assert_false( q->restore( jobs ) ).
    jobs[ 1 ]-state = `FAILED`.
    jobs[ 1 ]-attempts = 1.
    cl_abap_unit_assert=>assert_true( q->restore( jobs ) ).
  ENDMETHOD.

  METHOD recipients.
    DATA(q) = NEW lcl_transport( ).
    DATA(mail) = VALUE zabapdoc_cl_adoc_output=>ty_request( channel = `MAIL` html = `Hi` ).
    DATA(to) = VALUE zabapdoc_cl_adoc_output=>ty_recipients(
      ( id = `1` address = `a@example.invalid` )
      ( id = `2` address = `b@example.invalid,c@example.invalid` ) ).
    cl_abap_unit_assert=>assert_false( q->mail_batch( request = mail recipients = to ) ).
    to[ 2 ]-address = `no address`.
    cl_abap_unit_assert=>assert_false( q->mail_batch( request = mail recipients = to ) ).
    CLEAR to.
    cl_abap_unit_assert=>assert_false( q->mail_batch( request = mail recipients = to ) ).
    cl_abap_unit_assert=>assert_initial( q->history( ) ).
  ENDMETHOD.

  METHOD snapshots.
    DATA(q) = NEW lcl_transport( ).
    DATA(req) = VALUE zabapdoc_cl_adoc_output=>ty_request(
      id          = `1`
      channel     = `MAIL`
      destination = `a@example.invalid`
      html        = `Hi` ).
    DATA(jobs) = VALUE zabapdoc_cl_adoc_output=>ty_jobs( ( request = req state = `QUEUED` attempts = 1 ) ).
    cl_abap_unit_assert=>assert_false( q->restore( jobs ) ).
    jobs[ 1 ]-state = `DELIVERED`.
    cl_abap_unit_assert=>assert_false( q->restore( jobs ) ).
    jobs[ 1 ]-state = `UNKNOWN`.
    cl_abap_unit_assert=>assert_false( q->restore( jobs ) ).
    jobs[ 1 ]-state = `ACCEPTED`.
    jobs[ 1 ]-attempts = 4.
    cl_abap_unit_assert=>assert_false( q->restore( jobs ) ).
    " a second job with the same ID: the first one does not stay behind
    jobs[ 1 ]-attempts = 1.
    DATA(twin) = jobs[ 1 ].
    INSERT twin INTO TABLE jobs.
    cl_abap_unit_assert=>assert_false( q->restore( jobs ) ).
    cl_abap_unit_assert=>assert_initial( q->history( ) ).
    DELETE jobs INDEX 2.
    cl_abap_unit_assert=>assert_true( q->restore( jobs ) ).
    " the queue is no longer empty
    cl_abap_unit_assert=>assert_false( q->restore( jobs ) ).
  ENDMETHOD.

  METHOD receipts.
    DATA(q) = NEW lcl_transport( ).
    cl_abap_unit_assert=>assert_true( q->enqueue( VALUE #(
      id          = `1`
      channel     = `MAIL`
      destination = `a@example.invalid`
      html        = `Hi` ) ) ).
    cl_abap_unit_assert=>assert_false( q->confirm( id = `1` receipt = `ACK` ) ).
    q->dispatch( ).
    cl_abap_unit_assert=>assert_false( q->confirm( id = `1` receipt = `` ) ).
    cl_abap_unit_assert=>assert_false( q->confirm( id = `2` receipt = `ACK` ) ).
    cl_abap_unit_assert=>assert_true( q->confirm( id = `1` receipt = `ACK` ) ).
    cl_abap_unit_assert=>assert_false( q->confirm( id = `1` receipt = `ACK` ) ).
  ENDMETHOD.

  METHOD exception.
    DATA(q) = NEW lcl_transport( ).
    cl_abap_unit_assert=>assert_true( q->enqueue( VALUE #(
      id          = `1`
      channel     = `MAIL`
      destination = `broken`
      html        = `Hi` ) ) ).
    q->dispatch( ).
    " a failed job is only repeated on request
    q->dispatch( ).
    DATA(jobs) = q->history( ).
    cl_abap_unit_assert=>assert_equals( act = jobs[ 1 ]-state exp = `FAILED` ).
    cl_abap_unit_assert=>assert_equals( act = jobs[ 1 ]-attempts exp = 1 ).
    cl_abap_unit_assert=>assert_not_initial( jobs[ 1 ]-message ).
  ENDMETHOD.
ENDCLASS.
