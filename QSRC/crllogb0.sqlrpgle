**FREE
Ctl-Opt debug option(*srcstmt:*nodebugio:*nounref) DftActGrp(*No) ActGrp(*Caller) Main(Main);

// Curl Email History - Navigator
// 5=View shows the email (CRLLOGD2), then Enter shows its conversation with the server (CRLLOGD3).
// 6=Resend and 7=Forward go straight to the Send Again screen (CRLLOGD4).

/Copy APLLIB/QSRC,BASFNCV1PR   // Prototypes for all #$ procedures
/Copy APLLIB/QSRC,APLSRVV1PR   // prototypes for $ procedures used for template programs
/Copy QSRC,CRLLOGD2PR
/Copy QSRC,CRLLOGD3PR
/Copy QSRC,CRLLOGD4PR

Dcl-S Option like(APLDCT.Option);
Dcl-S NxtScr int(5) Inz(2);
Dcl-S LasScr int(5);

Exec SQL Set Option Commit = *none, UsrPrf = *owner, datfmt = *ISO, DynUsrPrf = *owner, CloSQLCsr = *endactgrp;

// Main program entry procedure
Dcl-Proc Main;
  Dcl-Pi *n ExtPgm('CRLLOGB0');
    pmrCrlLogIdn Like(APLDCT.crlLogIdn) Const;
    pmrOption Like(APLDCT.Option) Const;
    pmrKeyPressed  Like(keyPressed);
  End-Pi;

  Option = pmrOption;

  // View runs screens 2 and 3, resend and forward only screen 4
  If Option = '6' or Option = '7';
    NxtScr = 4;
    LasScr = 4;
  Else;
    NxtScr = 2;
    LasScr = 3;
  EndIf;

  DoW NxtScr > 1 and NxtScr <= LasScr;

    If NxtScr = 2;
      CRLLOGD2(pmrCrlLogIdn:Option:keyPressed);
    ElseIf NxtScr = 3;
      CRLLOGD3(pmrCrlLogIdn:Option:keyPressed);
    ElseIf NxtScr = 4;
      CRLLOGD4(pmrCrlLogIdn:Option:keyPressed);
    Else;
      Leave;
    EndIf;

    If keyPressed = 'F3';
      Clear NxtScr;
    ElseIf keyPressed = 'F12' and NxtScr = 4; // Send Again is the only screen, F12 leaves it
      Clear NxtScr;
    ElseIf keyPressed = 'F12';
      NxtScr -= 1;
    Else;
      NxtScr += 1;
    EndIf;

  EndDo;

  // return key pressed
  pmrKeyPressed=keyPressed;

End-Proc;
