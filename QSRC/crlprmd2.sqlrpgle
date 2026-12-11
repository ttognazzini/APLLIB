**Free
Ctl-Opt Option(*SrcStmt:*nounref) DftActGrp(*No) ActGrp(*Caller) BndDir('APLLIB/APLLIB') Main(Main);

// Curl Email Parameters - Server and Sign-in
// The sign-in password or OAuth client secret is never shown or stored in CRLPRM: CRLPRMB2 keeps it encrypted in
// a validation list. A blank Password or Secret keeps the saved one, *REMOVE removes it, and setting Sign-in
// Method to None removes it too.

Dcl-F CRLPRMF2 WORKSTN InfDS(dspDs) UsrOpn;

/Copy APLLIB/QSRC,BASFNCV1PR // prototypes for all #$ procedures
/Copy APLLIB/QSRC,APLSRVV1PR // prototypes for $ procedures used for template programs
/Copy QSRC,CRLPRMD2_@ // auto generated data structures for field attribute fields
/Copy QSRC,CRLPRMD2PR // Always include the prototype for the current program
/Copy QSRC,CRLPRMB2PR // sign-in secret
/Copy QSRC,DCTVALDPPR
/Copy QSRC,DCTVALBPPR

Dcl-C DEFAULT_ROW '*DEFAULT';
Dcl-C REMOVE '*REMOVE';

// Data structure used to read SQL into
Dcl-Ds dta Qualified;
  SysNme    Like(APLDCT.SysNme);
  Des       Like(APLDCT.Des);
  FrmEml    Like(APLDCT.FrmEml);
  FrmNme    Like(APLDCT.FrmNme);
  EmlSvr    Char(100);
  EmlPor    Like(APLDCT.EmlPor);
  EmlSecDes Char(20);
  VfyCerDes Char(20);
  CerPth    Char(100);
  SgnMtdDes Char(20);
  SgnUsr    Char(100);
  TknUrl    Char(100);
  OauClt    Char(100);
  OauScp    Char(100);
  AcvDes    Like(APLDCT.AcvDes);
End-Ds;

// The Log and Copies values (screen 3). An add starts them at these defaults; a copy takes them from the row
// being copied.
Dcl-Ds keep Qualified;
  AlwDmn Varchar(100) Inz('');
  LogDys Like(APLDCT.LogDys) Inz(400);
  DtlDys Like(APLDCT.DtlDys) Inz(90);
  CpyEml Like(APLDCT.CpyEml) Inz('Y');
  CpyDys Like(APLDCT.CpyDys) Inz(30);
  CpyMax Like(APLDCT.CpyMax) Inz(25);
  CpyPth Varchar(100) Inz('/sndcurleml');
End-Ds;

// Added for each key because the one passed to the program can be changed for a copy
Dcl-S pmrCrlPrmIdn Like(APLDCT.CrlPrmIdn);

Dcl-S option like(APLDCT.option);
Dcl-S protectCpy Ind;
Dcl-S protectKey Ind;
Dcl-S protectDta Ind;

// codes behind the enumerated descriptions, set by ValidateScreen
Dcl-S emlSec Like(APLDCT.EmlSec);
Dcl-S vfyCer Like(APLDCT.VfyCer);
Dcl-S sgnMtd Like(APLDCT.SgnMtd);

// sign-in secret
Dcl-S secretSaved Ind; // a secret is saved for this system
Dcl-S created Ind; // this call added the row (add or copy)
Dcl-S secret Varchar(512);
Dcl-S secretFound Char(1);
Dcl-S secretMessage Varchar(256);
// errors on the password field position the cursor but leave its attribute alone: reverse image would show
// what was typed
Dcl-S noAttribute Char(1);

Dcl-Ds dspVal ExtName('CRLPRMF2') Inz End-Ds;

Exec SQL Set Option Commit = *none, UsrPrf = *owner, DatFmt = *ISO, DynUsrPrf = *owner, CloSQLCsr = *endmod;

// Main program loop
Dcl-Proc Main;
  Dcl-Pi *n ExtPgm('CRLPRMD2');
    pmr1CrlPrmIdn Like(APLDCT.CrlPrmIdn);
    pmrOption Like(APLDCT.option);
    pmrKeyPressed Like(keyPressed);
  End-Pi;

  // Move parameters to global variables so they can be used in all procedures
  pmrCrlPrmIdn = pmr1CrlPrmIdn;
  option = pmrOption;

  // Figure out authority stuff, this will be a new system added later
  // for now it defaults to full security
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

  // an add or copy hands the new row's id back to the navigator
  If created;
    pmr1CrlPrmIdn = pmrCrlPrmIdn;
  EndIf;

  Clear pwdNew;
  pmrKeyPressed = keyPressed;
  Close CRLPRMF2;

End-Proc;


// Display Screen
// *** Do not change anything in here ***
Dcl-Proc DisplayScreen;

  // Load SFL options if needed
  Write MSGCTL;

  // The screen DS makes outRow and outCol zoned, so the cursor position goes through outRowScr and outColScr
  outRowScr = outRow;
  outColScr = outCol;

  Exfmt SCREEN;

  // Convert hex key pressed to alpha key pressed, always leave this here
  keyPressed = $ReturnKey(dspDs.key);

  // The row and column fields are where the cursor will be positioned to, default them
  // to the location it was already at, this may be overridden by an error message later
  outRow = csrRow;
  outCol = csrCol;

  // Clear message SFL and reset error indicator
  $ClearMessages();

  // reset all field attributes
  SetAttributes();

End-Proc;


// Set Field Attributes
Dcl-Proc SetAttributes;

  If protectDta;
    FldAtrDta = *allx'A2';    // @PrWht
  Else;
    Clear FldAtrDta;
  EndIf;

  If protectKey;
    FldAtrKey = *allx'A2';    // @PrWht
  Else;
    Clear FldAtrKey;
  EndIf;

  If protectCpy;
    FldAtrCpy = *allx'A7';    // @PrND
  Else;
    FldAtrCpy = *allx'A2';    // @PrWht
    $SetAttribute(frmKeys@:'');
  EndIf;

  // the password is never displayed: non-display, and protected when the data is
  If protectDta;
    pwdNew@ = x'A7';          // @PrND
  Else;
    pwdNew@ = x'27';          // @ND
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
  Dcl-S secretAfter Ind; // a secret will be saved after this update
  Dcl-S emlError Varchar(50); // #$VEML2's reason an address is bad, blank when good

  Error = *off;

  // record exists?
  found=*off;
  Exec SQL
    Select '1' Into :found
    From CRLPRM
    Where SysNme = :SysNme;

  // Make sure record doesn't exists if create or copy
  If (option = '1' or option = '3') and found;
    $ErrorMessage('':'This system already has a row.':Error:sysNme@:'sysNme':outRow:outCol:psDsPgmNam);
  EndIf;

  // Make sure record exists if not create or copy
  If option <> '1' and option <> '3' and not found;
    $ErrorMessage('':'Error - record not found.':Error);
  EndIf;

  // SNDCURLEML falls back to *DEFAULT for every system without its own row, so it stays active
  If option = '4' and SysNme = DEFAULT_ROW;
    $ErrorMessage('':'*DEFAULT cannot be deactivated. Every system without its own row uses it.':Error);
  EndIf;

  // nothing else to check when the data cannot be changed
  If protectDta;
    Return Error;
  EndIf;

  // System name: *DEFAULT or a system name
  If SysNme = '';
    $ErrorMessage('':'Enter *DEFAULT or a system name.':Error:sysNme@:'sysNme':outRow:outCol:psDsPgmNam);
  ElseIf %subst(SysNme:1:1) = '*' and SysNme <> DEFAULT_ROW;
    $ErrorMessage('':'The only special value is *DEFAULT.':Error:sysNme@:'sysNme':outRow:outCol:psDsPgmNam);
  EndIf;

  // Description
  If Des = '';
    $ErrorMessage('':'Enter a description.':Error:des@:'des':outRow:outCol:psDsPgmNam);
  EndIf;

  // From address, optional: the command's FROMADDR or the *DEFAULT row's is used when blank
  // #$VEML2 (APLLIB/BASFNCV1) gives the reason, centered; blank means the address is good
  If FrmEml <> '';
    emlError = %trim(#$VEML2(%trim(FrmEml)));
    If emlError <> '';
      $ErrorMessage('':'From Address: ' + emlError:Error:frmEml@:'frmEml':outRow:outCol:psDsPgmNam);
    EndIf;
  EndIf;

  // Email server: a host name or address, which curl puts in its smtp:// URL
  If %scan(' ':%trim(EmlSvr)) > 0 or %scan('/':EmlSvr) > 0 or %scan(':':EmlSvr) > 0;
    $ErrorMessage('':'Enter only the server name, like smtp.example.com. The port goes in Port.'
                 :Error:emlSvr@:'emlSvr':outRow:outCol:psDsPgmNam);
  EndIf;

  // Port
  If EmlPor > 65535;
    $ErrorMessage('':'Port must be 0 to 65535.':Error:emlPor@:'emlPor':outRow:outCol:psDsPgmNam);
  EndIf;

  // the enumerated values: auto prompt first if not valid, handles ?
  emlSec = Enumerated('EMLSEC':emlSecDes:emlSecDes@:'emlSecDes':Error);
  vfyCer = Enumerated('VFYCER':vfyCerDes:vfyCerDes@:'vfyCerDes':Error);
  sgnMtd = Enumerated('SGNMTD':sgnMtdDes:sgnMtdDes@:'sgnMtdDes':Error);

  // Certificate file: an IFS path
  If CerPth <> '' and %subst(CerPth:1:1) <> '/';
    $ErrorMessage('':'Enter the certificate file''s full IFS path, starting with /.'
                 :Error:cerPth@:'cerPth':outRow:outCol:psDsPgmNam);
  EndIf;

  // *REMOVE in any case means remove: the field takes lowercase, and "*remove" was being saved as the password (12/09)
  If %upper(%trim(pwdNew)) = REMOVE;
    pwdNew = REMOVE;
  EndIf;

  // The secret after this update: a new one typed, or the saved one kept. Copies never take the secret.
  secretAfter = (pwdNew <> '' and pwdNew <> REMOVE)
             or (pwdNew = '' and secretSaved and option = '2');

  If sgnMtd <> '' and sgnMtd <> '*NONE';
    If SgnUsr = '';
      $ErrorMessage('':'Enter the user to sign in as.':Error:sgnUsr@:'sgnUsr':outRow:outCol:psDsPgmNam);
    EndIf;
    If emlSec = '*NONE';
      $ErrorMessage('':'Sign-in needs STARTTLS or TLS, so the password is not sent unencrypted.'
                   :Error:emlSecDes@:'emlSecDes':outRow:outCol:psDsPgmNam);
    EndIf;
    If pwdNew = REMOVE;
      $ErrorMessage('':'This sign-in method needs its secret. Set Sign-in Method to None to remove it.'
                   :Error:noAttribute:'pwdNew':outRow:outCol:psDsPgmNam);
    ElseIf not secretAfter;
      $ErrorMessage('':'Enter the password or secret.':Error:noAttribute:'pwdNew':outRow:outCol:psDsPgmNam);
    EndIf;
  ElseIf sgnMtd = '*NONE' and pwdNew <> '' and pwdNew <> REMOVE;
    $ErrorMessage('':'A secret is only used with a sign-in method.':Error:noAttribute:'pwdNew':outRow:outCol
                 :psDsPgmNam);
  EndIf;

  If sgnMtd = '*OAUTH2';
    If %lower(%subst(TknUrl:1:8)) <> 'https://';
      $ErrorMessage('':'Enter the token URL, starting with https://.':Error:tknUrl@:'tknUrl':outRow:outCol
                   :psDsPgmNam);
    EndIf;
    If OauClt = '';
      $ErrorMessage('':'Enter the OAuth client id.':Error:oauClt@:'oauClt':outRow:outCol:psDsPgmNam);
    EndIf;
  EndIf;

  Return Error;

End-Proc;


// Check one enumerated description, prompting when it matches more than one value. Returns the value.
Dcl-Proc Enumerated;
  Dcl-Pi *n Like(APLDCT.EnmVal);
    field Like(APLDCT.FldNme) Const;
    description Char(20);
    attribute Char(1);
    screenField Char(10) Const;
    error Ind;
  End-Pi;
  Dcl-S pmEnmVal Like(APLDCT.EnmVal);
  Dcl-S pmEnmDes Like(APLDCT.EnmDes);
  Dcl-S pmKeyPressed Like(keyPressed);

  pmEnmVal = '';
  pmEnmDes = description;
  DCTVALBP('APLDCT':field:pmEnmVal:pmEnmDes:pmKeyPressed);
  If description <> pmEnmDes;
    description = pmEnmDes;
    error = *on;
  EndIf;
  If not $ValidEnmDes(#$UPIFY(description):'APLDCT':field);
    $ErrorMessage('DCT1002':'':error:attribute:screenField:outRow:outCol:psDsPgmNam);
  EndIf;

  Return pmEnmVal;

End-Proc;


// Save the screen
Dcl-Proc UpdateScreen;
  Dcl-Pi *n Ind;
  End-Pi;
  Dcl-S error Ind;
  Dcl-S newIdn Like(APLDCT.CrlPrmIdn);

  error = *off;

  // with no sign-in there is no one to sign in as: blank the user, so the list and the log don't show one (12/09)
  If sgnMtd = '*NONE' or sgnMtd = '';
    Clear SgnUsr;
  EndIf;

  // Create/Copy, then hand the new id back so screen 3 updates this row
  If option = '1' or option = '3';
    Exec SQL
      Select CrlPrmIdn Into :newIdn From Final Table (
        Insert Into CRLPRM
              ( SysNme, Des, FrmEml, FrmNme, EmlSvr, EmlPor, EmlSec, VfyCer, CerPth,
                SgnMtd, SgnUsr, TknUrl, OauClt, OauScp,
                AlwDmn, LogDys, DtlDys, CpyEml, CpyDys, CpyMax, CpyPth)
        Values(:SysNme, :Des, :FrmEml, :FrmNme, rtrim(:EmlSvr), :EmlPor, :emlSec, :vfyCer, rtrim(:CerPth),
               :sgnMtd, rtrim(:SgnUsr), rtrim(:TknUrl), rtrim(:OauClt), rtrim(:OauScp),
               :keep.AlwDmn, :keep.LogDys, :keep.DtlDys, :keep.CpyEml, :keep.CpyDys, :keep.CpyMax, :keep.CpyPth));
    If sqlState > '02';
      $ErrorMessage(#$SQLMSGID(sqlCode):sqlErrmc:error);
    Else;
      pmrCrlPrmIdn = newIdn;
      created = *on;
    EndIf;

    // Inactivate
  ElseIf option = '4';
    Exec SQL Update CRLPRM Set AcvRow = '0' Where CrlPrmIdn = :pmrCrlPrmIdn;
    If sqlState > '02';
      $ErrorMessage(#$SQLMSGID(sqlCode):sqlErrmc:error);
    EndIf;

    // ReActivate
  ElseIf option = '13';
    Exec SQL Update CRLPRM Set AcvRow  = '1' Where CrlPrmIdn = :pmrCrlPrmIdn;
    If sqlState > '02';
      $ErrorMessage(#$SQLMSGID(sqlCode):sqlErrmc:error);
    EndIf;

    // Update
  ElseIf option = '2';
    Exec SQL
      Update CRLPRM
      Set ( Des, FrmEml, FrmNme, EmlSvr, EmlPor, EmlSec, VfyCer, CerPth,
            SgnMtd, SgnUsr, TknUrl, OauClt, OauScp)
        = (:Des, :FrmEml, :FrmNme, rtrim(:EmlSvr), :EmlPor, :emlSec, :vfyCer, rtrim(:CerPth),
           :sgnMtd, rtrim(:SgnUsr), rtrim(:TknUrl), rtrim(:OauClt), rtrim(:OauScp))
      Where CrlPrmIdn = :pmrCrlPrmIdn;
    If sqlState > '02';
      $ErrorMessage(#$SQLMSGID(sqlCode):sqlErrmc:error);
    EndIf;

  EndIf;

  // the secret, after the row is saved
  If not error and (option = '1' or option = '2' or option = '3');
    If pwdNew <> '' and pwdNew <> REMOVE;
      secret = %trimr(pwdNew);
      CRLPRMB2('*SET':SysNme:secret:secretFound:secretMessage);
      Clear secret;
      If secretFound <> 'Y';
        $ErrorMessage('':'The row is saved but the secret is not: ' + secretMessage:error
                     :noAttribute:'pwdNew':outRow:outCol:psDsPgmNam);
      EndIf;
    ElseIf secretSaved and option = '2' and (pwdNew = REMOVE or sgnMtd = '*NONE');
      CRLPRMB2('*REMOVE':SysNme:secret:secretFound:secretMessage);
      If secretFound <> 'Y';
        $ErrorMessage('':'The row is saved but the secret was not removed: ' + secretMessage:error);
      EndIf;
    EndIf;
    Clear pwdNew;
    LoadSecretStatus();
    // after an add or copy that failed only on the secret, the row exists: update it from now on
    If error and (option = '1' or option = '3');
      option = '2';
      mde = 'Revise';
      protectKey = *on;
      protectCpy = *on;
    EndIf;
  EndIf;

  Return error;

End-Proc;


// Handle prompt key (F4)
Dcl-Proc Prompt;
  Dcl-S pmEnmVal Like(APLDCT.EnmVal);
  Dcl-S pmEnmDes Like(APLDCT.EnmDes);

  If protectDta;
    $ErrorMessage('DCT0004');
  ElseIf CsrFld = 'EMLSECDES';
    DCTVALDP('APLDCT':'EMLSEC':pmEnmVal:pmEnmDes:keyPressed);
    If keyPressed = 'ENTER';
      EmlSecDes = pmEnmDes;
    EndIf;
  ElseIf CsrFld = 'VFYCERDES';
    DCTVALDP('APLDCT':'VFYCER':pmEnmVal:pmEnmDes:keyPressed);
    If keyPressed = 'ENTER';
      VfyCerDes = pmEnmDes;
    EndIf;
  ElseIf CsrFld = 'SGNMTDDES';
    DCTVALDP('APLDCT':'SGNMTD':pmEnmVal:pmEnmDes:keyPressed);
    If keyPressed = 'ENTER';
      SgnMtdDes = pmEnmDes;
    EndIf;
    // * Error if not on promptable field
  Else;
    $ErrorMessage('DCT0004');
  EndIf;

End-Proc;


// Is a secret saved for this system?
Dcl-Proc LoadSecretStatus;

  secretSaved = *off;
  If SysNme <> '' and option <> '1' and option <> '3';
    CRLPRMB2('*EXISTS':SysNme:secret:secretFound:secretMessage);
    secretSaved = (secretFound = 'Y');
  EndIf;
  If secretSaved;
    pwdSts = 'Yes';
  Else;
    pwdSts = 'No';
  EndIf;

End-Proc;


// Description of one enumerated value
Dcl-Proc DescriptionOf;
  Dcl-Pi *n Like(APLDCT.EnmDes);
    field Like(APLDCT.FldNme) Const;
    value Like(APLDCT.EnmVal) Const;
  End-Pi;
  Dcl-S description Like(APLDCT.EnmDes);

  Exec SQL Select EnmDes Into :description From DCTVAL
           Where (DctNme, FldNme, EnmVal) = ('APLDCT', :field, :value);
  If sqlState >= '02';
    Clear description;
  EndIf;
  Return description;

End-Proc;


// Initialization subroutine, also called for a F5=Refresh
Dcl-Proc InitializeProgram;

  If not %open(CRLPRMF2);
    Open CRLPRMF2;
  EndIf;

  Clear dspVal;

  // Sets the call stack entry name for the MSG SFL, the call stack entry is the procedure name,
  // the first procedure is always Main. pgmNme is used in the screen headers.
  callStk = 'MAIN';
  pgmNme = psdsPgmNam;

  // Get Valid SFL Options and Function keys data structures
  fncDs = $GetFunctionKeys(psdsPgmNam);
  fncKeys = $NextFunctionKeys(fncDs);

  // * protect fields
  protectCpy = *on;
  protectKey = *on;
  protectDta = *on;

  If option = '1';
    mde = 'Create';
    protectKey = *off;
    protectDta = *off;
    $GetFieldLocation(psdsPgmNam:'SYSNME':outRow:outCol);
  ElseIf option = '2';
    mde = 'Revise';
    protectDta = *off;
    $GetFieldLocation(psdsPgmNam:'DES':outRow:outCol);
  ElseIf option = '3';
    mde = 'Copy';
    protectCpy = *off;
    protectKey = *off;
    protectDta = *off;
    $GetFieldLocation(psdsPgmNam:'SYSNME':outRow:outCol);
  ElseIf option = '4';
    mde = 'DeActivate';
    $GetFieldLocation(psdsPgmNam:'SYSNME':outRow:outCol);
  ElseIf option = '5';
    mde = 'Display';
    $GetFieldLocation(psdsPgmNam:'SYSNME':outRow:outCol);
  ElseIf option = '13';
    mde = 'ReActivate';
    $GetFieldLocation(psdsPgmNam:'SYSNME':outRow:outCol);
  Else;
    mde = 'Unknown';
    $GetFieldLocation(psdsPgmNam:'SYSNME':outRow:outCol);
  EndIf;

  // Display and process data
  Clear dta;
  Reset keep;
  If option = '1';
    dta.EmlSecDes = DescriptionOf('EMLSEC':'*NONE');
    dta.VfyCerDes = DescriptionOf('VFYCER':'Y');
    dta.SgnMtdDes = DescriptionOf('SGNMTD':'*NONE');
  Else;
    Exec SQL
      Select p.SysNme, p.Des, p.FrmEml, p.FrmNme, p.EmlSvr, p.EmlPor,
             coalesce(sec.EnmDes, p.EmlSec), coalesce(vfy.EnmDes, p.VfyCer), p.CerPth,
             coalesce(sgn.EnmDes, p.SgnMtd), p.SgnUsr, p.TknUrl, p.OauClt, p.OauScp,
             coalesce(acv.EnmDes,'Error')
      Into :dta
      From CRLPRM p
      left join DCTVAL as sec on (sec.DctNme,sec.fldNme,sec.enmVal) = ('APLDCT','EMLSEC',p.EmlSec)
      left join DCTVAL as vfy on (vfy.DctNme,vfy.fldNme,vfy.enmVal) = ('APLDCT','VFYCER',p.VfyCer)
      left join DCTVAL as sgn on (sgn.DctNme,sgn.fldNme,sgn.enmVal) = ('APLDCT','SGNMTD',p.SgnMtd)
      left join DCTVAL as acv on (acv.DctNme,acv.fldNme,acv.enmVal) = ('APLDCT','ACVROW',p.AcvRow)
      Where CrlPrmIdn = :pmrCrlPrmIdn;
    If option = '3';
      Exec SQL
        Select AlwDmn, LogDys, DtlDys, CpyEml, CpyDys, CpyMax, CpyPth Into :keep
        From CRLPRM Where CrlPrmIdn = :pmrCrlPrmIdn;
    EndIf;
  EndIf;
  Eval-Corr dspVal = dta;
  acvDes = dta.acvDes;
  sysNmeCpy = dta.sysNme;
  If option = '3';   // a copy needs a new system name
    Clear sysNme;
  EndIf;
  Clear pwdNew;
  LoadSecretStatus();

  SetAttributes();

End-Proc;
