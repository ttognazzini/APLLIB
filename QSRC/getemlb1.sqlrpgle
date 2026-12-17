**free
Ctl-Opt Option(*SrcStmt:*nounref) DftActGrp(*No) ActGrp(*Caller) Main(Main);

// Get Email Address, processes command GETEML
//
// Where a user's email address is kept differs from one company to the next, so this program doesn't look it
// up itself. It calls the program named in data area GETEMLPGM in this program's library (APLLIB), which each
// system points at its own:
//   CRTDTAARA DTAARA(APLLIB/GETEMLPGM) TYPE(*CHAR) LEN(21) VALUE('MYLIB/MYPGM') TEXT('GETEML: address program')
// A name with no library is taken from this program's library. With no data area, or a blank one, it uses
// GETEMLB2 in this program's library, which reads the APLLIB user master (USRMST).
// If the named program finds nothing, or cannot be called, GETEMLB2 is tried as well.
//
// A program for GETEMLPGM takes two parameters, and must clear the address when it finds none:
//   1. User Char(10), input
//   2. Address Char(256), output
// GETEMLB2 (user master) is the model; Arrowhead Winch's is GETEMLFK (its table FKUSREML).
//
// Changes
// 12/09/2026 Rewritten from the Arrowhead-only version (FKUSREML and a fixed address for TTOGNAZZIN) so APLLIB
//            works for any company: the data area names each system's program. The address is now cleared when
//            none is found, and the user is the job's current user, also right in server jobs.
// 12/16/2026 Runs with APLLIB off the library list: the data area, GETEMLB2 and a program named without a library
//            are found in this program's library; QMHSNDPM and QCPFMSG in QSYS.

// program status data structure: this program's library and the current user
Dcl-Ds psds PSDS;
  programLibrary Char(10) Pos(81);
  currentUser Char(10) Pos(358);
End-Ds;

Dcl-S defaultProgram Char(21); // GETEMLB2 in this program's library

Dcl-S areaName Char(21); // GETEMLPGM in this program's library
Dcl-S setting Char(21) DtaAra(areaName); // this system's address program
Dcl-S name Char(21); // the program Lookup calls
Dcl-Pr AddressProgram ExtPgm(name);
  user Char(10) Const;
  address Char(256);
End-Pr;

Dcl-Pr QMHSNDPM ExtPgm('QSYS/QMHSNDPM');
  messageId Char(7) Const;
  messageFile Char(20) Const;
  messageData Char(512) Const Options(*VarSize);
  messageLength Int(10) Const;
  messageType Char(10) Const;
  callStackEntry Char(10) Const;
  callStackCounter Int(10) Const;
  messageKey Char(4);
  errorCode Char(8) Const;
End-Pr;

Dcl-Proc Main;
  Dcl-Pi *n ExtPgm('GETEMLB1');
    emlAdd Char(50);
    pmrUsrPrf Char(10) Options(*nopass);
  End-Pi;
  Dcl-S usrPrf Char(10);
  Dcl-S address Char(256);
  Dcl-S program Char(21);

  // if a user is not passed, use the current user
  If %parms() >= 2 and %addr(pmrUsrPrf) <> *null and pmrUsrPrf <> '';
    usrPrf = %upper(pmrUsrPrf);
  Else;
    usrPrf = currentUser;
  EndIf;

  // this system's program, from the data area, both in this program's library
  defaultProgram = %trim(programLibrary) + '/GETEMLB2';
  areaName = %trim(programLibrary) + '/GETEMLPGM';
  Clear setting;
  In(e) setting;
  If %error;
    Clear setting;
  EndIf;
  program = %upper(%trim(setting));
  If %subst(program:1:6) = '*LIBL/';
    program = %subst(program:7);
  EndIf;
  If program = '';
    program = defaultProgram;
  ElseIf %scan('/':program) = 0;
    program = %trim(programLibrary) + '/' + program;
  EndIf;

  address = Lookup(program:usrPrf);

  // nothing found: the user master is the last place to look
  If address = '' and program <> defaultProgram;
    address = Lookup(defaultProgram:usrPrf);
  EndIf;

  emlAdd = address;

End-Proc;


// Call an address program; '' when it finds nothing or cannot be called (a diagnostic in the job log says so)
Dcl-Proc Lookup;
  Dcl-Pi *n Char(256);
    program Char(21) Const;
    user Char(10) Const;
  End-Pi;
  Dcl-S address Char(256);
  Dcl-S key Char(4);
  Dcl-S text Varchar(200);

  name = program;
  Clear address;
  Monitor;
    AddressProgram(user:address);
  On-Error;
    Clear address;
    text = 'GETEML: program ' + %trim(program) + ' (data area ' + %trim(areaName) + ') could not be called. ' +
           'See the messages above.';
    Monitor;
      QMHSNDPM('CPF9897':'QCPFMSG   QSYS':text:%len(text):'*DIAG':'*':0:key:x'0000000000000000');
    On-Error;
    EndMon;
  EndMon;
  Return address;

End-Proc;
