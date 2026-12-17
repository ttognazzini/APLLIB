**FREE
Ctl-Opt Option(*SrcStmt:*nounref) DftActGrp(*No) ActGrp(*Caller) BndDir('APLLIB/APLLIB') Main(Main);

// Curl Email History - Server Conversation
// The email's conversation with the server as curl traced it (CRLLGD), display only. SNDCURLEML keeps at most
// 5000 lines an email, so the whole conversation is loaded at once and the system pages it. Lines over 121
// characters are cut off. Enter, F3 and F12 all leave.
// With no conversation, its lines say why instead (NoConversation): it never reached a server, it is still being
// sent, or the purge removed it.

Dcl-F CRLLOGF3 WorkStn SFile(SFL:RRN1) InfDS(dspDs) UsrOpn;

/Copy APLLIB/QSRC,BASFNCV1PR // prototypes for all #$ procedures
/Copy APLLIB/QSRC,APLSRVV1PR // prototypes for $ procedures used for template programs
/Copy QSRC,CRLLOGD3_@ // auto generated data structures for field attribute fields
/Copy QSRC,CRLLOGD3PR // Always include the prototype for the current program

Dcl-C SFL_SIZE 5001; // SFLSIZ in CRLLOGF3

Dcl-S RRN1 Like(OutRRN1); // the relative record number for the SFL
Dcl-S pmrCrlLogIdn Like(APLDCT.CrlLogIdn);
Dcl-S option like(APLDCT.option);
Dcl-S rows int(10);
Dcl-S i int(10);

Exec SQL Set Option Commit = *none, UsrPrf = *owner, datfmt = *ISO, DynUsrPrf = *owner, CloSQLCsr = *endmod;

// Program entry procedure
Dcl-Proc Main;
  Dcl-Pi *n ExtPgm('CRLLOGD3');
    pmr1CrlLogIdn Like(APLDCT.CrlLogIdn) Const;
    pmrOption Like(APLDCT.option) Const;
    pmrKeyPressed Like(keyPressed);
  End-Pi;

  pmrCrlLogIdn = pmr1CrlLogIdn;
  option = pmrOption;

  $securityDs = $Security(psdsPgmNam:psdsUsrPrf:option);
  If not $securityDs.allowed;
    #$SNDMSG('Not authorized to program');
    Return;
  EndIf;

  ProgramInitialization();

  DoU keyPressed = 'F3' or keyPressed = 'F12' or keyPressed = 'ENTER';
    DisplayScreen();

    If not $ValidKeyPressed(keyPressed:fncDs);
      $ErrorMessage('APL0001':keyPressed);
      keyPressed = '';
      iter;
    EndIf;
  EndDo;

  Close CRLLOGF3;
  pmrKeyPressed = keyPressed;

End-Proc;


// Write message SFL, Display the screen, reset errors
Dcl-Proc DisplayScreen;

  // Load message SFL
  Write MSGCTL;

  // Actually Display the Screen
  Write FOOTER;
  Exfmt SFLCTL;

  // Convert key pressed to alpha key pressed, always leave this here
  keyPressed=$ReturnKey(dspDs.key);

  // keep the page the cursor is on
  If CsrRRN1 = 0;
    OutRRN1 = 1;
  Else;
    OutRRN1 = CsrRRN1;
  EndIf;

  outRow = csrRow;
  outCol = csrCol;

  // Clear message SFL
  $ClearMessages();

End-Proc;


// Load the whole conversation into the SFL
Dcl-Proc LoadSFL;

  // Clear SFL
  SflClr = *on;
  Write SFLCTL;
  SflClr = *off;
  SflDsp = *on;
  RRN1 = 0;

  Exec SQL Declare SQLCrs Cursor For
    Select dec(SeqNbr, 5, 0), DirCde, substring(LneTxt, 1, 121)
    From CRLLGD
    Where CrlLogIdn = :pmrCrlLogIdn
    Order By SeqNbr, CrlLgdIdn;
  Exec SQL Open SQLCrs;
  DoU rows < SFLPage or RRN1 >= SFL_SIZE;
    Clear dta;
    Exec SQL Fetch SQLCrs For :SFLPage rows Into :dta;
    rows = sqlErrd(3);
    For i = 1 To rows;
      If RRN1 < SFL_SIZE;
        Eval-Corr sflFields = dta(i);
        RRN1 += 1;
        Write SFL;
      EndIf;
    EndFor;
  EndDo;
  Exec SQL Close SQLCrs;

  OutRRN1 = 1;

  // no conversation: say why, on the screen where the conversation would be (Tim 12/09)
  If RRN1 = 0;
    NoConversation();
  EndIf;
  If RRN1 = 0;
    SflDsp = *Off;
  EndIf;

End-Proc;


// Why there is no conversation, as lines of the subfile. curl writes the conversation as it talks to the
// server, so none at all means SNDCURLEML stopped before curl ran (blocked, or an error such as an attachment
// it could not read), the email is still being sent, or the purge has removed it.
Dcl-Proc NoConversation;
  Dcl-S status Char(1);
  Dcl-S error Varchar(1000);
  Dcl-S detailDays Packed(5:0);
  Dcl-S purged Char(1);

  Clear status;
  Exec SQL Select l.EmlSts, l.ErrMsg, coalesce(p.DtlDys, d.DtlDys, 0),
                  case when coalesce(p.DtlDys, d.DtlDys, 0) > 0
                        and date(l.CrtDtm) < current date - coalesce(p.DtlDys, d.DtlDys, 0) days
                       then 'Y' else 'N' end
           Into :status, :error, :detailDays, :purged
           From CRLLOG l
           left join CRLPRM p on p.SysNme = l.SysNme and p.AcvRow = '1'
           left join CRLPRM d on d.SysNme = '*DEFAULT' and d.AcvRow = '1'
           Where l.CrlLogIdn = :pmrCrlLogIdn;

  Select;
    When status = '';
      NoteLine('No server conversation: there is no email with this log id. The purge may have removed it.');
    When purged = 'Y';
      NoteLine('No server conversation: the purge removed it. The conversation is kept ' +
               %char(detailDays) + ' days (Detail Days, command CRLPRM).');
    When status = 'B';
      NoteLine('No server conversation: the email never reached a server. SNDCURLEML blocked it before +
                connecting, because:');
      NoteText(error);
    When status = 'E';
      NoteLine('No server conversation: the email never reached a server. SNDCURLEML stopped before +
                connecting, because:');
      NoteText(error);
    When status = 'S';
      NoteLine('No server conversation yet: the email is still being sent, or its job ended before it +
                connected to the server.');
    Other;
      NoteLine('No server conversation is kept for this email.');
      If error <> '';
        NoteText(error);
      EndIf;
  EndSl;

End-Proc;


// A note line in the subfile: no line number, * like curl's own notes
Dcl-Proc NoteLine;
  Dcl-Pi *n;
    text Varchar(1000) Const;
  End-Pi;

  Clear sflFields;
  dirCde = '*';
  lneTxt = text;
  RRN1 += 1;
  Write SFL;

End-Proc;


// Longer text over as many note lines as it takes, broken at blanks
Dcl-Proc NoteText;
  Dcl-Pi *n;
    text Varchar(1000) Const;
  End-Pi;
  Dcl-S rest Varchar(1000);
  Dcl-S cut Int(10);
  Dcl-C WIDTH 119; // two blanks in front of the reason, in the 121 of LNETXT

  rest = %trim(text);
  If rest = '';
    NoteLine('  (no reason was logged)');
    Return;
  EndIf;
  DoW rest <> '';
    If %len(rest) <= WIDTH;
      NoteLine('  ' + rest);
      Leave;
    EndIf;
    cut = %scanr(' ':rest:1:WIDTH + 1);
    If cut <= 1;
      cut = WIDTH + 1;
    EndIf;
    NoteLine('  ' + %subst(rest:1:cut - 1));
    rest = %trim(%subst(rest:cut));
  EndDo;

End-Proc;


// This routine gets run when the program is first started
Dcl-Proc ProgramInitialization;

  // Open the screen DSPF if it is not already open
  If not %open(CRLLOGF3);
    Open CRLLOGF3;
  EndIf;

  callStk = 'MAIN';
  pgmNme = psdsPgmNam;
  mde = 'Display';

  Clear logIdn;
  Clear sbjTxt;
  Exec SQL Select dec(CrlLogIdn, 9, 0), substring(SbjTxt, 1, 60) Into :logIdn, :sbjTxt
           From CRLLOG Where CrlLogIdn = :pmrCrlLogIdn;

  fncDs = $GetFunctionKeys(psdsPgmNam:option:*omit:132);
  fncKeys = $NextFunctionKeys(fncDs);

  LoadSFL();

End-Proc;
