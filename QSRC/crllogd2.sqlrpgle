**Free
Ctl-Opt Option(*SrcStmt:*nounref) DftActGrp(*No) ActGrp(*Caller) BndDir('APLLIB/APLLIB') Main(Main);

// Curl Email History - Email
// Everything the log holds about one email, display only. Enter goes on to its conversation with the server
// (CRLLOGD3, through the navigator); F3 and F12 go back.

Dcl-F CRLLOGF2 WORKSTN InfDS(dspDs) UsrOpn;

/Copy APLLIB/QSRC,BASFNCV1PR // prototypes for all #$ procedures
/Copy APLLIB/QSRC,APLSRVV1PR // prototypes for $ procedures used for template programs
/Copy QSRC,CRLLOGD2_@ // auto generated data structures for field attribute fields
/Copy QSRC,CRLLOGD2PR // Always include the prototype for the current program

// The SQL reads straight into the screen fields: each subfield is a field of CRLLOGF2, in the select's order
Dcl-Ds dta;
  LogIdn    Zoned(9:0);
  OrgLogIdn Zoned(9:0);
  StsDes    Char(8);
  SntStr    Char(100);
  SndPgm    Char(10);
  SysNme    Char(8);
  CrlCde    Zoned(5:0);
  EmlSze    Zoned(11:0);
  FrmEml    Char(60);
  TorLst    Char(110);
  TorLst2   Char(110);
  CcrLst    Char(110);
  SbjTxt    Char(110);
  MsgTyp    Char(5);
  MsgPth    Char(110);
  AtaCnt    Zoned(3:0);
  AtaLst    Char(104);
  AtaLst2   Char(110);
  EmlSvr    Char(60);
  EmlPor    Zoned(5:0);
  EmlSec    Char(10);
  SgnMtd    Char(10);
  SgnUsr    Char(60);
  EmlMid    Char(110);
  SvrRpy    Char(110);
  ErrMsg    Char(110);
  ErrMsg2   Char(110);
  CpyPth    Char(100);
  EmlBdy    Char(110);
  EmlBdy2   Char(110);
End-Ds;

Dcl-S pmrCrlLogIdn Like(APLDCT.CrlLogIdn);
Dcl-S option like(APLDCT.option);

Exec SQL Set Option Commit = *none, UsrPrf = *owner, DatFmt = *ISO, DynUsrPrf = *owner, CloSQLCsr = *endmod;

// Main program loop
Dcl-Proc Main;
  Dcl-Pi *n ExtPgm('CRLLOGD2');
    pmr1CrlLogIdn Like(APLDCT.CrlLogIdn) Const;
    pmrOption Like(APLDCT.option) Const;
    pmrKeyPressed Like(keyPressed);
  End-Pi;

  pmrCrlLogIdn = pmr1CrlLogIdn;
  option = pmrOption;

  $securityDs = $Security(psDsPgmNam:psDsUsrPrf:option);
  If not $securityDs.allowed;
    #$SNDMSG('Not authorized to program');
    Return;
  EndIf;

  InitializeProgram();

  // display only: Enter, F3 and F12 all leave, and the navigator decides what comes next
  DoU keyPressed = 'F3' or keyPressed = 'F12' or keyPressed = 'ENTER';
    DisplayScreen();

    If not $ValidKeyPressed(keyPressed:fncDs);
      $ErrorMessage('APL0001':keyPressed);
      keyPressed = '';
      iter;
    EndIf;
  EndDo;

  pmrKeyPressed = keyPressed;
  Close CRLLOGF2;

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

  Clear FldAtrDta;

  // the status is red when the email was not sent: refused, blocked or failed
  If stsDes in %list('Refused':'Blocked':'Error');
    $SetAttribute(stsDes@:'Red');
  Else;
    $SetAttribute(stsDes@:'');
  EndIf;

End-Proc;


// Initialization subroutine
Dcl-Proc InitializeProgram;

  If not %open(CRLLOGF2);
    Open CRLLOGF2;
  EndIf;

  callStk = 'MAIN';
  pgmNme = psdsPgmNam;
  mde = 'Display';

  fncDs = $GetFunctionKeys(psdsPgmNam:option:*omit:132);
  fncKeys = $NextFunctionKeys(fncDs);

  // Long values are split over two lines; line feeds in the message show as blanks
  Clear dta;
  Exec SQL
    Select dec(l.CrlLogIdn, 9, 0), dec(l.OrgLogIdn, 9, 0), coalesce(sts.EnmDes, l.EmlSts),
           to_char(l.CrtDtm, 'YYYY-MM-DD HH24:MI:SS') || ' by ' || trim(l.CrtUsr) || ', job ' || trim(l.CrtJob),
           l.SndPgm, l.SysNme, dec(min(l.CrlCde, 99999), 5, 0), l.EmlSze, l.FrmEml,
           substring(l.TorLst, 1, 110), substring(l.TorLst, 111, 110), substring(l.CcrLst, 1, 110),
           substring(l.SbjTxt, 1, 110), l.MsgTyp, substring(l.MsgPth, 1, 110),
           l.AtaCnt, substring(l.AtaLst, 1, 104), substring(l.AtaLst, 105, 110),
           substring(l.EmlSvr, 1, 60), l.EmlPor, l.EmlSec, l.SgnMtd, substring(l.SgnUsr, 1, 60),
           substring(l.EmlMid, 1, 110), substring(l.SvrRpy, 1, 110),
           substring(l.ErrMsg, 1, 110), substring(l.ErrMsg, 111, 110), substring(l.CpyPth, 1, 100),
           substring(translate(l.EmlBdy, '  ', x'0D25'), 1, 110),
           substring(translate(l.EmlBdy, '  ', x'0D25'), 111, 110)
    Into :dta
    From CRLLOG l
    left join DCTVAL as sts on (sts.DctNme,sts.fldNme,sts.enmVal) = ('APLDCT','EMLSTS',l.EmlSts)
    Where l.CrlLogIdn = :pmrCrlLogIdn;
  If sqlState > '02';
    $ErrorMessage(#$SQLMSGID(sqlCode):sqlErrmc);
  ElseIf sqlState = '02000';
    $ErrorMessage('':'There is no email with this log id: it may have been purged.');
  EndIf;

  SetAttributes();

End-Proc;
