CLASS lcl_transport DEFINITION FINAL INHERITING FROM zabapdoc_cl_adoc_output.
  PROTECTED SECTION.
    METHODS deliver REDEFINITION.
ENDCLASS.
CLASS lcl_transport IMPLEMENTATION.
  METHOD deliver.
    IF request-destination = `offline`.
      error = `No connection`.
    ENDIF.
  ENDMETHOD.
ENDCLASS.
CLASS ltcl_test DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.
  PRIVATE SECTION.
    METHODS batch FOR TESTING.
ENDCLASS.
CLASS ltcl_test IMPLEMENTATION.
  METHOD batch.
    DATA(q) = NEW lcl_transport( ).
    DATA(req) = VALUE zabapdoc_cl_adoc_output=>ty_request( id = `1` channel = `MAIL` destination = `offline` html = `test` ).
    cl_abap_unit_assert=>assert_true( q->enqueue( req ) ).
    cl_abap_unit_assert=>assert_false( q->enqueue( req ) ).
    req-id = `2`.
    req-destination = `user@example.invalid`.
    cl_abap_unit_assert=>assert_true( q->enqueue( req ) ).
    DO 4 TIMES.
      q->dispatch( retry_failed = abap_true ).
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
    restart->dispatch( retry_failed = abap_true ).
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
      files = VALUE #( ( name = `order.pdf` mime = |application/pdf\r\nBcc: other@example.invalid| content = `25504446` ) ) ).
    cl_abap_unit_assert=>assert_false( q->enqueue( req ) ).
    req-files[ 1 ]-mime = |application/pdf\nX-Other: 1|.
    cl_abap_unit_assert=>assert_false( q->enqueue( req ) ).
    req-files[ 1 ]-mime = `application/pdf`.
    cl_abap_unit_assert=>assert_true( q->enqueue( req ) ).
  ENDMETHOD.
ENDCLASS.
