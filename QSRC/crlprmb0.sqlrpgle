**FREE
Ctl-Opt debug option(*srcstmt:*nodebugio:*nounref) DftActGrp(*No) ActGrp(*Caller) Main(Main);

// Curl Email Parameters - Navigator
// Screen 2 is Server and Sign-in (CRLPRMD2), screen 3 is Log and Copies (CRLPRMD3).
// Deactivate and reactivate stop after screen 2. After an add or copy, screen 2 returns the new row's id and
// the row is updated from then on, so F12 back from screen 3 does not add it twice.

/Copy APLLIB/QSRC,BASFNCV1PR   // Prototypes for all #$ procedures
/Copy APLLIB/QSRC,APLSRVV1PR   // prototypes for $ procedures used for template programs
/Copy QSRC,CRLPRMD2PR
/Copy QSRC,CRLPRMD3PR

Dcl-S Option like(APLDCT.Option);
Dcl-S NxtScr int(5) Inz(2);
Dcl-C LASSCR const(3);

Exec SQL Set Option Commit = *none, UsrPrf = *owner, datfmt = *ISO, DynUsrPrf = *owner, CloSQLCsr = *endactgrp;

// Main program entry procedure
Dcl-Proc Main;
  Dcl-Pi *n ExtPgm('CRLPRMB0');
    pmrCrlPrmIdn Like(APLDCT.crlPrmIdn);
    pmrOption Like(APLDCT.Option);
    pmrKeyPressed  Like(keyPressed);
  End-Pi;

  Option = pmrOption;

  // Handle normal progression
  NxtScr=2;
  DoW NxtScr > 1 and NxtScr <= LASSCR;

    If NxtScr = 2;
      CRLPRMD2(pmrCrlPrmIdn:Option:keyPressed);
      // the row now exists, screen 3 and a return to screen 2 update it
      If (Option = '1' or Option = '3') and keyPressed <> 'F12' and keyPressed <> 'F3'
         and pmrCrlPrmIdn <> 0;
        Option = '2';
      EndIf;
    ElseIf NxtScr = 3;
      CRLPRMD3(pmrCrlPrmIdn:Option:keyPressed);
    Else;
      Leave;
    EndIf;

    If keyPressed = 'F12';
      NxtScr -= 1;
    ElseIf keyPressed = 'F3';
      Clear NxtScr;
    ElseIf Option = '4' or Option = '13';
      Clear NxtScr;
    Else;
      NxtScr += 1;
    EndIf;

  EndDo;

  // return key pressed
  pmrKeyPressed=keyPressed;

End-Proc;
