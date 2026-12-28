**Free
Ctl-Opt Option(*SrcStmt:*nounref) DftActGrp(*No) ActGrp(*New) BndDir('APLLIB/APLLIB') main(Main);

// START DEBUG FOR BATCH JOBS
// compile as QSECOFR and USRPRF(*OWNER)
// Table DBGBCH is read from this program's own library, never the library list.

/Copy APLLIB/QSRC,BASFNCV1PR // prototypes for all #$ procedures
/Copy APLLIB/QSRC,APLSRVV1PR // prototypes for $ procedures used for template programs

Exec SQL Set Option Commit = *none, UsrPrf = *owner, datfmt = *ISO, DynUsrPrf = *owner, CloSQLCsr = *endmod;

// Program entry procedure
Dcl-Proc Main;
  Dcl-Pi *n ExtPgm('DBGBCHB1');
    usrPrf char(10);
  End-Pi;
  Dcl-S dbgPgm    char(10);
  Dcl-S dbgPgmLib char(10);
  Dcl-S dbgDqNm   char(10);
  Dcl-S dbgDqLb   char(10);
  Dcl-S dbgJbNm   char(10);
  Dcl-S dbgJbUs   char(10);
  Dcl-S dbgJbNo   char(6);
  Dcl-S statement varchar(300);
  Dcl-S readState char(5);
  Dcl-S readCode  packed(4);

  // If user is *CURRENT replace with the current user
  If usrPrf = '*CURRENT';
    usrPrf = user;
  EndIf;

  // Get the data for the user from DBGBCH in this program's library
  statement = 'Select dbgPgm, dbgPgmLib, dbgDqNm, dbgDqLb, dbgJbNm, dbgJbUs, dbgJbNo +
               From ' + %trim(psdsPgmLib) + '/DBGBCH +
               Where dbgUser = ?';
  Exec SQL Declare DbgCsr Cursor For DbgStmt;
  Exec SQL Prepare DbgStmt From :statement;
  If sqlState < '02000';
    Exec SQL Open DbgCsr Using :usrPrf;
  EndIf;
  If sqlState < '02000';
    Exec SQL Fetch DbgCsr
      Into :dbgPgm,:dbgPgmLib,:dbgDqNm,:dbgDqLb,:dbgJbNm,:dbgJbUs,:dbgJbNo;
    readState = sqlState;
    readCode = sqlCode;
    Exec SQL Close DbgCsr;
  Else;
    readState = sqlState;
    readCode = sqlCode;
  EndIf;
  If readState = '02000';
    #$SNDMSG('Debug information not found for user':'*INFO');
    Return;
  ElseIf readState > '02000';
    #$SNDMSG('Error in SQL, text = ' + #$SQLMessage(readCode):'*INFO');
    Return;
  EndIf;

  // righ justify and zero pad job number
  evalr dbgJbNo = '000000' + %trim(dbgJbNo);

  // end and restart the service job and debug in case they were already started
  #$CMD('ENDDBG':1);
  #$CMD('ENDSRVJOB':1);
  #$CMD('STRSRVJOB '+%trim(dbgJbNo)+'/'+%trim(dbgJbUs)+'/'+%trim(dbgJbNm):1);
  #$CMD('STRDBG PGM('+%trim(dbgPgmLib)+'/'+%trim(dbgPgm)+') UPDPROD(*YES)':1);

  // send an entry to the data queue so the program is released
  #$CMD('CALL PGM(QSNDDTAQ) PARM('+dbgDqNm+' '+ dbgDqLb+' x''00001F'' Y)');

End-Proc;
