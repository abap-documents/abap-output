CLASS ltcl_test DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.
  PRIVATE SECTION.
    METHODS scenario FOR TESTING.
ENDCLASS.
CLASS ltcl_test IMPLEMENTATION.
  METHOD scenario.
    cl_abap_unit_assert=>assert_equals( act = zabapdoc_cl_adoc_archive=>transition(
      state = `approved` action = `issue` ) exp = `issued` ).
    cl_abap_unit_assert=>assert_initial( zabapdoc_cl_adoc_archive=>transition( state = `cancelled` action = `issue` ) ).
  ENDMETHOD.
ENDCLASS.
