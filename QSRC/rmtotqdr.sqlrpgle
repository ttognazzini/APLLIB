**Free
Ctl-Opt Option(*SrcStmt:*nounref) DftActGrp(*No) ActGrp(*Caller) BndDir('APLLIB/APLLIB') Main(Main);

// Remote Output Queues - Report Prompt
// The report's parameters: sort, title and which output queues. They come in and go back in rmtOtqBrDs.

Dcl-F RMTOTQFR WORKSTN InfDS(dspDs) UsrOpn;

/Copy APLLIB/QSRC,BASFNCV1PR // prototypes for all #$ procedures
/Copy APLLIB/QSRC,APLSRVV1PR // prototypes for $ procedures used for template programs
/Copy QSRC,RMTOTQDR_@ // auto generated data structures for field attribute fields
/Copy QSRC,RMTOTQDRPR // Always include the prototype for the current program
/Copy QSRC,RMTOTQBRPR // Remote Output Queues - Report Driver


Dcl-S Option like(APLDCT.Option);

Exec SQL Set Option Commit = *none, UsrPrf = *owner, DatFmt = *ISO, DynUsrPrf = *owner, CloSQLCsr = *endmod;

// Main program loop
Dcl-Proc Main;
  Dcl-Pi *n ExtPgm('RMTOTQDR');
    pmrRmtOtqBrDs LikeDs(rmtOtqBrDs);
    pmrKeyPressed Like(keyPressed);
  End-Pi;

  // Move parameters to global variables so they can be used in all procedures
  srtCde = pmrRmtOtqBrDs.srtCde;
  rptTtl = pmrRmtOtqBrDs.rptTtl;
  otqNme = pmrRmtOtqBrDs.otqNme;
  otqLib = pmrRmtOtqBrDs.otqLib;

  // Figure out authority stuff, this will be a new system added later
  // for now it defaults to full security
  $securityDs=$Security(psDsPgmNam:psDsUsrPrf:Option);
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
    ElseIf keyPressed = 'F5';  // F5=Refresh
      srtCde = pmrRmtOtqBrDs.srtCde;
      rptTtl = pmrRmtOtqBrDs.rptTtl;
      otqNme = pmrRmtOtqBrDs.otqNme;
      otqLib = pmrRmtOtqBrDs.otqLib;
      InitializeProgram();
    ElseIf keyPressed = 'F12'; // F12=Cancel
      Leave;
    ElseIf ValidateScreen(); // Validate screen entry
      iter;
    Else; // If no errors leave
      Leave;
    EndIf;
  EndDo;

  pmrKeyPressed = keyPressed;
  If keyPressed = 'ENTER';
    pmrRmtOtqBrDs.srtCde = srtCde;
    pmrRmtOtqBrDs.rptTtl = rptTtl;
    pmrRmtOtqBrDs.otqNme = otqNme;
    pmrRmtOtqBrDs.otqLib = otqLib;
  EndIf;

  Close RMTOTQFR;

End-Proc;


// Display Screen
Dcl-Proc DisplayScreen;

  // Load SFL options if needed
  Write MSGCTL;

  // This only has to be done in screens where a data structure is defined over
  // the screen so individual fields do not need to be moved, this makes the outRow and OutCol
  // zoned instead of packed which messes up the calls to the error message and field location
  // procedures. To fix it we change the screen fields otuRowScr and outRowCol which means we
  // have to move the values into those fields before we display the screen.
  outRowScr=outRow;
  outColScr=outCol;

  Exfmt SCREEN;

  // Convert hex key pressed to alpha key pressed, always leave this here
  keyPressed=$ReturnKey(dspDs.key);

  // The row and column fields are where the cursor will be positioned to, default them
  // to the location it was already at, this may be overridden by an error message later
  outRow=csrRow;
  outCol=csrCol;

  // Clear message SFL and reset error indicator
  $ClearMessages();

  // reset all field attributes
  SetAttributes();

End-Proc;


// Set Field Attributes
Dcl-Proc SetAttributes;

  Clear FldAtrDta;

End-Proc;


// Validate screen
Dcl-Proc ValidateScreen;
  Dcl-Pi *n Ind;
  End-Pi;
  Dcl-S error Ind;

  error=*off;

  // Validate sort option
  If srtCde < 1 or srtCde > 4;
    $ErrorMessage('':'Error, invalid or missing sort option.':error:srtCde@:'srtCde':outRow:outCol:psDsPgmNam);
  EndIf;

  // Validate report title
  If rptTtl = '';
    $ErrorMessage('':'Error, missing report title.':error:rptTtl@:'rptTtl':outRow:outCol:psDsPgmNam);
  EndIf;

  // Output queue: a name, a generic name or *ALL; blank means *ALL
  otqNme = %upper(%trim(otqNme));
  If otqNme = '';
    otqNme = '*ALL';
  EndIf;
  If otqNme <> '*ALL' and not ValidName(otqNme:*on);
    $ErrorMessage('':'Error, the output queue must be a name, a generic name (ABC*) or *ALL.':
                  error:otqNme@:'otqNme':outRow:outCol:psDsPgmNam);
  EndIf;

  // Library: a name, *ALL, *LIBL or *CURLIB; blank means *ALL
  otqLib = %upper(%trim(otqLib));
  If otqLib = '';
    otqLib = '*ALL';
  EndIf;
  If not (otqLib in %list('*ALL':'*LIBL':'*CURLIB')) and not ValidName(otqLib:*off);
    $ErrorMessage('':'Error, the library must be a name, *ALL, *LIBL or *CURLIB.':
                  error:otqLib@:'otqLib':outRow:outCol:psDsPgmNam);
  EndIf;

  Return error;

End-Proc;


// An object name: A-Z, $, # or @ first, then those, 0-9, _ or .; with generic on it may end in *
Dcl-Proc ValidName;
  Dcl-Pi *n Ind;
    name Char(10) Const;
    generic Ind Const;
  End-Pi;
  Dcl-C FIRST 'ABCDEFGHIJKLMNOPQRSTUVWXYZ$#@';
  Dcl-C REST 'ABCDEFGHIJKLMNOPQRSTUVWXYZ$#@0123456789_.';
  Dcl-S value Varchar(10);

  value = %trim(name);
  If generic and %len(value) > 1 and %subst(value:%len(value):1) = '*';
    value = %subst(value:1:%len(value) - 1);
  EndIf;
  If value = '' or %check(FIRST:%subst(value:1:1)) > 0 or %check(REST:value) > 0;
    Return *off;
  EndIf;
  Return *on;

End-Proc;


// Initialization subroutine, also called for a F5=Refresh
Dcl-Proc InitializeProgram;

  // Sets the call stack entry name for the MSG SFL, the call stack entry is the procedure name,
  // the first procedure is always Main. pgmNme is used in the screen headers.
  callStk='MAIN';
  pgmNme=psdsPgmNam;

  // Get Valid SFL Options and Function keys data structures
  fncDs=$GetFunctionKeys(psdsPgmNam:Option:*omit:79);
  fncKeys=$NextFunctionKeys(fncDs);

  // cursor on the sort option
  $GetFieldLocation(psdsPgmNam:'SRTCDE':outRow:outCol);

  mde = 'Prompt';

  If not %open(RMTOTQFR);
    Open RMTOTQFR;
  EndIf;

  SetAttributes();

End-Proc;
