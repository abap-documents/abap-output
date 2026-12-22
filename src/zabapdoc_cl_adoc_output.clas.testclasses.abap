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
