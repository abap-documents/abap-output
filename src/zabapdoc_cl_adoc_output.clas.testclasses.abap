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
    DATA q TYPE REF TO lcl_transport.
    CREATE OBJECT q TYPE lcl_transport.
    DATA temp1 TYPE zabapdoc_cl_adoc_output=>ty_request.
    CLEAR temp1.
    temp1-id = `1`.
    temp1-channel = `MAIL`.
    temp1-destination = `offline`.
    temp1-html = `test`.
    DATA req LIKE temp1.
    req = temp1.
    cl_abap_unit_assert=>assert_true( q->enqueue( req ) ).
    cl_abap_unit_assert=>assert_false( q->enqueue( req ) ).
    req-id = `2`.
    req-destination = `user@example.invalid`.
    cl_abap_unit_assert=>assert_true( q->enqueue( req ) ).
    DO 4 TIMES.
      q->dispatch( abap_true ).
    ENDDO.
    DATA jobs TYPE zabapdoc_cl_adoc_output=>ty_jobs.
    jobs = q->history( ).
    FIELD-SYMBOLS <temp2> LIKE LINE OF jobs.
    DATA temp3 LIKE sy-tabix.
    temp3 = sy-tabix.
    READ TABLE jobs INDEX 1 ASSIGNING <temp2>.
    sy-tabix = temp3.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( act = <temp2>-attempts exp = 3 ).
    FIELD-SYMBOLS <temp4> LIKE LINE OF jobs.
    DATA temp5 LIKE sy-tabix.
    temp5 = sy-tabix.
    READ TABLE jobs INDEX 2 ASSIGNING <temp4>.
    sy-tabix = temp5.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( act = <temp4>-attempts exp = 1 ).
    FIELD-SYMBOLS <temp6> LIKE LINE OF jobs.
    DATA temp7 LIKE sy-tabix.
    temp7 = sy-tabix.
    READ TABLE jobs INDEX 2 ASSIGNING <temp6>.
    sy-tabix = temp7.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( act = <temp6>-state exp = `ACCEPTED` ).
  ENDMETHOD.
ENDCLASS.

CLASS ltcl_receipts DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.
  PRIVATE SECTION.
    METHODS receipts FOR TESTING.
ENDCLASS.
CLASS ltcl_receipts IMPLEMENTATION.
  METHOD receipts.
    DATA q TYPE REF TO lcl_transport.
    CREATE OBJECT q TYPE lcl_transport.
    DATA temp8 TYPE zabapdoc_cl_adoc_output=>ty_request.
    CLEAR temp8.
    temp8-channel = `MAIL`.
    temp8-html = `Hi`.
    DATA mail LIKE temp8.
    mail = temp8.
    DATA temp9 TYPE zabapdoc_cl_adoc_output=>ty_recipients.
    CLEAR temp9.
    DATA temp10 LIKE LINE OF temp9.
    temp10-id = `1`.
    temp10-address = `a@example.invalid`.
    INSERT temp10 INTO TABLE temp9.
    temp10-id = `1`.
    temp10-address = `b@example.invalid`.
    INSERT temp10 INTO TABLE temp9.
    DATA to LIKE temp9.
    to = temp9.
    cl_abap_unit_assert=>assert_false( q->mail_batch( request = mail recipients = to ) ).
    cl_abap_unit_assert=>assert_initial( q->history( ) ).
    FIELD-SYMBOLS <temp11> LIKE LINE OF to.
    DATA temp12 LIKE sy-tabix.
    temp12 = sy-tabix.
    READ TABLE to INDEX 2 ASSIGNING <temp11>.
    sy-tabix = temp12.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    <temp11>-id = `2`.
    cl_abap_unit_assert=>assert_true( q->mail_batch( request = mail recipients = to ) ).
    q->dispatch( ).
    DATA restart TYPE REF TO lcl_transport.
    CREATE OBJECT restart TYPE lcl_transport.
    cl_abap_unit_assert=>assert_true( restart->restore( q->history( ) ) ).
    cl_abap_unit_assert=>assert_true( restart->confirm( id = `2` receipt = `ACK42` ) ).
    restart->dispatch( abap_true ).
    DATA log TYPE zabapdoc_cl_adoc_output=>ty_jobs.
    log = restart->history( ).
    FIELD-SYMBOLS <temp13> LIKE LINE OF log.
    DATA temp14 LIKE sy-tabix.
    temp14 = sy-tabix.
    READ TABLE log INDEX 2 ASSIGNING <temp13>.
    sy-tabix = temp14.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( act = <temp13>-state exp = `DELIVERED` ).
    FIELD-SYMBOLS <temp15> LIKE LINE OF log.
    DATA temp16 LIKE sy-tabix.
    temp16 = sy-tabix.
    READ TABLE log INDEX 1 ASSIGNING <temp15>.
    sy-tabix = temp16.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( act = <temp15>-attempts exp = 1 ).
  ENDMETHOD.
ENDCLASS.

CLASS ltcl_headers DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.
  PRIVATE SECTION.
    METHODS mime_line_break FOR TESTING.
ENDCLASS.
CLASS ltcl_headers IMPLEMENTATION.
  METHOD mime_line_break.
    " the type of a file becomes a header of the message, as its name does
    DATA q TYPE REF TO lcl_transport.
    CREATE OBJECT q TYPE lcl_transport.
    DATA temp17 TYPE zabapdoc_cl_adoc_output=>ty_request.
    CLEAR temp17.
    temp17-id = `1`.
    temp17-channel = `MAIL`.
    temp17-destination = `user@example.invalid`.
    temp17-html = `Hi`.
    DATA temp1 TYPE zabapdoc_cl_adoc_output=>ty_files.
    CLEAR temp1.
    DATA temp2 LIKE LINE OF temp1.
    temp2-name = `order.pdf`.
    temp2-mime = |application/pdf\r\nBcc: other@example.invalid|.
    temp2-content = `25504446`.
    INSERT temp2 INTO TABLE temp1.
    temp17-files = temp1.
    DATA req LIKE temp17.
    req = temp17.
    cl_abap_unit_assert=>assert_false( q->enqueue( req ) ).
    FIELD-SYMBOLS <temp18> LIKE LINE OF req-files.
    DATA temp19 LIKE sy-tabix.
    temp19 = sy-tabix.
    READ TABLE req-files INDEX 1 ASSIGNING <temp18>.
    sy-tabix = temp19.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    <temp18>-mime = |application/pdf\nX-Other: 1|.
    cl_abap_unit_assert=>assert_false( q->enqueue( req ) ).
    FIELD-SYMBOLS <temp20> LIKE LINE OF req-files.
    DATA temp21 LIKE sy-tabix.
    temp21 = sy-tabix.
    READ TABLE req-files INDEX 1 ASSIGNING <temp20>.
    sy-tabix = temp21.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    <temp20>-mime = `application/pdf`.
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
    DATA q TYPE REF TO lcl_transport.
    CREATE OBJECT q TYPE lcl_transport.
    DATA temp22 TYPE zabapdoc_cl_adoc_output=>ty_request.
    CLEAR temp22.
    temp22-id = `1`.
    temp22-channel = `STORE`.
    temp22-destination = `archive`.
    DATA temp3 TYPE zabapdoc_cl_adoc_output=>ty_files.
    CLEAR temp3.
    DATA temp4 LIKE LINE OF temp3.
    temp4-name = `order.pdf`.
    temp4-mime = `application/pdf`.
    temp4-content = `25504446`.
    INSERT temp4 INTO TABLE temp3.
    temp22-files = temp3.
    DATA good LIKE temp22.
    good = temp22.
    DATA req LIKE good.
    req = good.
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
    FIELD-SYMBOLS <temp23> LIKE LINE OF req-files.
    DATA temp24 LIKE sy-tabix.
    temp24 = sy-tabix.
    READ TABLE req-files INDEX 1 ASSIGNING <temp23>.
    sy-tabix = temp24.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    <temp23>-name = `../order.pdf`.
    cl_abap_unit_assert=>assert_false( q->enqueue( req ) ).
    req = good.
    FIELD-SYMBOLS <temp25> LIKE LINE OF req-files.
    DATA temp26 LIKE sy-tabix.
    temp26 = sy-tabix.
    READ TABLE req-files INDEX 1 ASSIGNING <temp25>.
    sy-tabix = temp26.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    CLEAR <temp25>-content.
    cl_abap_unit_assert=>assert_false( q->enqueue( req ) ).
    cl_abap_unit_assert=>assert_initial( q->history( ) ).
    cl_abap_unit_assert=>assert_true( q->enqueue( good ) ).
  ENDMETHOD.

  METHOD names.
    DATA q TYPE REF TO lcl_transport.
    CREATE OBJECT q TYPE lcl_transport.
    DATA temp27 TYPE zabapdoc_cl_adoc_output=>ty_request.
    CLEAR temp27.
    temp27-id = `1`.
    temp27-channel = `STORE`.
    temp27-destination = `archive`.
    DATA temp5 TYPE zabapdoc_cl_adoc_output=>ty_files.
    CLEAR temp5.
    DATA temp6 LIKE LINE OF temp5.
    temp6-name = `..`.
    temp6-mime = `application/pdf`.
    temp6-content = `25504446`.
    INSERT temp6 INTO TABLE temp5.
    temp27-files = temp5.
    DATA req LIKE temp27.
    req = temp27.
    " the names of the folder itself and of the one above it
    cl_abap_unit_assert=>assert_false( q->enqueue( req ) ).
    FIELD-SYMBOLS <temp28> LIKE LINE OF req-files.
    DATA temp29 LIKE sy-tabix.
    temp29 = sy-tabix.
    READ TABLE req-files INDEX 1 ASSIGNING <temp28>.
    sy-tabix = temp29.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    <temp28>-name = `.`.
    cl_abap_unit_assert=>assert_false( q->enqueue( req ) ).
    FIELD-SYMBOLS <temp30> LIKE LINE OF req-files.
    DATA temp31 LIKE sy-tabix.
    temp31 = sy-tabix.
    READ TABLE req-files INDEX 1 ASSIGNING <temp30>.
    sy-tabix = temp31.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    <temp30>-name = `..order.pdf`.
    " the ID goes into the names and the log of the destination
    req-id = |1\n2|.
    cl_abap_unit_assert=>assert_false( q->enqueue( req ) ).
    req-id = |1\r|.
    cl_abap_unit_assert=>assert_false( q->enqueue( req ) ).
    req-id = `1`.
    cl_abap_unit_assert=>assert_true( q->enqueue( req ) ).
  ENDMETHOD.

  METHOD mail_address.
    DATA q TYPE REF TO lcl_transport.
    CREATE OBJECT q TYPE lcl_transport.
    DATA temp32 TYPE zabapdoc_cl_adoc_output=>ty_request.
    CLEAR temp32.
    temp32-id = `1`.
    temp32-channel = `MAIL`.
    temp32-destination = `a@example.invalid;b@example.invalid`.
    temp32-html = `Hi`.
    DATA req LIKE temp32.
    req = temp32.
    " two recipients in one job: neither the state nor a receipt tells who has got it
    cl_abap_unit_assert=>assert_false( q->enqueue( req ) ).
    req-destination = `a@example.invalid, b@example.invalid`.
    cl_abap_unit_assert=>assert_false( q->enqueue( req ) ).
    " a name the adapter knows, such as a distribution list, is no address
    req-destination = `SALES, NORTH`.
    cl_abap_unit_assert=>assert_true( q->enqueue( req ) ).
  ENDMETHOD.

  METHOD snapshot_messages.
    DATA q TYPE REF TO lcl_transport.
    CREATE OBJECT q TYPE lcl_transport.
    DATA temp33 TYPE zabapdoc_cl_adoc_output=>ty_jobs.
    CLEAR temp33.
    DATA temp34 LIKE LINE OF temp33.
    CLEAR temp34-request.
    temp34-request-id = `1`.
    temp34-request-channel = `MAIL`.
    temp34-request-destination = `a@example.invalid`.
    temp34-request-html = `Hi`.
    temp34-attempts = 1.
    temp34-state = `FAILED`.
    INSERT temp34 INTO TABLE temp33.
    DATA jobs LIKE temp33.
    jobs = temp33.
    " a failed job has the message of its failure
    cl_abap_unit_assert=>assert_false( q->restore( jobs ) ).
    " an accepted one and a queued one have none
    FIELD-SYMBOLS <temp35> LIKE LINE OF jobs.
    DATA temp36 LIKE sy-tabix.
    temp36 = sy-tabix.
    READ TABLE jobs INDEX 1 ASSIGNING <temp35>.
    sy-tabix = temp36.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    <temp35>-state = `ACCEPTED`.
    FIELD-SYMBOLS <temp37> LIKE LINE OF jobs.
    DATA temp38 LIKE sy-tabix.
    temp38 = sy-tabix.
    READ TABLE jobs INDEX 1 ASSIGNING <temp37>.
    sy-tabix = temp38.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    <temp37>-message = `No connection`.
    cl_abap_unit_assert=>assert_false( q->restore( jobs ) ).
    FIELD-SYMBOLS <temp39> LIKE LINE OF jobs.
    DATA temp40 LIKE sy-tabix.
    temp40 = sy-tabix.
    READ TABLE jobs INDEX 1 ASSIGNING <temp39>.
    sy-tabix = temp40.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    <temp39>-state = `QUEUED`.
    FIELD-SYMBOLS <temp41> LIKE LINE OF jobs.
    DATA temp42 LIKE sy-tabix.
    temp42 = sy-tabix.
    READ TABLE jobs INDEX 1 ASSIGNING <temp41>.
    sy-tabix = temp42.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    <temp41>-attempts = 0.
    cl_abap_unit_assert=>assert_false( q->restore( jobs ) ).
    FIELD-SYMBOLS <temp43> LIKE LINE OF jobs.
    DATA temp44 LIKE sy-tabix.
    temp44 = sy-tabix.
    READ TABLE jobs INDEX 1 ASSIGNING <temp43>.
    sy-tabix = temp44.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    <temp43>-state = `FAILED`.
    FIELD-SYMBOLS <temp45> LIKE LINE OF jobs.
    DATA temp46 LIKE sy-tabix.
    temp46 = sy-tabix.
    READ TABLE jobs INDEX 1 ASSIGNING <temp45>.
    sy-tabix = temp46.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    <temp45>-attempts = 1.
    cl_abap_unit_assert=>assert_true( q->restore( jobs ) ).
  ENDMETHOD.

  METHOD recipients.
    DATA q TYPE REF TO lcl_transport.
    CREATE OBJECT q TYPE lcl_transport.
    DATA temp47 TYPE zabapdoc_cl_adoc_output=>ty_request.
    CLEAR temp47.
    temp47-channel = `MAIL`.
    temp47-html = `Hi`.
    DATA mail LIKE temp47.
    mail = temp47.
    DATA temp48 TYPE zabapdoc_cl_adoc_output=>ty_recipients.
    CLEAR temp48.
    DATA temp49 LIKE LINE OF temp48.
    temp49-id = `1`.
    temp49-address = `a@example.invalid`.
    INSERT temp49 INTO TABLE temp48.
    temp49-id = `2`.
    temp49-address = `b@example.invalid,c@example.invalid`.
    INSERT temp49 INTO TABLE temp48.
    DATA to LIKE temp48.
    to = temp48.
    cl_abap_unit_assert=>assert_false( q->mail_batch( request = mail recipients = to ) ).
    FIELD-SYMBOLS <temp50> LIKE LINE OF to.
    DATA temp51 LIKE sy-tabix.
    temp51 = sy-tabix.
    READ TABLE to INDEX 2 ASSIGNING <temp50>.
    sy-tabix = temp51.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    <temp50>-address = `no address`.
    cl_abap_unit_assert=>assert_false( q->mail_batch( request = mail recipients = to ) ).
    CLEAR to.
    cl_abap_unit_assert=>assert_false( q->mail_batch( request = mail recipients = to ) ).
    cl_abap_unit_assert=>assert_initial( q->history( ) ).
  ENDMETHOD.

  METHOD snapshots.
    DATA q TYPE REF TO lcl_transport.
    CREATE OBJECT q TYPE lcl_transport.
    DATA temp52 TYPE zabapdoc_cl_adoc_output=>ty_request.
    CLEAR temp52.
    temp52-id = `1`.
    temp52-channel = `MAIL`.
    temp52-destination = `a@example.invalid`.
    temp52-html = `Hi`.
    DATA req LIKE temp52.
    req = temp52.
    DATA temp53 TYPE zabapdoc_cl_adoc_output=>ty_jobs.
    CLEAR temp53.
    DATA temp54 LIKE LINE OF temp53.
    temp54-request = req.
    temp54-state = `QUEUED`.
    temp54-attempts = 1.
    INSERT temp54 INTO TABLE temp53.
    DATA jobs LIKE temp53.
    jobs = temp53.
    cl_abap_unit_assert=>assert_false( q->restore( jobs ) ).
    FIELD-SYMBOLS <temp55> LIKE LINE OF jobs.
    DATA temp56 LIKE sy-tabix.
    temp56 = sy-tabix.
    READ TABLE jobs INDEX 1 ASSIGNING <temp55>.
    sy-tabix = temp56.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    <temp55>-state = `DELIVERED`.
    cl_abap_unit_assert=>assert_false( q->restore( jobs ) ).
    FIELD-SYMBOLS <temp57> LIKE LINE OF jobs.
    DATA temp58 LIKE sy-tabix.
    temp58 = sy-tabix.
    READ TABLE jobs INDEX 1 ASSIGNING <temp57>.
    sy-tabix = temp58.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    <temp57>-state = `UNKNOWN`.
    cl_abap_unit_assert=>assert_false( q->restore( jobs ) ).
    FIELD-SYMBOLS <temp59> LIKE LINE OF jobs.
    DATA temp60 LIKE sy-tabix.
    temp60 = sy-tabix.
    READ TABLE jobs INDEX 1 ASSIGNING <temp59>.
    sy-tabix = temp60.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    <temp59>-state = `ACCEPTED`.
    FIELD-SYMBOLS <temp61> LIKE LINE OF jobs.
    DATA temp62 LIKE sy-tabix.
    temp62 = sy-tabix.
    READ TABLE jobs INDEX 1 ASSIGNING <temp61>.
    sy-tabix = temp62.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    <temp61>-attempts = 4.
    cl_abap_unit_assert=>assert_false( q->restore( jobs ) ).
    " a second job with the same ID: the first one does not stay behind
    FIELD-SYMBOLS <temp63> LIKE LINE OF jobs.
    DATA temp64 LIKE sy-tabix.
    temp64 = sy-tabix.
    READ TABLE jobs INDEX 1 ASSIGNING <temp63>.
    sy-tabix = temp64.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    <temp63>-attempts = 1.
    DATA twin LIKE LINE OF jobs.
    FIELD-SYMBOLS <temp7> LIKE LINE OF jobs.
    DATA temp8 LIKE sy-tabix.
    temp8 = sy-tabix.
    READ TABLE jobs INDEX 1 ASSIGNING <temp7>.
    sy-tabix = temp8.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    twin = <temp7>.
    INSERT twin INTO TABLE jobs.
    cl_abap_unit_assert=>assert_false( q->restore( jobs ) ).
    cl_abap_unit_assert=>assert_initial( q->history( ) ).
    DELETE jobs INDEX 2.
    cl_abap_unit_assert=>assert_true( q->restore( jobs ) ).
    " the queue is no longer empty
    cl_abap_unit_assert=>assert_false( q->restore( jobs ) ).
  ENDMETHOD.

  METHOD receipts.
    DATA q TYPE REF TO lcl_transport.
    CREATE OBJECT q TYPE lcl_transport.
    DATA temp65 TYPE zabapdoc_cl_adoc_output=>ty_request.
    CLEAR temp65.
    temp65-id = `1`.
    temp65-channel = `MAIL`.
    temp65-destination = `a@example.invalid`.
    temp65-html = `Hi`.
    cl_abap_unit_assert=>assert_true( q->enqueue( temp65 ) ).
    cl_abap_unit_assert=>assert_false( q->confirm( id = `1` receipt = `ACK` ) ).
    q->dispatch( ).
    cl_abap_unit_assert=>assert_false( q->confirm( id = `1` receipt = `` ) ).
    cl_abap_unit_assert=>assert_false( q->confirm( id = `2` receipt = `ACK` ) ).
    cl_abap_unit_assert=>assert_true( q->confirm( id = `1` receipt = `ACK` ) ).
    cl_abap_unit_assert=>assert_false( q->confirm( id = `1` receipt = `ACK` ) ).
  ENDMETHOD.

  METHOD exception.
    DATA q TYPE REF TO lcl_transport.
    CREATE OBJECT q TYPE lcl_transport.
    DATA temp66 TYPE zabapdoc_cl_adoc_output=>ty_request.
    CLEAR temp66.
    temp66-id = `1`.
    temp66-channel = `MAIL`.
    temp66-destination = `broken`.
    temp66-html = `Hi`.
    cl_abap_unit_assert=>assert_true( q->enqueue( temp66 ) ).
    q->dispatch( ).
    " a failed job is only repeated on request
    q->dispatch( ).
    DATA jobs TYPE zabapdoc_cl_adoc_output=>ty_jobs.
    jobs = q->history( ).
    FIELD-SYMBOLS <temp67> LIKE LINE OF jobs.
    DATA temp68 LIKE sy-tabix.
    temp68 = sy-tabix.
    READ TABLE jobs INDEX 1 ASSIGNING <temp67>.
    sy-tabix = temp68.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( act = <temp67>-state exp = `FAILED` ).
    FIELD-SYMBOLS <temp69> LIKE LINE OF jobs.
    DATA temp70 LIKE sy-tabix.
    temp70 = sy-tabix.
    READ TABLE jobs INDEX 1 ASSIGNING <temp69>.
    sy-tabix = temp70.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( act = <temp69>-attempts exp = 1 ).
    FIELD-SYMBOLS <temp71> LIKE LINE OF jobs.
    DATA temp72 LIKE sy-tabix.
    temp72 = sy-tabix.
    READ TABLE jobs INDEX 1 ASSIGNING <temp71>.
    sy-tabix = temp72.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_not_initial( <temp71>-message ).
  ENDMETHOD.
ENDCLASS.
