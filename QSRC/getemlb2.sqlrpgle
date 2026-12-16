**free
Ctl-Opt Option(*SrcStmt:*nounref) DftActGrp(*No) ActGrp(*Caller) Main(Main);

// Get Email Address from the APLLIB user master (USRMST): the default program for command GETEML
// The user's email (USREML), else the address their output options send to (OTOEML). Only active users.
// Parameters, the same for every GETEML address program (see GETEMLB1):
//   1. User Char(10), input
//   2. Address Char(256), output, blank when none is found
//
// 12/16/2026 USRMST from this program's library, so it runs with APLLIB off the library list.

Exec SQL Set Option Commit = *none, CloSQLCsr = *endmod;

// program status data structure: this program's library, where USRMST is
Dcl-Ds psds PSDS Qualified;
  programLibrary Char(10) Pos(81);
End-Ds;

Dcl-Proc Main;
  Dcl-Pi *n ExtPgm('GETEMLB2');
    user Char(10) Const;
    address Char(256);
  End-Pi;

  Dcl-S statement Varchar(256);

  Clear address;
  statement = 'Select coalesce(nullif(trim(UsrEml), ''''), nullif(trim(OtoEml), ''''), '''') ' +
              'From ' + %trim(psds.programLibrary) + '.USRMST Where UsrPrf = ? and AcvRow = ''1''';
  Exec SQL Prepare GetAddress From :statement;
  Exec SQL Declare Addresses Cursor For GetAddress;
  Exec SQL Open Addresses Using :user;
  Exec SQL Fetch Addresses Into :address;
  If sqlState >= '02';
    Clear address;
  EndIf;
  Exec SQL Close Addresses;

End-Proc;
