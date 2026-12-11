**FREE
Ctl-Opt Option(*SrcStmt:*nounref) DftActGrp(*No) ActGrp(*New) BndDir('APLLIB/APLLIB') main(Main);

// Curl Email Parameters - List
// One row per system plus *DEFAULT. SNDCURLEML reads the row for the system it runs on, then *DEFAULT.

Dcl-F CRLPRMF1 WorkStn SFile(SFL:RRN1) InfDS(dspDs) UsrOpn;

/Copy APLLIB/QSRC,BASFNCV1PR // prototypes for all #$ procedures
/Copy APLLIB/QSRC,APLSRVV1PR // prototypes for $ procedures used for template programs
/Copy QSRC,CRLPRMD1_@ // auto generated data structures for field attribute fields
/Copy QSRC,CRLPRMD1PR // Always include the prototype for the current program
/Copy QSRC,CRLPRMB0PR // Curl email parameters - navigator

Dcl-S RRN1   Like(OutRRN1); // the relative record number for the SFL
Dcl-S RRN1SV Like(OutRRN1); // the relative record number for the SFL
Dcl-S CurrentRow packed(9); // the postion in the data set for the start of the current screen
Dcl-S NumberOfRows packed(9); // the total number of rows in the data set
Dcl-S totalNumberOfRows packed(9); // the total number of rows in the dataset before the the filters are applied

Dcl-S schSav Like(schVal); // used to see if the search field changed, which forces a SFL reload

// Filter options. There is no filter screen (F13) for a list this short, only F11 to show or hide inactive rows.
Dcl-Ds filterDs Qualified Inz;
  acvDes Like(APLDCT.AcvDes);
  srtCde Like(APLDCT.SrtCde);
End-Ds;

Dcl-S option  like(APLDCT.OPTION); // global variable to store the option parameter in

Dcl-S sqlStm Varchar(5120); // used for the select statment for the fields
Dcl-S sqlStmCnt like(sqlStm); // used to get the count of total records
Dcl-S orderBy Varchar(1024); // used to build the order by clause
Dcl-S Where Char(5); // used to change the first where to an and after the first use
Dcl-S crlPrmIdn like(APLDCT.CRLPRMIDN);

Dcl-S dataEntered Ind; // set on if anything is entered on the screen
Dcl-S Display     Ind; // set on if the program is in inquiry mode, option parameter=5
Dcl-S Selects     Ind; // set on if the program is in select mode, option parameter=1
Dcl-S Maintenance Ind; // set on if the program is in update mode, option parameter=2

// Used for selection if in select mode
Dcl-S selected  Ind;
Dcl-S selSysNme Like(APLDCT.SYSNME);

// Used to position to the last updated line if it is still on the screen
Dcl-S positionToKey like(Key);

// Used to save options while paging through the data
Dcl-S optionsCount packed(5);
Dcl-Ds optionsArray Dim(1000) Qualified Inz;
  Key    like(dta.Key);
  option like(option);
  Sort   Char(132);
End-Ds;

// default SQL options, rarely do any of these change
Exec SQL Set Option Commit = *none, UsrPrf = *owner, datfmt = *ISO, DynUsrPrf = *owner, CloSQLCsr = *endmod,
                    SrtSeq = *langidshr;

// Program entry procedure
Dcl-Proc Main;
  Dcl-Pi *n ExtPgm('CRLPRMD1');
    pmrSysNme Like(APLDCT.SYSNME);
    pmrOption Like(APLDCT.OPTION);
    pmrKeyPressed Like(keyPressed);
    pmrSchVal Like(APLDCT.SCHVAL) options(*nopass);
  End-Pi;

  // Sets the Option if passed
  If %parms >= 2;
    option = pmrOption;
  EndIf;

  // Figure out authority stuff, downgrade Option if higher than allowed, set Option if 0
  $securityDs = $Security(psdsPgmNam:psdsUsrPrf:option);
  If not $securityDs.allowed and Option<>'1'; //allow selection even if not allowed in program
    #$SNDMSG('Not authorized to program');
    Return;
  EndIf;

  // if a search value was passed, force it into the search parameter
  If %parms >= 4 and %addr(pmrSchVal) <> *null;
    schVal = pmrSchVal;
  EndIf;

  ProgramInitialization();

  DoU %shtdn();
    DisplayScreen();

    If not $ValidKeyPressed(keyPressed:fncDs);
      $ErrorMessage('APL0001':keyPressed);
      iter;
    ElseIf keyPressed = 'F3';
      Leave;
    ElseIf keyPressed = 'F5';
      Clear schVal;
      ProgramInitialization();
    ElseIf keyPressed = 'F6';
      Add();
    ElseIf keyPressed = 'F11';
      ToggleInactive();
    ElseIf keyPressed = 'F12';
      Leave;
    ElseIf keyPressed = 'F23';
      options=$NextSFLOption(optDs);
    ElseIf keyPressed = 'F24';
      fncKeys=$NextFunctionKeys(fncDs);
    ElseIf keyPressed = 'PAGEDOWN';
      PageDown();
    ElseIf keyPressed = 'PAGEUP';
      PageUp();
    ElseIf ValidateScreen();
      Iter;
    Else;
      UpdateScreen();
      If keyPressed = 'F3';
        Leave;
      EndIf;
      If selected or (%parms<>0 and not dataEntered);
        Leave;
      EndIf;
    EndIf;

  EndDo;

  Close CRLPRMF1;

  // Send back Key pressed if passed
  If %parms >= 3;
    pmrKeyPressed = keyPressed;
  EndIf;

  // If used as a prompt program we have to return the selected value
  If selected;
    If %parms >= 1;
      pmrSysNme = selSysNme;
    EndIf;
  EndIf;

End-Proc;


// Write message SFL, Display the screen, reset errors
// *** Do not change anything in here ***
Dcl-Proc DisplayScreen;

  // Set the text for F11=Show/Hide Inactive
  If filterDs.acvDes = '';
    fncKeys=$ChangeFunctionKey(fncDs:'F11':'F11=Hide Inactive');
  Else;
    fncKeys=$ChangeFunctionKey(fncDs:'F11':'F11=Show Inactive');
  EndIf;

  // This message is for the number of entries, paging information and filters, it is not shown if there are no records
  $ErrorMessage('':$BuildSFLMessage(NumberOfRows:totalNumberOfRows:SFLPage:CurrentRow:RRN1));

  // Load message SFL
  Write MSGCTL;

  // Actually Display the Screen
  Write FOOTER;
  Exfmt SFLCTL;

  // Convert key pressed to alpha key pressed, always leave this here
  keyPressed=$ReturnKey(dspDs.key);

  // Set the initial SFL position to the one the cursor is on or the top
  // if page down was pressed and the cursor is not on a SFL row set to bottom
  If keyPressed = 'PAGEDOWN' and CsrRRN1 = 0 and EOF;
    OutRRN1 = RRN1;
  ElseIf CsrRRN1 = 0;
    OutRRN1 = 1;
  Else;
    OutRRN1 = CsrRRN1;
  EndIf;

  // The row and column fields are where the cursor will be positioned to, default them
  // to the location it was already at, this may be overridden by an error message later
  outRow = csrRow;
  outCol = csrCol;

  // This logic moves the cursor to the start of a field if it was left somewhere in the middle
  If csrFld <> '';
    $GetFieldLocation(PgmNme:csrFld:outRow:outCol);
  EndIf;

  // Left Justify Option
  Sel1=%trim(Sel1);

  // Clear message SFL
  $ClearMessages();

  // Set field attributes fields to the defaults
  Clear FldAtrDta;

  dataEntered = *off;

End-Proc;


// Toggle between showing and hiding inactive
Dcl-Proc ToggleInactive;

  If filterDs.acvDes = '';
    filterDs.acvDes = 'Active';
  Else;
    filterDs.acvDes = '';
  EndIf;

  LoadSFL();

End-Proc;


// Update anything entered on the screen
Dcl-Proc UpdateScreen;

  // Save the SFL options entered on the current screen
  SaveOptions();
  Clear positionToKey;

  // If they changed the search term, clear the selected options. This prevents actions being taken on items no
  // longer in the list.
  If schval <> schSav;
    Clear optionsCount;
    Clear optionsArray;
  EndIf;

  // Check for entries on the first line and process them
  If Sel1 <> '' or line1<>line1Defaults;
    Sel     = Sel1;
    sflFields=line1;
    // Overide option to 8=position to if not entered
    If Sel = '';
      Sel = '8';
    EndIf;
    If Sel='8'; // In case no fields are populated
      Clear CurrentRow;
    EndIf;
    Clear crlPrmIdn;
    Exec SQL Select crlPrmIdn into :crlPrmIdn
             From CRLPRM
             Where sysNme = :sysNme;
    ProcessLine();
    Clear Sel1;
    Clear line1;
  Else;
    // Process saved SFL options
    SortOptions();
    DoW optionsCount>0;
      Clear sflFields;
      crlPrmIdn  = optionsArray(1).key;
      Sel  = optionsArray(1).option;
      positionToKey = optionsArray(1).key;
      ProcessLine();
      PopOptions();
      If keyPressed = 'F3' or keyPressed = 'F12';
        Leave;
      EndIf;
    EndDo;
  EndIf;

  // rebuild subfile so the options are set correct again
  LoadSFL();

End-Proc;


// Process SFL Options
// Anything that needs to happen based on the SFL option is handled in the navigator CRLPRMB0
Dcl-Proc ProcessLine;
  If sel <> '';
    dataEntered = *on;
  EndIf;

  // Handle position to
  If Sel = '8';
    pos=sflFields;
    SetSrtCde();

    // Handle Select
  ElseIf sel = '1' and Selects;
    selected = *on;
    Exec SQL Select sysNme Into :selSysNme From CRLPRM Where crlPrmIdn = :crlPrmIdn;

    // Handle all other options via the B0 program
  ElseIf Sel <> '';
    CRLPRMB0(crlPrmIdn:Sel:keyPressed);
    // If adding a new entry, position to it
    If Sel = '1' and Maintenance and crlPrmIdn <> 0;
      positionToKey = crlPrmIdn;
    EndIf;
  EndIf;

End-Proc;


// Process F6=Add
Dcl-Proc Add;
  Dcl-S pmIdn like(APLDCT.CRLPRMIDN);
  Dcl-S pmOption like(APLDCT.option);
  pmOption = '1';

  CRLPRMB0(pmIdn:pmOption:keyPressed);
  If keyPressed <> 'F3';
    keyPressed = '';
  EndIf;

  filterDs.SrtCde = 1;
  If pmIdn <> 0;
    positionToKey = pmIdn;
  EndIf;
  LoadSFL();

End-Proc;


// Validate anything entered on the screen
Dcl-Proc ValidateScreen;
  Dcl-Pi *n Ind;
  End-Pi;
  Dcl-S error Ind;
  Dcl-S sflRcd packed(5);
  Dcl-S tsAcvRow like(APLDCT.acvRow);

  RRN1  = 1;
  error = *Off;

  // check for entries on the first line
  If Sel1 <> '';

    // Check record in file, move top line entries into SFL fields
    Sel = Sel1;
    sflFields = line1;

    // get found and active status
    Clear found;
    Clear tsAcvRow;
    Exec SQL
      Select '1',acvRow Into :found,:tsAcvRow
      From   CRLPRM
      Where  sysNme = :sysNme
      Fetch First Row Only;

    // Validate option
    If Sel <> '' and not $ValidSFLOption(sel:optDs);
      $ErrorMessage('':'Invalid Option.':error:Sel1@:'Sel1':outRow:outCol:psDsPgmNam);

      // for any option but add and position to, the system name must be provided
    ElseIf not (sel in %list('8':'1')) and sysNme = '';
      $ErrorMessage('':'Enter the system name.':error:sysNme1@:'sysNme1':outRow:outCol:psDsPgmNam);

      // If deactivating make sure the row is active
    ElseIf Sel = '4' and tsAcvRow <> '1';
      $ErrorMessage('':'Row is already inactive.':error:sysNme1@:'sysNme1':outRow:outCol:psDsPgmNam);

      // If reactivating make sure the row is inactive
    ElseIf Sel = '13' and tsAcvRow <> '0';
      $ErrorMessage('':'Row is already active.':error:Sel1@:'Sel1':outRow:outCol:psDsPgmNam:sysNme1@);

      // If adding make sure the entry does not exist
    ElseIf Sel = '1' and Maintenance and found;
      $ErrorMessage('':'This system already has a row.':error:sysNme1@:'sysNme1':outRow:outCol:psDsPgmNam);

      // If any option but add or position to, make sure the entry exists
    ElseIf not (Sel in %list('1':'8')) and not found;
      $ErrorMessage('':'There is no row for this system.':error:sysNme1@:'sysNme1':outRow:outCol:psDsPgmNam);
    EndIf;
  EndIf;

  // check for entries in the subfile
  For sflRcd = 1 To RRN1SV;
    Chain(e) sflRcd SFL;
    If %found;
      Sel@ = '';
      // Left Justify Option
      Sel = %trim(Sel);
      // * Validate Option
      If Sel <> '' and not $ValidSFLOption(sel:optDs)
      or Sel = '1' and Maintenance;
        $ErrorMessage('':'Invalid Option.':error:sel@:'Sel':outRow:outCol:psDsPgmNam);
        outRow += sflRcd - 1; // required to move to the correct SFL line
      ElseIf Sel = '4' and AcvDes = 'Inactive';
        $ErrorMessage('':'Row is already inactive.':error:sel@:'Sel':outRow:outCol:psDsPgmNam);
        outRow += sflRcd - 1; // required to move to the correct SFL line
      ElseIf Sel = '13' and AcvDes = 'Active';
        $ErrorMessage('':'Row is already active.':error:sel@:'Sel':outRow:outCol:psDsPgmNam);
        outRow += sflRcd - 1; // required to move to the correct SFL line
      EndIf;
      Update SFL;
    EndIf;
  EndFor;

  Return error;

End-Proc;


// Load the SFL
// *** Do not change anything in here ***
Dcl-Proc LoadSFL;
  Dcl-S i packed(2);

  BuildSQLStatement();

  // Clear SFL
  SflClr = *on;
  Write SFLCTL;
  SflClr = *off;
  SflDsp = *on;

  // Add the offest and limit to the statement and read in one screen worth of data
  Clear dta;
  sqlStm += ' Limit ' + %char(SFLPage) + ' Offset ' + %char(CurrentRow) ;
  Exec SQL Prepare sqlStm4 From :sqlStm;
  Exec SQL Declare SQLCrs4 Cursor For sqlStm4;
  Exec SQL Open  SQLCrs4;
  Exec SQL Fetch SQLCrs4 For :SFLPage rows Into :dta;
  Exec SQL Close SQLCrs4;

  // Load SFL from the array
  RRN1 = 0;
  For i = 1 To SFLPage;
    If dta(i).SysNme <> '';
      Eval-Corr sflFields = dta(i);
      Sel = GetOption(dta(i).key);
      // make the row red if inactive
      If acvDes = 'Inactive';
        $SetAttribute(rowClr@:'Red');
      Else;
        $SetAttribute(rowClr@:'');
      EndIf;
      RRN1 += 1;
      Write SFL;
      // if a position to is provided move the cursor to this entry
      If positionToKey = dta(i).key;
        $GetFieldLocation(pgmNme:'SEL':outRow:outCol);
        outRow += i - 1; // required to move to the correct SFL line
      EndIf;
    EndIf;
  EndFor;

  RRN1SV = rrn1;
  OutRRN1 = 1;
  Clear positionToKey;

  // if there is no data, don't display the SFL
  If RRN1 = 0;
    SflDsp  = *Off;
  EndIf;

End-Proc;


// Build the SQl Statement
Dcl-Proc BuildSQLStatement;

  // build order by first, it is used in the regular and position to SQL
  orderBy = 'Order By ' + %trim(orderByDS.value(filterDs.SrtCde))+',key';

  If schval <> schSav;
    CurrentRow = 0;
    dataEntered = *on;
    If schVal <> '' and Selects; // if in select mode and searching, position to selection column
      $GetFieldLocation(PgmNme:'sel':outRow:outCol);
    EndIf;
  EndIf;
  schSav = SchVal;

  Where = 'Where';

  // *DEFAULT always sorts first by name, the asterisk sorts ahead of letters
  sqlStm = '+
    Select *  +
    From ( +
      Select +
        CRLPRM.CrlPrmIdn Key, +
        CRLPRM.SysNme SysNme, +
        CRLPRM.Des Des, +
        cast(coalesce(Sgn.EnmDes,CRLPRM.SgnMtd) as char(10)) SgnMtd, +
        cast(coalesce(Acv.EnmDes,''Error'') as char(8)) AcvDes +
      From CRLPRM +
      left join DCTVAL Sgn on (Sgn.DctNme,Sgn.fldNme,Sgn.enmVal)=(''APLDCT'',''SGNMTD'',CRLPRM.SgnMtd) +
      left join DCTVAL Acv on (Acv.DctNme,Acv.fldNme,Acv.enmVal)=(''APLDCT'',''ACVROW'',CRLPRM.AcvRow) +
    )';

  // Get the total number of records before any filters, this is used for a message at the bottom
  sqlStmCnt = 'Select count(*) from (' + sqlStm + ')';
  Exec SQL Prepare sqlStm3 From :sqlStmCnt;
  Exec SQL Declare SQLCrs3 Cursor For sqlStm3;
  Exec SQL Open  SQLCrs3;
  Exec SQL Fetch next from sqlCrs3 into :totalNumberOfRows;
  Exec SQL Close SQLCrs3;

  // AcvRow
  If filterDs.AcvDes <> '';
    sqlStm += ' ' + Where + ' uCase(AcvDes) = Ucase(''' + %trim(filterDs.AcvDes) + ''')';
    Where = 'and';
  EndIf;

  // Select Search Values
  If SchVal > '';
    sqlStm += ' ' + Where + $BuildSearch(pgmNme:SchVal);
    Where = 'and';
  EndIf;

  // handle position to if any position to values are entered
  If pos <> posDefault;
    PositionSFL();
  EndIf;

  // Add order by
  sqlStm += ' ' + orderBy;

  // Get total number of records for selected data
  Exec SQL Prepare sqlStm From :sqlStm;
  Exec SQL Declare SQLCrs Insensitive Scroll Cursor For sqlStm;
  Exec SQL Open  SQLCrs;
  Exec SQL Get DIAGNOSTICS :NumberOfRows = DB2_NUMBER_ROWS;
  Exec SQL Close SQLCrs;

End-Proc;


// This routine gets run when the program is first started, this gets called again if F5=Refresh is used
Dcl-Proc ProgramInitialization;

  // Open the screen DSPF if it is not already open
  If not %open(CRLPRMF1);
    Open CRLPRMF1;
  EndIf;

  // Initalize data structures
  Clear pos;
  Clear line1;
  Clear positionToKey;
  CurrentRow = 0;

  // Sets the call stack entry name for the MSG SFL, the call stack entry is the procedure name,
  // the first procedure is always Main.PgmNme is used in the screen headers.
  callStk = 'MAIN';
  pgmNme = psdsPgmNam;

  // positition cursor to the perfered field
  If option = '1' and %subst(schVal:1:1) = '?' or schVal = '';
    schVal = '';
    $GetFieldLocation(PgmNme:'schVal':outRow:outCol);
  ElseIf option = '1';
    $GetFieldLocation(PgmNme:'sel':outRow:outCol);
  Else;
    $GetFieldLocation(PgmNme:'sysNme1':outRow:outCol);
  EndIf;

  // Sets the default filter options
  Clear filterDs;
  filterDs.SrtCde = 1;
  filterDs.acvDes = 'Active';

  // Sets on indicators for the mode and the mode name
  Selects = *Off;
  Display = *Off;
  Maintenance = *Off;
  If option = '1';
    Selects = *On;
    mde='Select';
  ElseIf option = '5';
    Display = *On;
    mde='Inquiry';
  Else;
    Maintenance = *On;
    mde='Update';
  EndIf;

  // Get Valid SFL Options and Function keys data structures
  optDs = $GetSFLOptions(psdsPgmNam:option);
  options = $NextSFLOption(optDs);
  fncDs = $GetFunctionKeys(psdsPgmNam:option:optDs);
  fncKeys = $NextFunctionKeys(fncDs);

  LoadSFL();

End-Proc;


// Copies in procedures SetSrtCde and PositionSFL, these get built automatically by the screen pre-processor
/copy QSRC,CRLPRMD1_2


// Copies in procedures SaveOptions, PopOptions, SoprtOptions and Get Options
// These never change so no point in duplicating the code in each program
/Copy APLLIB/QSRC,$options
