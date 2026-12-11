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

  If CRTDTE <> '';
    filterDs.SrtCde = 1;
  ElseIf STSDES <> '';
    filterDs.SrtCde = 2;
  ElseIf TORLST <> '';
    filterDs.SrtCde = 3;
  ElseIf SBJTXT <> '';
    filterDs.SrtCde = 4;
  ElseIf CRTUSR <> '';
    filterDs.SrtCde = 5;
  EndIf;

End-Proc;


// Find the record number of the entered position to data
Dcl-Proc PositionSFL;
  Dcl-S SQLStmPos Varchar(10000);

  SQLStmPos = sqlStm;

  If pos.CRTDTE <> '';
    SQLStmPos += ' ' + Where + ' ucase(CRTDTE) < uCase(''' + %trim(pos.CRTDTE) + ''')';
    Where = 'and';
  ElseIf pos.STSDES <> '';
    SQLStmPos += ' ' + Where + ' ucase(STSDES) < uCase(''' + %trim(pos.STSDES) + ''')';
    Where = 'and';
  ElseIf pos.TORLST <> '';
    SQLStmPos += ' ' + Where + ' ucase(TORLST) < uCase(''' + %trim(pos.TORLST) + ''')';
    Where = 'and';
  ElseIf pos.SBJTXT <> '';
    SQLStmPos += ' ' + Where + ' ucase(SBJTXT) < uCase(''' + %trim(pos.SBJTXT) + ''')';
    Where = 'and';
  ElseIf pos.CRTUSR <> '';
    SQLStmPos += ' ' + Where + ' ucase(CRTUSR) < uCase(''' + %trim(pos.CRTUSR) + ''')';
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
