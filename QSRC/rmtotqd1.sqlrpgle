**FREE
Ctl-Opt Option(*SrcStmt:*nounref) DftActGrp(*No) ActGrp(*New) BndDir('APLLIB/APLLIB') main(Main);

// Remote Output Queues - List
// Every output queue that sends its spooled files to another system (it has a remote system), with the queue's
// status, its writer and the writer's status. The options work with the queue and start, hold, release and end
// its writer (RMTOTQB0). F21 prints the list through the output options (RMTOTQBR).
// Command WRKRMTOUTQ (RMTOTQC1) calls it with the output queue to list and the output: *PRINT, or a batch job,
// prints the list without showing it.

Dcl-F RMTOTQF1 WorkStn SFile(SFL:RRN1) InfDS(dspDs) UsrOpn;

/Copy APLLIB/QSRC,BASFNCV1PR // prototypes for all #$ procedures
/Copy APLLIB/QSRC,APLSRVV1PR // prototypes for $ procedures used for template programs
/Copy QSRC,RMTOTQD1_@ // auto generated data structures for field attribute fields
/Copy QSRC,RMTOTQD1PR // Always include the prototype for the current program
/Copy QSRC,RMTOTQB0PR // Remote output queues - navigator
/Copy QSRC,RMTOTQBRPR // Remote output queues - report driver

Dcl-S RRN1   Like(OutRRN1); // the relative record number for the SFL
Dcl-S RRN1SV Like(OutRRN1); // the relative record number for the SFL
Dcl-S CurrentRow packed(9); // the postion in the data set for the start of the current screen
Dcl-S NumberOfRows packed(9); // the total number of rows in the data set
Dcl-S totalNumberOfRows packed(9); // the total number of rows in the dataset before the the filters are applied

Dcl-S schSav Like(schVal); // used to see if the search field changed, which forces a SFL reload

Dcl-Ds filterDs qualified; // the sort code; this list has no filter screen
  SrtCde packed(2);
End-Ds;

// The output queues to list, from the command: a name, generic name or *ALL, and a library, *ALL, *LIBL or *CURLIB
Dcl-S otqNmeFlt like(APLDCT.OtqNme) inz('*ALL');
Dcl-S otqLibFlt like(APLDCT.OtqLib) inz('*ALL');

Dcl-S option  like(APLDCT.OPTION); // global variable to store the option parameter in
Dcl-S message Varchar(256); // what the navigator reports back after an option

Dcl-S sqlStm Varchar(5120); // used for the select statment for the fields
Dcl-S sqlStmCnt like(sqlStm); // used to get the count of total records
Dcl-S orderBy Varchar(1024); // used to build the order by clause
Dcl-S Where Char(5); // used to change the first where to an and after the first use

Dcl-S dataEntered Ind; // set on if anything is entered on the screen
Dcl-S Selects  Ind; // $options reads these; the list has no select mode, so they stay off
Dcl-S selected Ind;

// Used to position to the last line worked on if it is still on the screen
Dcl-S positionToKey like(Key);

// Used to save options while paging through the data
Dcl-S optionsCount packed(5);
Dcl-Ds optionsArray Dim(1000) Qualified Inz;
  Key    like(dta.Key);
  option like(option);
  Sort   Char(132);
End-Ds;

// default SQL options, rarely do any of these change
Exec SQL Set Option Commit = *none, UsrPrf = *owner, datfmt = *ISO, DynUsrPrf = *owner, CloSQLCsr = *endmod;

// Program entry procedure
Dcl-Proc Main;
  Dcl-Pi *n ExtPgm('RMTOTQD1');
    pmrOption Like(APLDCT.OPTION) options(*nopass);
    pmrKeyPressed Like(keyPressed) options(*nopass);
    pmrSchVal Like(APLDCT.SCHVAL) options(*nopass);
    pmrOutQ Char(20) Const options(*nopass);
    pmrOutput Char(6) Const options(*nopass);
  End-Pi;

  // Sets the Option if passed
  If %parms >= 1;
    option = pmrOption;
  EndIf;

  // Figure out authority stuff, downgrade Option if higher than allowed, set Option if 0
  $securityDs = $Security(psdsPgmNam:psdsUsrPrf:option);
  If not $securityDs.allowed;
    #$SNDMSG('Not authorized to program');
    Return;
  EndIf;

  // if a search value was passed, force it into the search parameter
  If %parms >= 3 and %addr(pmrSchVal) <> *null;
    schVal = pmrSchVal;
  EndIf;

  // the output queues to list
  If %parms >= 4;
    If %subst(pmrOutQ:1:10) <> '';
      otqNmeFlt = %subst(pmrOutQ:1:10);
    EndIf;
    If %subst(pmrOutQ:11:10) <> '';
      otqLibFlt = %subst(pmrOutQ:11:10);
    EndIf;
  EndIf;

  // OUTPUT(*PRINT), or a batch job: print the list, never show it
  If (%parms >= 5 and pmrOutput = '*PRINT') or #$INTACT() <> 'I';
    PrintList();
    If %parms >= 2;
      pmrKeyPressed = keyPressed;
    EndIf;
    Return;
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
    ElseIf keyPressed = 'F12';
      Leave;
    ElseIf keyPressed = 'F21';
      PrintList();
      If keyPressed = 'F3';
        Leave;
      EndIf;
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
    EndIf;

  EndDo;

  Close RMTOTQF1;

  // Send back Key pressed if passed
  If %parms >= 2;
    pmrKeyPressed = keyPressed;
  EndIf;

End-Proc;


// Write message SFL, Display the screen, reset errors
// *** Do not change anything in here ***
Dcl-Proc DisplayScreen;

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

  // Check for entries on the first line and process them: it only positions the list
  If line1<>line1Defaults;
    Sel     = '8';
    sflFields=line1;
    Clear CurrentRow; // In case no fields are populated
    ProcessLine();
    Clear Sel1;
    Clear line1;
  Else;
    // Process saved SFL options
    SortOptions();
    DoW optionsCount>0;
      Clear sflFields;
      Key  = optionsArray(1).key;
      Sel  = optionsArray(1).option;
      positionToKey = optionsArray(1).key;
      ProcessLine();
      PopOptions();
      If keyPressed = 'F3' or keyPressed = 'F12';
        Leave;
      EndIf;
    EndDo;
  EndIf;

  // rebuild subfile so the options are cleared and the queue and writer states are current
  LoadSFL();

End-Proc;


// Process SFL Options
// Anything that needs to happen based on the SFL option is handled in the navigator RMTOTQB0
Dcl-Proc ProcessLine;
  If sel <> '';
    dataEntered = *on;
  EndIf;

  // Handle position to
  If Sel = '8';
    pos=sflFields;
    SetSrtCde();

    // Handle all other options via the B0 program, and show what it reports back
  ElseIf Sel <> '';
    RMTOTQB0(Key:Sel:keyPressed:message);
    If message <> '';
      $ErrorMessage('':message);
    EndIf;
  EndIf;

End-Proc;


// Validate anything entered on the screen
Dcl-Proc ValidateScreen;
  Dcl-Pi *n Ind;
  End-Pi;
  Dcl-S error Ind;
  Dcl-S sflRcd packed(5);

  RRN1  = 1;
  error = *Off;

  // the position-to line has no queue, so there is nothing for an option to act on
  If Sel1 <> '';
    $ErrorMessage('':'Options are not allowed on the position to line. Type the option beside a queue.':
                  error:Sel1@:'Sel1':outRow:outCol:psDsPgmNam);
  EndIf;

  // check for entries in the subfile
  For sflRcd = 1 To RRN1SV;
    Chain(e) sflRcd SFL;
    If %found;
      Sel@ = '';
      // Left Justify Option
      Sel = %trim(Sel);
      // * Validate Option
      If Sel <> '' and not $ValidSFLOption(sel:optDs);
        $ErrorMessage('':'Invalid Option.':error:sel@:'Sel':outRow:outCol:psDsPgmNam);
        outRow += sflRcd - 1; // required to move to the correct SFL line
      // work with, hold, end and release need a writer; start needs none
      ElseIf Sel in %list('7':'10':'12':'14') and wtrNme = '';
        $ErrorMessage('':'The writer for ' + %trim(otqNme) + ' is not started.':
                      error:sel@:'Sel':outRow:outCol:psDsPgmNam);
        outRow += sflRcd - 1;
      ElseIf Sel = '9' and wtrNme <> '';
        $ErrorMessage('':'The writer for ' + %trim(otqNme) + ' is already started.':
                      error:sel@:'Sel':outRow:outCol:psDsPgmNam);
        outRow += sflRcd - 1;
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
    If dta(i).Key <> '';
      Eval-Corr sflFields = dta(i);
      Sel = GetOption(dta(i).key);
      // red when nothing is sending the queue's spooled files: no writer, or the queue is held
      If wtrNme = '' or otqSts = 'HLD';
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
  If filterDs.SrtCde <= 1;
    orderBy = 'Order By OtqLib, OtqNme';
  Else;
    orderBy = 'Order By ' + %trim(orderByDS.value(filterDs.SrtCde)) + ', OtqLib, OtqNme';
  EndIf;

  If schval <> schSav;
    CurrentRow = 0;
    dataEntered = *on;
  EndIf;
  schSav = SchVal;

  Where = 'Where';

  // the writer's name is the last part of its job name (number/user/name); a remote writer's name is not
  // always the queue's
  sqlStm = '+
    Select * +
    From ( +
      Select +
        cast(cast(q.Output_Queue_Library_Name as char(10)) concat q.Output_Queue_Name +
             as char(20)) Key, +
        cast(q.Output_Queue_Library_Name as char(10)) OtqLib, +
        cast(q.Output_Queue_Name as char(10)) OtqNme, +
        cast(case q.Output_Queue_Status when ''HELD'' then ''HLD'' when ''RELEASED'' then ''RLS'' +
             else coalesce(q.Output_Queue_Status, '''') end as char(3)) OtqSts, +
        cast(coalesce(q.Remote_System_Name, '''') as char(20)) RmtSys, +
        cast(coalesce(substr(q.Writer_Job_Name, locate_in_string(q.Writer_Job_Name, ''/'', -1) + 1), '''') +
             as char(10)) WtrNme, +
        cast(coalesce(q.Writer_Job_Status, '''') as char(4)) WtrSts, +
        cast(lpad(varchar(q.Number_Of_Files), 6) as char(6)) NbrFle +
      From QSYS2.Output_Queue_Info q +
      Where q.Remote_System_Name is not null';

  // Get the total number of remote queues, this is used for a message at the bottom
  sqlStmCnt = 'Select count(*) from (' + sqlStm + '))';
  Exec SQL Prepare sqlStm3 From :sqlStmCnt;
  Exec SQL Declare SQLCrs3 Cursor For sqlStm3;
  Exec SQL Open  SQLCrs3;
  Exec SQL Fetch next from sqlCrs3 into :totalNumberOfRows;
  Exec SQL Close SQLCrs3;

  // the output queues the command asked for go inside, on the catalog's own columns
  sqlStm += QueueWhere(otqNmeFlt:otqLibFlt) + ')';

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


// Print the list: the report prompt, then the output options (RMTOTQBR). In a batch job the driver prints with the
// defaults and shows no screen.
Dcl-Proc PrintList;

  Reset rmtOtqBrDs;
  rmtOtqBrDs.otqNme = otqNmeFlt;
  rmtOtqBrDs.otqLib = otqLibFlt;
  RMTOTQBR(keyPressed:rmtOtqBrDs);

  If keyPressed <> 'F3';
    keyPressed = '';
  EndIf;

End-Proc;


// This routine gets run when the program is first started, this gets called again if F5=Refresh is used
Dcl-Proc ProgramInitialization;

  // Open the screen DSPF if it is not already open
  If not %open(RMTOTQF1);
    Open RMTOTQF1;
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

  // positition cursor to the search field
  $GetFieldLocation(PgmNme:'schVal':outRow:outCol);

  // Sorted by library and queue
  Clear filterDs;
  filterDs.SrtCde = 1;

  // the list only shows queues: the options run commands, nothing here is changed
  mde='Inquiry';

  // Get Valid SFL Options and Function keys data structures
  optDs = $GetSFLOptions(psdsPgmNam:option:79);
  options = $NextSFLOption(optDs);
  fncDs = $GetFunctionKeys(psdsPgmNam:option:optDs:79);
  fncKeys = $NextFunctionKeys(fncDs);

  LoadSFL();

End-Proc;


// Copies in procedures SetSrtCde and PositionSFL, these get built automatically by the screen pre-processor
/copy QSRC,RMTOTQD1_2


// Copies in procedures SaveOptions, PopOptions, SoprtOptions and Get Options
// These never change so no point in duplicating the code in each program
/Copy APLLIB/QSRC,$options


// QueueWhere: the output queues to list, shared with the report RMTOTQB1
/Copy QSRC,RMTOTQWH
