**FREE
Ctl-Opt Option(*SrcStmt:*nounref) DftActGrp(*No) ActGrp(*New) BndDir('APLLIB/APLLIB') main(Main);

// Curl Email History - List
// Every email SNDCURLEML has tried to send, newest first: 5=View (then Enter for the server conversation),
// 6=Resend to the same addresses, 7=Forward to other addresses (yours to start with).
// F13 filters it (CRLLOGDZ): statuses to include or exclude, a range of times sent, part of a To address.
// The log id is not shown (12/09, Tim: users don't know what it is); it stays the hidden key. So options cannot
// be typed on the position-to line, which has no log id to act on.

Dcl-F CRLLOGF1 WorkStn SFile(SFL:RRN1) InfDS(dspDs) UsrOpn;

/Copy APLLIB/QSRC,BASFNCV1PR // prototypes for all #$ procedures
/Copy APLLIB/QSRC,APLSRVV1PR // prototypes for $ procedures used for template programs
/Copy QSRC,CRLLOGD1_@ // auto generated data structures for field attribute fields
/Copy QSRC,CRLLOGD1PR // Always include the prototype for the current program
/Copy QSRC,CRLLOGB0PR // Curl email history - navigator
/Copy QSRC,CRLLOGDZPR // Curl email history - filter

Dcl-S RRN1   Like(OutRRN1); // the relative record number for the SFL
Dcl-S RRN1SV Like(OutRRN1); // the relative record number for the SFL
Dcl-S CurrentRow packed(9); // the postion in the data set for the start of the current screen
Dcl-S NumberOfRows packed(9); // the total number of rows in the data set
Dcl-S totalNumberOfRows packed(9); // the total number of rows in the dataset before the the filters are applied

Dcl-S schSav Like(schVal); // used to see if the search field changed, which forces a SFL reload

Dcl-Ds filterDs ExtName('CRLLOGFZ') Qualified Inz End-Ds; // the filters and sort from F13, CRLLOGDZ
Dcl-Ds filterDsSave LikeDs(filterDs); // to see whether the filters changed, which reloads the list

Dcl-S option  like(APLDCT.OPTION); // global variable to store the option parameter in

Dcl-S sqlStm Varchar(5120); // used for the select statment for the fields
Dcl-S sqlStmCnt like(sqlStm); // used to get the count of total records
Dcl-S orderBy Varchar(1024); // used to build the order by clause
Dcl-S Where Char(5); // used to change the first where to an and after the first use
Dcl-S crlLogIdn like(APLDCT.CRLLOGIDN);
Dcl-S filterWhere Varchar(2000); // the filters, as a where clause on CRLLOG

Dcl-S dataEntered Ind; // set on if anything is entered on the screen
Dcl-S Selects  Ind; // $options reads these; the history has no select mode, so they stay off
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
  Dcl-Pi *n ExtPgm('CRLLOGD1');
    pmrOption Like(APLDCT.OPTION) options(*nopass);
    pmrKeyPressed Like(keyPressed) options(*nopass);
    pmrSchVal Like(APLDCT.SCHVAL) options(*nopass);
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
    ElseIf keyPressed = 'F13';
      Filter();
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

  Close CRLLOGF1;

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

  // Check for entries on the first line and process them: it only positions the list (no options, see the top)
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
      crlLogIdn  = optionsArray(1).key;
      Sel  = optionsArray(1).option;
      positionToKey = optionsArray(1).key;
      ProcessLine();
      PopOptions();
      If keyPressed = 'F3' or keyPressed = 'F12';
        Leave;
      EndIf;
    EndDo;
  EndIf;

  // rebuild subfile so the options are set correct again, and a resent email shows at the top
  LoadSFL();

End-Proc;


// Process SFL Options
// Anything that needs to happen based on the SFL option is handled in the navigator CRLLOGB0
Dcl-Proc ProcessLine;
  If sel <> '';
    dataEntered = *on;
  EndIf;

  // Handle position to
  If Sel = '8';
    pos=sflFields;
    SetSrtCde();

    // Handle all other options via the B0 program
  ElseIf Sel <> '';
    CRLLOGB0(crlLogIdn:Sel:keyPressed);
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

  // the position-to line has no log id, so there is nothing for an option to act on (see the top)
  If Sel1 <> '';
    $ErrorMessage('':'Options are not allowed on the position to line. Type the option beside an email.':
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
    If dta(i).Key <> 0;
      Eval-Corr sflFields = dta(i);
      Sel = GetOption(dta(i).key);
      // make the row red if the email was not sent: refused, blocked or failed
      If stsDes in %list('Refused':'Blocked':'Error');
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

  // build order by first, it is used in the regular and position to SQL.
  // The time sent sorts newest first; the other columns sort A-Z, newest first within a value. By the time
  // sent, not the log id: a log id is not always in time order (12/11, Tim's test: backdated rows).
  If filterDs.SrtCde <= 1;
    orderBy = 'Order By CrtDte desc, key desc';
  Else;
    orderBy = 'Order By ' + %trim(orderByDS.value(filterDs.SrtCde))+', CrtDte desc, key desc';
  EndIf;

  If schval <> schSav;
    CurrentRow = 0;
    dataEntered = *on;
  EndIf;
  schSav = SchVal;

  Where = 'Where';

  sqlStm = '+
    Select *  +
    From ( +
      Select +
        CRLLOG.CrlLogIdn Key, +
        cast(varchar_format(CRLLOG.CrtDtm,''YYYY-MM-DD HH24:MI'') as char(16)) CrtDte, +
        cast(coalesce(Sts.EnmDes,CRLLOG.EmlSts) as char(8)) StsDes, +
        cast(CRLLOG.TorLst as char(40)) TorLst, +
        cast(CRLLOG.SbjTxt as char(45)) SbjTxt, +
        cast(CRLLOG.CrtUsr as char(10)) CrtUsr +
      From CRLLOG +
      left join DCTVAL Sts on (Sts.DctNme,Sts.fldNme,Sts.enmVal)=(''APLDCT'',''EMLSTS'',CRLLOG.EmlSts)';

  // Get the total number of records before any filters, this is used for a message at the bottom
  // (the inner select is still open here, so it is closed twice)
  sqlStmCnt = 'Select count(*) from (' + sqlStm + '))';
  Exec SQL Prepare sqlStm3 From :sqlStmCnt;
  Exec SQL Declare SQLCrs3 Cursor For sqlStm3;
  Exec SQL Open  SQLCrs3;
  Exec SQL Fetch next from sqlCrs3 into :totalNumberOfRows;
  Exec SQL Close SQLCrs3;

  // the filters go inside, where the whole To list and the timestamp are
  BuildFilter();
  sqlStm += filterWhere + ')';

  // Select Search Values
  If SchVal > '';
    sqlStm += ' ' + Where + $BuildSearch(pgmNme:SchVal);
    Where = 'and';
  EndIf;

  // handle position to if any position to values are entered
  If pos <> posDefault;
    If pos.CrtDte <> '';
      PositionNewestFirst();
    Else;
      PositionSFL();
    EndIf;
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


// Position to a time sent. SC's PositionSFL counts the rows before the value in an A-Z list; the time sent lists
// newest first, so the rows before it are the newer ones.
Dcl-Proc PositionNewestFirst;
  Dcl-S SQLStmNew Varchar(10000);

  SQLStmNew = 'Select count(*) from (' + sqlStm;

  // a date, or a date and time, as far as it was typed: 2026-12-08 positions to the newest email of that day
  SQLStmNew += ' ' + Where + ' substr(CrtDte, 1, ' + %char(%len(%trim(pos.CrtDte))) + ') > '''
             + %scanrpl('''':'''''':%trim(pos.CrtDte)) + '''';
  SQLStmNew += ')';

  Exec SQL Prepare SQLStmNew From :SQLStmNew;
  Exec SQL Declare SQLCrsNew Cursor For SQLStmNew;
  Exec SQL Open SQLCrsNew;
  Exec SQL Fetch next from SQLCrsNew into :currentRow;
  Exec SQL Close SQLCrsNew;

  Clear Pos;

End-Proc;


// The filters from F13 as a where clause on CRLLOG. The statuses were checked against the EMLSTS descriptions
// and the dates by FilterTimestamp in CRLLOGDZ; quotes are doubled anyway.
Dcl-Proc BuildFilter;
  Dcl-S list Varchar(200);
  Dcl-S fromTime Timestamp;
  Dcl-S toTime Timestamp;
  Dcl-S andOr Varchar(7);

  filterWhere = '';
  andOr = ' Where ';

  list = StatusList(filterDs.StsIn1:filterDs.StsIn2:filterDs.StsIn3:filterDs.StsIn4:filterDs.StsIn5);
  If list <> '';
    filterWhere += andOr + 'ucase(coalesce(Sts.EnmDes,CRLLOG.EmlSts)) in (' + list + ')';
    andOr = ' and ';
  EndIf;
  list = StatusList(filterDs.StsEx1:filterDs.StsEx2:filterDs.StsEx3:filterDs.StsEx4:filterDs.StsEx5);
  If list <> '';
    filterWhere += andOr + 'ucase(coalesce(Sts.EnmDes,CRLLOG.EmlSts)) not in (' + list + ')';
    andOr = ' and ';
  EndIf;

  If filterDs.FrmDte <> '' or filterDs.FrmTim <> '';
    If FilterTimestamp(filterDs.FrmDte:filterDs.FrmTim:'F':fromTime) = '';
      filterWhere += andOr + 'CRLLOG.CrtDtm >= ''' + %char(fromTime) + '''';
      andOr = ' and ';
    EndIf;
  EndIf;
  If filterDs.ToDte <> '' or filterDs.ToTim <> '';
    If FilterTimestamp(filterDs.ToDte:filterDs.ToTim:'T':toTime) = '';
      filterWhere += andOr + 'CRLLOG.CrtDtm <= ''' + %char(toTime) + '''';
      andOr = ' and ';
    EndIf;
  EndIf;

  If filterDs.TorLst <> '';
    // every To address is in CRLLGI; the log row holds only the first 512 characters of them
    filterWhere += andOr + '(ucase(CRLLOG.TorLst) like ''%' +
                   %upper(%scanrpl('''':'''''':%trim(filterDs.TorLst))) + '%'' or exists (select 1 from CRLLGI i ' +
                   'where i.CrlLogIdn = CRLLOG.CrlLogIdn and i.ItmTyp = ''T'' and ucase(i.ItmVal) like ''%' +
                   %upper(%scanrpl('''':'''''':%trim(filterDs.TorLst))) + '%''))';
    andOr = ' and ';
  EndIf;

End-Proc;


// Statuses as a list for IN: 'ACCEPTED','REFUSED'
Dcl-Proc StatusList;
  Dcl-Pi *n Varchar(200);
    status1 Char(10) Const;
    status2 Char(10) Const;
    status3 Char(10) Const;
    status4 Char(10) Const;
    status5 Char(10) Const;
  End-Pi;
  Dcl-S list Varchar(200);
  Dcl-S statuses Char(10) Dim(5);
  Dcl-S i Int(10);

  statuses(1) = status1;
  statuses(2) = status2;
  statuses(3) = status3;
  statuses(4) = status4;
  statuses(5) = status5;
  For i = 1 To 5;
    If statuses(i) <> '';
      If list <> '';
        list += ',';
      EndIf;
      list += '''' + %upper(%scanrpl('''':'''''':%trim(statuses(i)))) + '''';
    EndIf;
  EndFor;
  Return list;

End-Proc;


// Prompt for filters and reload the SFL
Dcl-Proc Filter;

  filterDsSave = filterDs;
  CRLLOGDZ(filterDs:keyPressed);

  If keyPressed = 'F3';
  ElseIf keyPressed = 'F12';
    keyPressed = '';
  ElseIf filterDsSave <> filterDs;
    CurrentRow = 0;
    LoadSFL();
  EndIf;

End-Proc;


// This routine gets run when the program is first started, this gets called again if F5=Refresh is used
Dcl-Proc ProgramInitialization;

  // Open the screen DSPF if it is not already open
  If not %open(CRLLOGF1);
    Open CRLLOGF1;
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

  // Sets the default filter options: newest first
  Clear filterDs;
  filterDs.SrtCde = 1;

  // the history only shows emails: there is nothing to add or change
  mde='Inquiry';

  // Get Valid SFL Options and Function keys data structures
  optDs = $GetSFLOptions(psdsPgmNam:option:132);
  options = $NextSFLOption(optDs);
  fncDs = $GetFunctionKeys(psdsPgmNam:option:optDs:132);
  fncKeys = $NextFunctionKeys(fncDs);

  LoadSFL();

End-Proc;


// Copies in procedures SetSrtCde and PositionSFL, these get built automatically by the screen pre-processor
/copy QSRC,CRLLOGD1_2


// Copies in procedures SaveOptions, PopOptions, SoprtOptions and Get Options
// These never change so no point in duplicating the code in each program
/Copy APLLIB/QSRC,$options


// FilterTimestamp: a filter's date and time as a timestamp, shared with CRLLOGDZ
/Copy QSRC,CRLLOGDZTS
