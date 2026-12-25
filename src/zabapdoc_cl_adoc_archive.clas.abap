CLASS zabapdoc_cl_adoc_archive DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    CLASS-METHODS transition IMPORTING state TYPE string action TYPE string
      RETURNING VALUE(next) TYPE string.
ENDCLASS.

CLASS zabapdoc_cl_adoc_archive IMPLEMENTATION.
  METHOD transition.
    CASE state.
      WHEN 'draft'.
        IF action = 'approve'. next = 'approved'. ENDIF.
      WHEN 'approved' OR 'issued'.
        IF action = 'issue'. next = 'issued'. ENDIF.
        IF action = 'cancel'. next = 'cancelled'. ENDIF.
    ENDCASE.
  ENDMETHOD.
ENDCLASS.
