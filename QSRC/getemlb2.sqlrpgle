**free
Ctl-Opt Option(*SrcStmt:*nounref) DftActGrp(*No) ActGrp(*Caller) Main(Main);

// Get Email Address from the APLLIB user master (USRMST): the default program for command GETEML
// The user's email (USREML), else the address their output options send to (OTOEML). Only active users.
// Parameters, the same for every GETEML address program (see GETEMLB1):
//   1. User Char(10), input
//   2. Address Char(256), output, blank when none is found

Exec SQL Set Option Commit = *none, CloSQLCsr = *endmod;

Dcl-Proc Main;
  Dcl-Pi *n ExtPgm('GETEMLB2');
    user Char(10) Const;
    address Char(256);
  End-Pi;

  Clear address;
  Exec SQL
    Select coalesce(nullif(trim(UsrEml), ''), nullif(trim(OtoEml), ''), '')
    Into :address
    From USRMST
    Where UsrPrf = :user and AcvRow = '1';
  If sqlState >= '02';
    Clear address;
  EndIf;

End-Proc;
