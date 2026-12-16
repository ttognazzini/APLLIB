**free
Ctl-Opt Option(*SrcStmt:*nounref) DftActGrp(*No) ActGrp(*Caller) Main(Main);

// Get Email Address from FKUSREML: Arrowhead Winch's program for command GETEML
// Arrowhead keeps its users' addresses in FKUSREML (FKUSR user, FKEML email), not in the APLLIB user master.
// Data area APLLIB/GETEMLPGM names this program on Arrowhead's systems; GETEMLB1 falls back to the user master
// when it finds nothing.
// Parameters, the same for every GETEML address program (see GETEMLB1):
//   1. User Char(10), input
//   2. Address Char(256), output, blank when none is found
//
// 12/16/2026 FKUSREML named in MRPS38S, so it runs with APLLIB (and MRPS38S) off the library list.

Exec SQL Set Option Commit = *none, CloSQLCsr = *endmod;

Dcl-Proc Main;
  Dcl-Pi *n ExtPgm('GETEMLFK');
    user Char(10) Const;
    address Char(256);
  End-Pi;

  Clear address;
  Exec SQL
    Select trim(FkEml)
    Into :address
    From MRPS38S.FKUSREML
    Where FkUsr = :user
    Fetch First Row Only;
  If sqlState >= '02';
    Clear address;
  EndIf;

End-Proc;
