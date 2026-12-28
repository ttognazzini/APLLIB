**Free
Ctl-Opt Option(*SrcStmt:*nounref) DftActGrp(*No) actgrp(*Caller) BndDir('APLLIB/APLLIB') Main(Main);

// Remote Output Queues - Report Driver
// The report prompt (RMTOTQDR), then the output options (OTOPMTD1), then the report (RMTOTQB1). In a batch job
// neither screen is shown: the report runs with the parameters passed and is printed.

/Copy APLLIB/QSRC,BASFNCV1PR // prototypes for all #$ procedures
/Copy APLLIB/QSRC,APLSRVV1PR // prototypes for $ procedures used for template programs
/COPY APLLIB/QSRC,OTOSRVV1PR // Output Options DS and prototypes

/COPY QSRC,RMTOTQBRPR // Remote Output Queues - Report Driver
/COPY QSRC,RMTOTQB1PR // Remote Output Queues - Report
/COPY QSRC,RMTOTQDRPR // Remote Output Queues - Report Prompt
/COPY APLLIB/QSRC,PRCSCRD1PR // Display processing screen


// Default SQL options, rarely do any of these change
Exec SQL Set Option Commit = *none, UsrPrf = *owner, DatFmt = *ISO, DynUsrPrf = *owner, CloSQLCsr = *endmod;


Dcl-Proc Main;
  Dcl-Pi *n ExtPgm('RMTOTQBR');
    pmrKeyPressed like(keyPressed) options(*nopass:*omit);
    pmrRmtOtqBrDs like(rmtOtqBrDs) options(*nopass:*omit);
  End-Pi;

  // Build default report parameters and call report prompt program
  Reset rmtOtqBrDs;
  If %parms >= 2 and %addr(pmrRmtOtqBrDs) <> *null;
    rmtOtqBrDs = pmrRmtOtqBrDs;
  EndIf;

  DoW 1 = 1;

    If #$INTACT() = 'I'; // only if this is an interactive job
      RMTOTQDR(rmtOtqBrDs:keyPressed);
      If keyPressed<> 'ENTER';
        If %parms >= 1 and %addr(pmrKeyPressed) <> *null;
          pmrKeyPressed = keyPressed;
        EndIf;
        Return;
      EndIf;
    EndIf;

    // build default output options
    OTODFTB1(otoDs:'AP':psDsPgmNam:'RMTOTQO1':'132':'066':'4':rmtOtqBrDs.rptTtl);

    // display the output option prompt screen
    If #$INTACT() = 'I'; // only if this is and interactive job
      OTOPMTD1(otoDs:keyPressed);
      If keyPressed<> 'ENTER';
        Iter;
      EndIf;
    Else;
      // a batch job prints: nobody is there to choose, and the default output (email) needs an address
      prtOut = 'Y';
      emlOut = 'N';
      arcOut = 'N';
      faxOut = 'N';
    EndIf;

    Leave;
  EndDo;

  If %parms >= 1 and %addr(pmrKeyPressed) <> *null;
    pmrKeyPressed = keyPressed;
  EndIf;

  If #$INTACT() = 'I';
    PRCSCRD1('Creating the remote output queue list.');
  EndIf;

  // call the report printing program
  RMTOTQB1(rmtOtqBrDs:otoDs);

End-Proc;
