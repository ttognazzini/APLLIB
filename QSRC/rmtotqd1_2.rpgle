**free
// ************************************************************************************
// *                              *** Warning ***                                     *
// ************************************************************************************
// * Do not manually build or change this, it is rebuilt from the screen, any changes *
// * will be overridden. It can be rebuilt manually using custom PDM option SC in     *
// * front of the display file. If SC is not setup add it with the following command  *
// *    call scrlocb1 (&l &f &n)                                                      *
// ************************************************************************************


// Sets the sort code based on which position to field is entered
Dcl-Proc SetSrtCde;

  If OTQLIB <> '';
    filterDs.SrtCde = 1;
  ElseIf OTQNME <> '';
    filterDs.SrtCde = 2;
  ElseIf OTQSTS <> '';
    filterDs.SrtCde = 3;
  ElseIf RMTSYS <> '';
    filterDs.SrtCde = 4;
  ElseIf WTRNME <> '';
    filterDs.SrtCde = 5;
  ElseIf WTRSTS <> '';
    filterDs.SrtCde = 6;
  ElseIf NBRFLE <> '';
    filterDs.SrtCde = 7;
  EndIf;

End-Proc;


// Find the record number of the entered position to data
Dcl-Proc PositionSFL;
  Dcl-S SQLStmPos Varchar(10000);

  SQLStmPos = sqlStm;

  If pos.OTQLIB <> '';
    SQLStmPos += ' ' + Where + ' ucase(OTQLIB) < uCase(''' + %trim(pos.OTQLIB) + ''')';
    Where = 'and';
  ElseIf pos.OTQNME <> '';
    SQLStmPos += ' ' + Where + ' ucase(OTQNME) < uCase(''' + %trim(pos.OTQNME) + ''')';
    Where = 'and';
  ElseIf pos.OTQSTS <> '';
    SQLStmPos += ' ' + Where + ' ucase(OTQSTS) < uCase(''' + %trim(pos.OTQSTS) + ''')';
    Where = 'and';
  ElseIf pos.RMTSYS <> '';
    SQLStmPos += ' ' + Where + ' ucase(RMTSYS) < uCase(''' + %trim(pos.RMTSYS) + ''')';
    Where = 'and';
  ElseIf pos.WTRNME <> '';
    SQLStmPos += ' ' + Where + ' ucase(WTRNME) < uCase(''' + %trim(pos.WTRNME) + ''')';
    Where = 'and';
  ElseIf pos.WTRSTS <> '';
    SQLStmPos += ' ' + Where + ' ucase(WTRSTS) < uCase(''' + %trim(pos.WTRSTS) + ''')';
    Where = 'and';
  ElseIf pos.NBRFLE <> '';
    SQLStmPos += ' ' + Where + ' ucase(NBRFLE) < uCase(''' + %trim(pos.NBRFLE) + ''')';
    Where = 'and';
  EndIf;

  // Add order by
  SQLStmPos += ' ' + OrderBy;

  Exec SQL Prepare SQLStmPos From :SQLStmPos;
  Exec SQL Declare SQLCrsPos insensitive Cursor For SQLStmPos;
  Exec SQL Open SQLCrsPos;
  Exec SQL Get DIAGNOSTICS :currentRow = DB2_NUMBER_ROWS;
  Exec SQL Close SQLCrsPos;

  Clear Pos;

End-Proc;
