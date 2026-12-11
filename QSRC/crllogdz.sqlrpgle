**free
Ctl-Opt Option(*SrcStmt:*nounref) DftActGrp(*No) ActGrp(*Caller) BndDir('APLLIB/APLLIB') Main(Main);

// Curl Email History - Filter (F13 on the list, CRLLOGD1)
// Statuses to include or exclude, a range of times sent, part of a To address, and the sort.
// Dates may be *TODAY or *TODAY-n, kept as typed so the filter still means today tomorrow; CRLLOGD1 turns them
// into timestamps with FilterTimestamp in CRLLOGDZPR.

Dcl-F CRLLOGFZ WorkStn InfDS(dspDs) UsrOpn;

/Copy APLLIB/QSRC,BASFNCV1PR // prototypes for all #$ procedures
/Copy APLLIB/QSRC,APLSRVV1PR // prototypes for $ procedures used for template programs
/Copy QSRC,CRLLOGDZ_@ // auto generated data structures for field attribute fields
/Copy QSRC,CRLLOGDZPR // Always include the prototype for the current program
/Copy APLLIB/QSRC,DCTVALBPPR
/Copy APLLIB/QSRC,DCTVALDPPR

Dcl-Ds filterDs ExtName('CRLLOGFZ') Inz End-Ds;

Dcl-C MAX_SORT 5; // 1=Sent, 2=Status, 3=To, 4=Subject, 5=User: the list's columns

Exec SQL Set Option Commit = *none, UsrPrf = *owner, DatFmt = *ISO, DynUsrPrf = *owner, CloSQLCsr = *endmod;


Dcl-Proc Main;
  Dcl-Pi *n ExtPgm('CRLLOGDZ');
    pmrFlt Like(filterDs);
    pmrKeyPressed Like(keyPressed);
  End-Pi;

  filterDs = pmrFlt;

  ProgramInitialization();

  DoU keyPressed = 'F3' or keyPressed = 'F12';

    DisplayScreen();

    If not $ValidKeyPressed(keyPressed:fncDs);
      $ErrorMessage('APL0001');
      Iter;
    ElseIf keyPressed = 'F3';
      Leave;
    ElseIf keyPressed = 'F4';
      Prompt();
    ElseIf keyPressed = 'F5';
      filterDs = pmrFlt;
    ElseIf keyPressed = 'F12';
      Leave;
    ElseIf ValidateScreen();
      Iter;
    Else;
      pmrFlt = filterDs;
      Leave;
    EndIf;
  EndDo;

  pmrKeyPressed = keyPressed;
  Close CRLLOGFZ;

End-Proc;


// Write message SFL, Display the screen, reset errors
// *** Do not change anything in here ***
Dcl-Proc DisplayScreen;

  Write MSGCTL;

  // the screen fields are in filterDs, so the cursor fields are zoned: see DCTMSTDZ
  outRowScr = outRow;
  outColScr = outCol;

  Exfmt SCREEN;

  keyPressed = $ReturnKey(dspDs.key);

  outRow = csrRow;
  outCol = csrCol;

  If csrFld <> '';
    $GetFieldLocation(PgmNme:csrFld:outRow:outCol:*omit:CSRRCD);
  EndIf;

  $ClearMessages();

  Clear FldAtrDta;

End-Proc;


// F4: list the statuses
Dcl-Proc Prompt;
  Dcl-S pmEnmVal Like(APLDCT.EnmVal);
  Dcl-S pmEnmDes Like(APLDCT.EnmDes);
  Dcl-S pmKeyPressed Like(keyPressed);

  If %subst(CsrFld:1:5) = 'STSIN' or %subst(CsrFld:1:5) = 'STSEX';
    DCTVALDP('APLDCT':'EMLSTS':pmEnmVal:pmEnmDes:pmKeyPressed);
    If pmKeyPressed = 'ENTER';
      Select;
        When CsrFld = 'STSIN1';
          StsIn1 = pmEnmDes;
        When CsrFld = 'STSIN2';
          StsIn2 = pmEnmDes;
        When CsrFld = 'STSIN3';
          StsIn3 = pmEnmDes;
        When CsrFld = 'STSIN4';
          StsIn4 = pmEnmDes;
        When CsrFld = 'STSIN5';
          StsIn5 = pmEnmDes;
        When CsrFld = 'STSEX1';
          StsEx1 = pmEnmDes;
        When CsrFld = 'STSEX2';
          StsEx2 = pmEnmDes;
        When CsrFld = 'STSEX3';
          StsEx3 = pmEnmDes;
        When CsrFld = 'STSEX4';
          StsEx4 = pmEnmDes;
        When CsrFld = 'STSEX5';
          StsEx5 = pmEnmDes;
      EndSl;
    EndIf;
  Else;
    $ErrorMessage('APL0002');
  EndIf;

End-Proc;


// Validate anything entered on the screen
Dcl-Proc ValidateScreen;
  Dcl-Pi *n Ind;
  End-Pi;
  Dcl-S error Ind;
  Dcl-S fromTime Timestamp;
  Dcl-S toTime Timestamp;
  Dcl-S problem Varchar(100);

  error = *off;

  // % would change the meaning of the LIKE the list builds
  TorLst = %scanrpl('%':'':TorLst);

  Status(StsIn1:StsIn1@:'StsIn1':error);
  Status(StsIn2:StsIn2@:'StsIn2':error);
  Status(StsIn3:StsIn3@:'StsIn3':error);
  Status(StsIn4:StsIn4@:'StsIn4':error);
  Status(StsIn5:StsIn5@:'StsIn5':error);
  Status(StsEx1:StsEx1@:'StsEx1':error);
  Status(StsEx2:StsEx2@:'StsEx2':error);
  Status(StsEx3:StsEx3@:'StsEx3':error);
  Status(StsEx4:StsEx4@:'StsEx4':error);
  Status(StsEx5:StsEx5@:'StsEx5':error);

  // dates and times: *TODAY in capitals, so it reads the same on the list's message
  If %upper(%subst(FrmDte:1:6)) = '*TODAY';
    FrmDte = %upper(FrmDte);
  EndIf;
  If %upper(%subst(ToDte:1:6)) = '*TODAY';
    ToDte = %upper(ToDte);
  EndIf;

  problem = FilterTimestamp(FrmDte:FrmTim:'F':fromTime);
  If problem <> '';
    If %scan('time':problem) = 1;
      $ErrorMessage('':'Sent From: ' + problem:error:FrmTim@:'FrmTim':outRow:outCol:psDsPgmNam);
    Else;
      $ErrorMessage('':'Sent From: ' + problem:error:FrmDte@:'FrmDte':outRow:outCol:psDsPgmNam);
    EndIf;
  EndIf;
  problem = FilterTimestamp(ToDte:ToTim:'T':toTime);
  If problem <> '';
    If %scan('time':problem) = 1;
      $ErrorMessage('':'Sent To: ' + problem:error:ToTim@:'ToTim':outRow:outCol:psDsPgmNam);
    Else;
      $ErrorMessage('':'Sent To: ' + problem:error:ToDte@:'ToDte':outRow:outCol:psDsPgmNam);
    EndIf;
  EndIf;
  If not error and (FrmDte <> '' or FrmTim <> '') and (ToDte <> '' or ToTim <> '') and fromTime > toTime;
    $ErrorMessage('':'Sent From is after Sent To.':error:FrmDte@:'FrmDte':outRow:outCol:psDsPgmNam);
  EndIf;

  If SrtCde < 1 or SrtCde > MAX_SORT;
    $ErrorMessage('':'Sort By is 1 to ' + %char(MAX_SORT) + '.':error:SrtCde@:'SrtCde':outRow:outCol:psDsPgmNam);
  EndIf;

  Return error;

End-Proc;


// A status must be one of the EMLSTS descriptions. A part of one is completed, or prompted when it matches more
// than one, like the other APLLIB filters.
Dcl-Proc Status;
  Dcl-Pi *n;
    description Char(10);
    attribute Char(1);
    screenField Char(10) Const;
    error Ind;
  End-Pi;
  Dcl-S pmEnmVal Like(APLDCT.EnmVal);
  Dcl-S pmEnmDes Like(APLDCT.EnmDes);
  Dcl-S pmKeyPressed Like(keyPressed);

  If description = '';
    Return;
  EndIf;

  pmEnmVal = '';
  pmEnmDes = description;
  DCTVALBP('APLDCT':'EMLSTS':pmEnmVal:pmEnmDes:pmKeyPressed);
  If description <> pmEnmDes;
    description = pmEnmDes;
    error = *on;
  EndIf;
  If not $ValidEnmDes(#$UPIFY(description):'APLDCT':'EMLSTS');
    $ErrorMessage('DCT1002':'':error:attribute:screenField:outRow:outCol:psDsPgmNam);
  EndIf;

End-Proc;


// This routine gets run when the program is first started
Dcl-Proc ProgramInitialization;
  Dcl-S option Like(APLDCT.Option);

  If not %open(CRLLOGFZ);
    Open CRLLOGFZ;
  EndIf;

  callStk = 'MAIN';
  pgmNme = psdsPgmNam;

  $GetFieldLocation(PgmNme:'StsIn1':outRow:outCol);

  fncDs = $GetFunctionKeys(psdsPgmNam:option:*omit:132);
  fncKeys = $NextFunctionKeys(fncDs);

End-Proc;


/Copy QSRC,CRLLOGDZTS // FilterTimestamp: a filter's date and time as a timestamp, shared with CRLLOGD1
