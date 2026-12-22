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
      q->dispatch( retry_failed = abap_true ).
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
