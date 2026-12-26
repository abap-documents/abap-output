CLASS ltcl_test DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.
  PRIVATE SECTION.
    METHODS allowed FOR TESTING.
    METHODS rejected FOR TESTING.
ENDCLASS.
CLASS ltcl_test IMPLEMENTATION.
  METHOD allowed.
    cl_abap_unit_assert=>assert_equals(
      act = zabapdoc_cl_adoc_archive=>transition( state = `draft` action = `approve` )
      exp = `approved` ).
    cl_abap_unit_assert=>assert_equals(
      act = zabapdoc_cl_adoc_archive=>transition( state = `approved` action = `issue` )
      exp = `issued` ).
    cl_abap_unit_assert=>assert_equals(
      act = zabapdoc_cl_adoc_archive=>transition( state = `approved` action = `cancel` )
      exp = `cancelled` ).
    cl_abap_unit_assert=>assert_equals(
      act = zabapdoc_cl_adoc_archive=>transition( state = `issued` action = `issue` )
      exp = `issued` ).
    cl_abap_unit_assert=>assert_equals(
      act = zabapdoc_cl_adoc_archive=>transition( state = `issued` action = `cancel` )
      exp = `cancelled` ).
  ENDMETHOD.

  METHOD rejected.
    cl_abap_unit_assert=>assert_initial( zabapdoc_cl_adoc_archive=>transition( state = `draft` action = `issue` ) ).
    cl_abap_unit_assert=>assert_initial( zabapdoc_cl_adoc_archive=>transition( state = `draft` action = `cancel` ) ).
    cl_abap_unit_assert=>assert_initial( zabapdoc_cl_adoc_archive=>transition( state = `issued` action = `approve` ) ).
    cl_abap_unit_assert=>assert_initial( zabapdoc_cl_adoc_archive=>transition( state = `cancelled` action = `issue` ) ).
    cl_abap_unit_assert=>assert_initial( zabapdoc_cl_adoc_archive=>transition( state = `` action = `approve` ) ).
  ENDMETHOD.
ENDCLASS.
