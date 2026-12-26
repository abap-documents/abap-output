CLASS zabapdoc_cl_adoc_archive DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    "! Return the state that follows on an action. An empty result rejects the action.
    "! States are draft, approved, issued and cancelled, actions are approve, issue and cancel.
    CLASS-METHODS transition
      IMPORTING
        state       TYPE string
        action      TYPE string
      RETURNING
        VALUE(next) TYPE string.
ENDCLASS.

CLASS zabapdoc_cl_adoc_archive IMPLEMENTATION.
  METHOD transition.
    CASE state.
      WHEN 'draft'.
        IF action = 'approve'.
          next = 'approved'.
        ENDIF.
      WHEN 'approved' OR 'issued'.
        CASE action.
          WHEN 'issue'.
            next = 'issued'.
          WHEN 'cancel'.
            next = 'cancelled'.
        ENDCASE.
    ENDCASE.
  ENDMETHOD.
ENDCLASS.
