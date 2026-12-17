**Free
Ctl-Opt Option(*SrcStmt:*nounref) DftActGrp(*No) ActGrp(*Caller) BndDir('APLLIB/APLLIB') Main(Main);

// Curl Email Parameters - Log and Copies
// Who a system may email, how long the log, the server conversation and the resend copies are kept (the
// purge program goes by these), and where the copies go.

Dcl-F CRLPRMF3 WORKSTN InfDS(dspDs) UsrOpn;

/Copy APLLIB/QSRC,BASFNCV1PR // prototypes for all #$ procedures
/Copy APLLIB/QSRC,APLSRVV1PR // prototypes for $ procedures used for template programs
/Copy QSRC,CRLPRMD3_@ // auto generated data structures for field attribute fields
/Copy QSRC,CRLPRMD3PR // Always include the prototype for the current program
/Copy QSRC,DCTVALDPPR
/Copy QSRC,DCTVALBPPR

// Data structure used to read SQL into
Dcl-Ds dta Qualified;
  SysNme    Like(APLDCT.SysNme);
  Des       Like(APLDCT.Des);
  AlwDmn    Char(100);
  LogDys    Like(APLDCT.LogDys);
  DtlDys    Like(APLDCT.DtlDys);
  CpyEmlDes Char(20);
  CpyDys    Like(APLDCT.CpyDys);
  CpyMax    Like(APLDCT.CpyMax);
  CpyPth    Char(100);
  AcvDes    Like(APLDCT.AcvDes);
  CrtStr    Like(APLDCT.CrtStr);
  MntStr    Like(APLDCT.MntStr);
End-Ds;

Dcl-S pmrCrlPrmIdn Like(APLDCT.CrlPrmIdn);
Dcl-S option like(APLDCT.option);
Dcl-S protectDta Ind;
Dcl-S cpyEml Like(APLDCT.CpyEml);

Dcl-Ds dspVal ExtName('CRLPRMF3') Inz End-Ds;

Exec SQL Set Option Commit = *none, UsrPrf = *owner, DatFmt = *ISO, DynUsrPrf = *owner, CloSQLCsr = *endmod;

// Main program loop
Dcl-Proc Main;
  Dcl-Pi *n ExtPgm('CRLPRMD3');
    pmr1CrlPrmIdn Like(APLDCT.CrlPrmIdn);
    pmrOption Like(APLDCT.option);
    pmrKeyPressed Like(keyPressed);
  End-Pi;

  pmrCrlPrmIdn = pmr1CrlPrmIdn;
  option = pmrOption;

  $securityDs = $Security(psDsPgmNam:psDsUsrPrf:option);
  If not $securityDs.allowed;
    #$SNDMSG('Not authorized to program');
    Return;
  EndIf;

  InitializeProgram();

  DoU keyPressed = 'F3' or keyPressed = 'F12';
    DisplayScreen();

    If not $ValidKeyPressed(keyPressed:fncDs);
      $ErrorMessage('APL0001':keyPressed);
      iter;
    ElseIf keyPressed = 'F3'; // F3=Exit
      Leave;
    ElseIf keyPressed = 'F4'; // F4=Prompt
      Prompt();
    ElseIf keyPressed = 'F5';  // F5=Refresh
      InitializeProgram();
    ElseIf keyPressed = 'F12'; // F12=Cancel
      Leave;
    ElseIf mde = 'Display'; // If in display mode, don't validate or update, just leave
      Leave;
    ElseIf ValidateScreen(); // Validate screen entry
      iter;
    ElseIf not UpdateScreen(); // If no errors process screen updates
      Leave;
    EndIf;
  EndDo;

  pmrKeyPressed = keyPressed;
  Close CRLPRMF3;

End-Proc;


// Display Screen
// *** Do not change anything in here ***
Dcl-Proc DisplayScreen;

  Write MSGCTL;

  outRowScr = outRow;
  outColScr = outCol;

  Exfmt SCREEN;

  keyPressed = $ReturnKey(dspDs.key);

  outRow = csrRow;
  outCol = csrCol;

  $ClearMessages();

  SetAttributes();

End-Proc;


// Set Field Attributes
Dcl-Proc SetAttributes;

  If protectDta;
    FldAtrDta = *allx'A2';    // @PrWht
  Else;
    Clear FldAtrDta;
  EndIf;

  // make the status red if inactive
  If acvDes = 'Inactive';
    $SetAttribute(acvDes@:'Red');
  Else;
    $SetAttribute(acvDes@:'');
  EndIf;

End-Proc;


// Validate screen
Dcl-Proc ValidateScreen;
  Dcl-Pi *n Ind;
  End-Pi;
  Dcl-S Error Ind;
  Dcl-S pmEnmVal Like(APLDCT.EnmVal);
  Dcl-S pmEnmDes Like(APLDCT.EnmDes);
  Dcl-S pmKeyPressed Like(keyPressed);
  Dcl-S domain Varchar(100);
  Dcl-S start Int(10);
  Dcl-S stop Int(10);

  Error = *off;

  found=*off;
  Exec SQL Select '1' Into :found From CRLPRM Where CrlPrmIdn = :pmrCrlPrmIdn;
  If not found;
    $ErrorMessage('':'Error - record not found.':Error);
    Return Error;
  EndIf;

  If protectDta;
    Return Error;
  EndIf;

  // Allowed domains: *ANY, or domain names separated by blanks
  If %upper(%trim(AlwDmn)) <> '*ANY';
    start = 1;
    DoW start <= %len(%trimr(AlwDmn));
      If %subst(AlwDmn:start:1) = ' ';
        start += 1;
        Iter;
      EndIf;
      stop = %scan(' ':AlwDmn:start);
      If stop = 0;
        stop = %len(AlwDmn) + 1;
      EndIf;
      domain = %subst(AlwDmn:start:stop - start);
      If %check('abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.-':domain) > 0
         or %scan('.':domain) = 0 or %subst(domain:1:1) = '.' or %subst(domain:1:1) = '-';
        $ErrorMessage('':'Not a domain: ' + domain + '. Separate domains with blanks, like example.com.'
                     :Error:alwDmn@:'alwDmn':outRow:outCol:psDsPgmNam);
        Leave;
      EndIf;
      start = stop;
    EndDo;
  EndIf;

  // the detail and the copies go with the log row, so they cannot outlast it
  If LogDys > 0 and (DtlDys = 0 or DtlDys > LogDys);
    $ErrorMessage('':'Detail Days must be 1 to Log Days (' + %char(LogDys) + ').'
                 :Error:dtlDys@:'dtlDys':outRow:outCol:psDsPgmNam);
  EndIf;

  // Keep copies, auto prompt first if not valid, handles ?
  pmEnmVal = '';
  pmEnmDes = cpyEmlDes;
  DCTVALBP('APLDCT':'CPYEML':pmEnmVal:pmEnmDes:pmKeyPressed);
  cpyEml = pmEnmVal;
  If cpyEmlDes <> pmEnmDes;
    cpyEmlDes = pmEnmDes;
    Error = *on;
  EndIf;
  If not $ValidEnmDes(#$UPIFY(cpyEmlDes):'APLDCT':'CPYEML');
    $ErrorMessage('DCT1002':'':Error:cpyEmlDes@:'cpyEmlDes':outRow:outCol:psDsPgmNam);
  EndIf;

  If cpyEml = 'Y' and LogDys > 0 and (CpyDys = 0 or CpyDys > LogDys);
    $ErrorMessage('':'Copy Days must be 1 to Log Days (' + %char(LogDys) + ').'
                 :Error:cpyDys@:'cpyDys':outRow:outCol:psDsPgmNam);
  EndIf;

  If CpyPth <> '' and (%subst(CpyPth:1:1) <> '/' or %scan(' ':%trim(CpyPth)) > 0 or %trim(CpyPth) = '/');
    $ErrorMessage('':'Enter the copy folder''s full IFS path, like /sndcurleml, with no blanks.'
                 :Error:cpyPth@:'cpyPth':outRow:outCol:psDsPgmNam);
  EndIf;

  Return Error;

End-Proc;


// Save the screen
Dcl-Proc UpdateScreen;
  Dcl-Pi *n Ind;
  End-Pi;
  Dcl-S error Ind;

  error = *off;

  If option = '2';
    Exec SQL
      Update CRLPRM
      Set ( AlwDmn, LogDys, DtlDys, CpyEml, CpyDys, CpyMax, CpyPth)
        = (rtrim(:AlwDmn), :LogDys, :DtlDys, :cpyEml, :CpyDys, :CpyMax, rtrim(:CpyPth))
      Where CrlPrmIdn = :pmrCrlPrmIdn;
    If sqlState > '02';
      $ErrorMessage(#$SQLMSGID(sqlCode):sqlErrmc:error);
    EndIf;
  EndIf;

  Return error;

End-Proc;


// Handle prompt key (F4)
Dcl-Proc Prompt;
  Dcl-S pmEnmVal Like(APLDCT.EnmVal);
  Dcl-S pmEnmDes Like(APLDCT.EnmDes);

  If not protectDta and CsrFld = 'CPYEMLDES';
    DCTVALDP('APLDCT':'CPYEML':pmEnmVal:pmEnmDes:keyPressed);
    If keyPressed = 'ENTER';
      CpyEmlDes = pmEnmDes;
    EndIf;
  Else;
    $ErrorMessage('DCT0004');
  EndIf;

End-Proc;


// Initialization subroutine, also called for a F5=Refresh
Dcl-Proc InitializeProgram;

  If not %open(CRLPRMF3);
    Open CRLPRMF3;
  EndIf;

  Clear dspVal;

  callStk = 'MAIN';
  pgmNme = psdsPgmNam;

  fncDs = $GetFunctionKeys(psdsPgmNam);
  fncKeys = $NextFunctionKeys(fncDs);

  // only revise changes anything; every other option shows the screen
  protectDta = *on;
  If option = '2';
    mde = 'Revise';
    protectDta = *off;
    $GetFieldLocation(psdsPgmNam:'ALWDMN':outRow:outCol);
  Else;
    mde = 'Display';
    $GetFieldLocation(psdsPgmNam:'ALWDMN':outRow:outCol);
  EndIf;

  Clear dta;
  Exec SQL
    Select p.SysNme, p.Des, p.AlwDmn, p.LogDys, p.DtlDys, coalesce(cpy.EnmDes, p.CpyEml), p.CpyDys, p.CpyMax,
           p.CpyPth, coalesce(acv.EnmDes,'Error'),
           to_char(p.crtDtm, 'YYYY-MM-DD HH24:MI:SS') || ' ' || trim(p.crtUsr) || ' ' || trim(p.crtJob) || ' '
             || trim(p.crtPgm),
           to_char(p.mntDtm, 'YYYY-MM-DD HH24:MI:SS') || ' ' || trim(p.mntUsr) || ' ' || trim(p.mntJob) || ' '
             || trim(p.mntPgm)
    Into :dta
    From CRLPRM p
    left join DCTVAL as cpy on (cpy.DctNme,cpy.fldNme,cpy.enmVal) = ('APLDCT','CPYEML',p.CpyEml)
    left join DCTVAL as acv on (acv.DctNme,acv.fldNme,acv.enmVal) = ('APLDCT','ACVROW',p.AcvRow)
    Where CrlPrmIdn = :pmrCrlPrmIdn;
  Eval-Corr dspVal = dta;
  sysNme = dta.sysNme;
  des = dta.des;
  acvDes = dta.acvDes;
  crtStr = dta.crtStr;
  mntStr = dta.mntStr;

  SetAttributes();

End-Proc;
