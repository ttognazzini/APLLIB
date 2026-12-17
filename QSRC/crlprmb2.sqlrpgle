**Free
Ctl-Opt Option(*SrcStmt:*nodebugio:*nounref) DftActGrp(*No) ActGrp(*Caller) Main(Main) BndDir('QC2LE');

// Curl Email Parameters - Sign-in Secret
//
// Keeps the sign-in password (*LOGIN, *PLAIN) or OAuth client secret (*OAUTH2) for a system in validation list
// CRLVLDL, in this program's library, so it is never in a table, a source member or on a screen.  The validation
// list encrypts it; it can be read back only because the entries are added with QsyEncryptData = 1 and system
// value QRETSVRSEC is 1.
//
// It adopts its owner (Set Option UsrPrf, so a plain option 14 compile does it), owned by the same
// profile that owns CRLVLDL; CRLVLDL is *PUBLIC *EXCLUDE.  Only two
// callers are answered, both from this program's own library: SNDCRLB1 may *GET, CRLPRMD2 may *SET, *REMOVE and
// *EXISTS.  Anyone else gets found = 'N'.
//
// Parameters
//   action   *GET, *SET, *REMOVE or *EXISTS
//   system   CRLPRM system name (SYSNME), the validation list entry id
//   secret   in for *SET, out for *GET
//   found    Y when it worked (*EXISTS: the entry exists)
//   message  why not, when found is N
//
// 2026-12-08  New.
// 2026-12-08  Pad the list name to 10 in the qualified name (it was CRLVLDLTTOGNAZZIN).
// 2026-12-08  Attribute descriptor laid out as QSYVLDL has it (CPF9872 reason 2 in QSYVLDL2); attribute CCSID -1,
//             location/type 0 and entry data length 1, or the add is EINVAL.

Dcl-C VLDL_NAME 'CRLVLDL';
Dcl-C ENCRYPT_ATTRIBUTE 'QsyEncryptData';

// Validation list API structures (QSYSINC/H QSYVLDL)
Dcl-Ds entryIdDs Qualified Template;
  len Int(10);
  ccsid Uns(10);
  id Char(100);
End-Ds;

Dcl-Ds encryptedDataDs Qualified Template;
  len Int(10);
  ccsid Uns(10);
  data Char(600);
End-Ds;

Dcl-Ds entryDataDs Qualified Template;
  len Int(10);
  ccsid Uns(10);
  data Char(1000);
End-Ds;

Dcl-Ds returnedEntryDs Qualified Template Align;
  entryId LikeDs(entryIdDs);
  encrypted LikeDs(encryptedDataDs);
  entryData LikeDs(entryDataDs);
  reserved Char(4);
  moreInfo Pointer;
End-Ds;

// Qsy_Attr_Info_T with one Qsy_Attr_Descr_T, as QSYSINC/QRPGLESRC(QSYVLDL) lays them out: the descriptor is 224
// long and holds the Qsy_In_VLDL_T value block itself, not a pointer to it. Reserved bytes must be x'00'.
Dcl-Ds attributeInfoDs Qualified Template Align;
  count Int(10) Inz(0);   // 0  Number_Attrs (every Int needs Inz(0): Inz(*LikeDs) leaves them blank)
  reserved Char(12) Inz(*AllX'00');  // 4  Res_Align
  location Int(10) Inz(0); // 16 Attr_Location: 0 = QSY_IN_VLDL
  type Int(10) Inz(0);    // 20 Attr_Type: 0 = QSY_SYSTEM_ATTR
  reserved2 Char(8) Inz(*AllX'00');  // 24 Attr_Res
  attributeId Pointer;    // 32 Attr_ID, a null-terminated name
  otherDescr Char(32) Inz(*AllX'00'); // 48 Attr_Other_Descr
  valueCcsid Int(10) Inz(-1); // 80 Attr_VLDL.Attr_CCSID: must be -1 for QsyEncryptData
  valueLen Int(10) Inz(0); // 84 Attr_VLDL.Attr_Len
  reserved3 Char(8) Inz(*AllX'00');  // 88 Attr_VLDL.Attr_Res
  value Pointer;          // 96 Attr_VLDL.Attr_Value
  reserved4 Char(128) Inz(*AllX'00'); // 112 rest of the value union and Attr_Other_Data, to 240
End-Ds;

Dcl-Pr QsyAddValidationLstEntry Int(10) ExtProc('QsyAddValidationLstEntry');
  vldl Char(20) Const;
  entryId LikeDs(entryIdDs) Const;
  encrypted LikeDs(encryptedDataDs) Const;
  entryData LikeDs(entryDataDs) Const;
  attributes Pointer Value;
End-Pr;

Dcl-Pr QsyChangeValidationLstEntry Int(10) ExtProc('QsyChangeValidationLstEntry');
  vldl Char(20) Const;
  entryId LikeDs(entryIdDs) Const;
  encrypted LikeDs(encryptedDataDs) Const;
  entryData LikeDs(entryDataDs) Const;
  attributes Pointer Value;
End-Pr;

Dcl-Pr QsyFindValidationLstEntry Int(10) ExtProc('QsyFindValidationLstEntry');
  vldl Char(20) Const;
  entryId LikeDs(entryIdDs) Const;
  entry LikeDs(returnedEntryDs);
End-Pr;

Dcl-Pr QsyRemoveValidationLstEntry Int(10) ExtProc('QsyRemoveValidationLstEntry');
  vldl Char(20) Const;
  entryId LikeDs(entryIdDs) Const;
End-Pr;

Dcl-Pr errno Pointer ExtProc('__errno') End-Pr;
Dcl-Pr strerror Pointer ExtProc('strerror');
  number Int(10) Value;
End-Pr;

Dcl-Ds psds Psds Qualified;
  programName *Proc;
  programLibrary Char(10) Pos(81);
End-Ds;

Dcl-S vldl Char(20);

Exec SQL Set Option Commit = *none, Naming = *sql, UsrPrf = *owner, DynUsrPrf = *owner,
                    CloSQLCsr = *endmod;


Dcl-Proc Main;
  Dcl-Pi *n ExtPgm('CRLPRMB2');
    pmrAction Char(10) Const;
    pmrSystem Char(8) Const;
    pmrSecret Varchar(512);
    pmrFound Char(1);
    pmrMessage Varchar(256);
  End-Pi;
  Dcl-S caller Char(10);

  pmrFound = 'N';
  Clear pmrMessage;
  // Qualified name: the list name padded to 10, then the library (VLDL_NAME is only 7 long)
  vldl = %subst(VLDL_NAME + '          ':1:10) + psds.programLibrary;

  // Only SNDCRLB1 may read a secret, only CRLPRMD2 may change one, both from this library
  caller = CallingProgram();
  If pmrAction = '*GET' and caller <> 'SNDCRLB1' or
     pmrAction <> '*GET' and caller <> 'CRLPRMD2';
    pmrMessage = 'CRLPRMB2 does not answer ' + %trim(caller) + '.';
    Return;
  EndIf;

  If pmrSystem = '';
    pmrMessage = 'no system name was given.';
    Return;
  EndIf;

  Select;
    When pmrAction = '*GET';
      GetSecret(pmrSystem:pmrSecret:pmrFound:pmrMessage);
    When pmrAction = '*EXISTS';
      Exists(pmrSystem:pmrFound:pmrMessage);
    When pmrAction = '*SET';
      SetSecret(pmrSystem:pmrSecret:pmrFound:pmrMessage);
    When pmrAction = '*REMOVE';
      RemoveSecret(pmrSystem:pmrFound:pmrMessage);
    Other;
      pmrMessage = 'action ' + %trim(pmrAction) + ' is not valid.';
  EndSl;

End-Proc;


// Return the secret for a system
Dcl-Proc GetSecret;
  Dcl-Pi *n;
    system Char(8) Const;
    secret Varchar(512);
    found Char(1);
    message Varchar(256);
  End-Pi;
  Dcl-Ds entry LikeDs(returnedEntryDs) Inz;

  Clear secret;
  If QsyFindValidationLstEntry(vldl:EntryId(system):entry) <> 0;
    message = 'no sign-in password is set (' + LastError() + ').';
    Return;
  EndIf;
  If entry.encrypted.len <= 0;
    message = 'the sign-in password can''t be read back. System value QRETSVRSEC must be 1.';
    Return;
  EndIf;
  secret = %subst(entry.encrypted.data:1:entry.encrypted.len);
  Clear entry;
  found = 'Y';

End-Proc;


// Is there a secret for a system
Dcl-Proc Exists;
  Dcl-Pi *n;
    system Char(8) Const;
    found Char(1);
    message Varchar(256);
  End-Pi;
  Dcl-Ds entry LikeDs(returnedEntryDs) Inz;

  If QsyFindValidationLstEntry(vldl:EntryId(system):entry) = 0;
    found = 'Y';
  Else;
    message = LastError();
  EndIf;
  Clear entry;

End-Proc;


// Add or change the secret for a system, creating the validation list the first time
Dcl-Proc SetSecret;
  Dcl-Pi *n;
    system Char(8) Const;
    secret Varchar(512);
    found Char(1);
    message Varchar(256);
  End-Pi;
  Dcl-Ds encrypted LikeDs(encryptedDataDs) Inz;
  Dcl-Ds entryData LikeDs(entryDataDs) Inz;
  Dcl-Ds attributes LikeDs(attributeInfoDs) Inz(*LikeDs);
  Dcl-S attributeName Char(15);
  Dcl-S findable Char(1) Inz('1');
  Dcl-S cmd Varchar(256);

  If %len(secret) = 0 or %len(secret) > 600;
    message = 'the password must be 1 to 600 characters.';
    Return;
  EndIf;

  // Create the validation list the first time, closed to everyone but its owner
  If not ObjectExists();
    cmd = 'CRTVLDL VLDL(' + %trim(psds.programLibrary) + '/' + VLDL_NAME + ') AUT(*EXCLUDE) +
           TEXT(''SNDCURLEML sign-in passwords (CRLPRM)'')';
    Exec SQL Call QSYS2.QCMDEXC(:cmd);
    If sqlCode < 0;
      message = 'validation list ' + VLDL_NAME + ' could not be created.';
      Return;
    EndIf;
  EndIf;

  encrypted.len = %len(secret);
  encrypted.data = secret;
  // Entry data must be 1 to 1000 long (0 is EINVAL): one blank
  entryData.len = 1;
  entryData.data = ' ';

  // QsyEncryptData = 1: the secret can be read back by QsyFindValidationLstEntry
  attributeName = ENCRYPT_ATTRIBUTE + x'00';
  attributes.count = 1;
  attributes.location = 0; // QSY_IN_VLDL
  attributes.type = 0;     // QSY_SYSTEM_ATTR
  attributes.attributeId = %addr(attributeName);
  attributes.valueCcsid = -1;
  attributes.valueLen = 1;
  attributes.value = %addr(findable);

  If QsyChangeValidationLstEntry(vldl:EntryId(system):encrypted:entryData:%addr(attributes)) <> 0;
    If QsyAddValidationLstEntry(vldl:EntryId(system):encrypted:entryData:%addr(attributes)) <> 0;
      message = 'the password could not be saved (' + LastError() + ').';
      Clear encrypted;
      Return;
    EndIf;
  EndIf;
  Clear encrypted;
  found = 'Y';

End-Proc;


// Remove the secret for a system; one that isn't there is fine
Dcl-Proc RemoveSecret;
  Dcl-Pi *n;
    system Char(8) Const;
    found Char(1);
    message Varchar(256);
  End-Pi;

  If ObjectExists();
    QsyRemoveValidationLstEntry(vldl:EntryId(system));
  EndIf;
  found = 'Y';
  Clear message;

End-Proc;


// The validation list entry id for a system
Dcl-Proc EntryId;
  Dcl-Pi *n LikeDs(entryIdDs);
    system Char(8) Const;
  End-Pi;
  Dcl-Ds id LikeDs(entryIdDs) Inz;

  id.len = %len(%trim(system));
  id.ccsid = 0;
  id.id = %trim(system);
  Return id;

End-Proc;


// Does the validation list exist
Dcl-Proc ObjectExists;
  Dcl-Pi *n Ind;
  End-Pi;
  Dcl-S count Int(10);
  Dcl-S library Char(10);
  Dcl-S object Char(10) Inz(VLDL_NAME);

  library = psds.programLibrary;
  Exec SQL
    Select count(*) Into :count
    From Table(QSYS2.OBJECT_STATISTICS(:library, '*VLDL', :object)) o;
  Return sqlCode = 0 and count > 0;

End-Proc;


// The program that called this one, if it is in this program's library
Dcl-Proc CallingProgram;
  Dcl-Pi *n Char(10);
  End-Pi;
  Dcl-S caller Char(10);
  Dcl-S library Char(10);

  Exec SQL
    Select PROGRAM_NAME, PROGRAM_LIBRARY_NAME Into :caller, :library
    From Table(QSYS2.STACK_INFO('*')) s
    Where ENTRY_TYPE <> 'LIC'
      and PROGRAM_NAME <> :psds.programName
      and PROGRAM_LIBRARY_NAME not in ('QSYS', 'QSYS2')
      and ORDINAL_POSITION < (Select min(ORDINAL_POSITION) From Table(QSYS2.STACK_INFO('*')) m
                              Where m.PROGRAM_NAME = :psds.programName)
    Order By ORDINAL_POSITION Desc
    Fetch First Row Only;
  If sqlCode <> 0 or library <> psds.programLibrary;
    Return '*UNKNOWN';
  EndIf;
  Return caller;

End-Proc;


// The text of the last C API error
Dcl-Proc LastError;
  Dcl-Pi *n Varchar(128);
  End-Pi;
  Dcl-S number Int(10) Based(errnoPointer);
  Dcl-S errnoPointer Pointer;

  errnoPointer = errno();
  Return 'errno ' + %char(number) + ': ' + %str(strerror(number));

End-Proc;
