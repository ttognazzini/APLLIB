**Free
Ctl-Opt Option(*SrcStmt:*nounref) DftActGrp(*No) ActGrp(*Caller) BndDir('APLLIB/APLLIB') Main(Main);

// Remote Output Queues - Load
// Fills a table in QTEMP with the output queues that send their spooled files to another system (they have a
// remote system). The list (RMTOTQD1) and the report (RMTOTQB1) read that table, each its own, so paging,
// sorting and searching do not read the queues again.
// The queues come from two system APIs: QUSLOBJ lists the output queues and QSPROUTQ reads each one.

/Copy APLLIB/QSRC,BASFNCV1PR // prototypes for all #$ procedures
/Copy QSRC,RMTOTQB2PR // Always include the prototype for the current program
/Copy QSRC,RMTOTQAP   // Retrieve Output Queue Information API

Dcl-Pr QUSCRTUS ExtPgm('QSYS/QUSCRTUS');
  space Char(20) Const;
  attribute Char(10) Const;
  size Int(10) Const;
  initialValue Char(1) Const;
  publicAuthority Char(10) Const;
  text Char(50) Const;
  replace Char(10) Const;
  errorCode LikeDs(apiErrorDs);
End-Pr;

Dcl-Pr QUSPTRUS ExtPgm('QSYS/QUSPTRUS');
  space Char(20) Const;
  spacePtr Pointer;
  errorCode LikeDs(apiErrorDs);
End-Pr;

Dcl-Pr QUSLOBJ ExtPgm('QSYS/QUSLOBJ');
  space Char(20) Const;
  format Char(8) Const;
  objectNameLib Char(20) Const;
  objectType Char(10) Const;
  errorCode LikeDs(apiErrorDs);
End-Pr;

Dcl-C SPACE 'RMTOTQB2  QTEMP     ';

// the list the API leaves in the user space: a header, then one entry for each object
Dcl-S spacePtr Pointer;
Dcl-Ds listHeader Qualified Based(spacePtr);
  listOffset Int(10) Pos(125);
  nbrEntries Int(10) Pos(133);
  entrySize  Int(10) Pos(137);
End-Ds;
Dcl-S entryPtr Pointer;
Dcl-Ds entry Qualified Based(entryPtr);
  name    Char(10);
  library Char(10);
End-Ds;

Exec SQL Set Option Commit = *none, UsrPrf = *owner, DatFmt = *ISO, DynUsrPrf = *owner, CloSQLCsr = *endmod;


Dcl-Proc Main;
  Dcl-Pi *n ExtPgm('RMTOTQB2');
    pmrOtqNme Char(10) Const;
    pmrOtqLib Char(10) Const;
    pmrTable Char(10) Const;
    pmrRows Packed(9);
  End-Pi;
  Dcl-S sqlStm Varchar(1000);
  Dcl-S status Char(3);
  Dcl-S writerType Char(7);
  Dcl-S text Char(50);
  Dcl-S i Int(10);

  pmrRows = 0;

  // the job's first load creates the table; after that it is only cleared, which is much faster than replacing it
  If #$ISOBJ(pmrTable:'*FILE':'QTEMP');
    sqlStm = 'Delete From QTEMP/' + %trim(pmrTable);
  Else;
    sqlStm = 'Create Table QTEMP/' + %trim(pmrTable) + ' (+
                OtqLib char(10) not null, +
                OtqNme char(10) not null, +
                OtqSts char(3) not null, +
                RmtSys varchar(255) not null, +
                RmtPrtQ varchar(255) not null, +
                WtrNme char(10) not null, +
                WtrSts char(10) not null, +
                WtrTyp char(7) not null, +
                NbrFle integer not null, +
                Txt char(50) not null)';
  EndIf;
  Exec SQL Execute Immediate :sqlStm;

  sqlStm = 'Insert into QTEMP/' + %trim(pmrTable) + ' values(?, ?, ?, ?, ?, ?, ?, ?, ?, ?)';
  Exec SQL Prepare insStm From :sqlStm;

  // the user space for the list is made once in the job and used again after that
  Reset apiErrorDs;
  QUSPTRUS(SPACE:spacePtr:apiErrorDs);
  If apiErrorDs.bytesAvail > 0;
    Reset apiErrorDs;
    QUSCRTUS(SPACE:'':262144:x'00':'*CHANGE':'':'*NO':apiErrorDs);
    If apiErrorDs.bytesAvail > 0;
      Return;
    EndIf;
  EndIf;

  // list the output queues; a library that does not exist gives an empty list
  Reset apiErrorDs;
  QUSLOBJ(SPACE:'OBJL0100':pmrOtqNme + pmrOtqLib:'*OUTQ':apiErrorDs);
  If apiErrorDs.bytesAvail > 0;
    Return;
  EndIf;
  QUSPTRUS(SPACE:spacePtr:apiErrorDs);
  If apiErrorDs.bytesAvail > 0;
    Return;
  EndIf;

  // keep the ones with a remote system
  For i = 1 To listHeader.nbrEntries;
    entryPtr = spacePtr + listHeader.listOffset + (i - 1) * listHeader.entrySize;
    Reset apiErrorDs;
    Clear outq0100;
    QSPROUTQ(outq0100:%size(outq0100):'OUTQ0100':entry.name + entry.library:apiErrorDs);
    // a queue deleted since it was listed, or one the job may not read, is left out
    If apiErrorDs.bytesAvail = 0 and outq0100.remoteSys <> '';
      Select;
        When outq0100.status = 'HELD';
          status = 'HLD';
        When outq0100.status = 'RELEASED';
          status = 'RLS';
        Other;
          status = outq0100.status;
      EndSl;
      Select;
        When outq0100.writer = '';
          writerType = '';
        When outq0100.writerType = '0';
          writerType = 'PRINTER';
        When outq0100.writerType = '2';
          writerType = 'REMOTE';
        Other;
          writerType = outq0100.writerType;
      EndSl;
      text = outq0100.text;
      If text = '*BLANK';
        text = '';
      EndIf;
      Exec SQL Execute insStm Using
        :entry.library, :entry.name, :status, :outq0100.remoteSys, :outq0100.remotePrtQ, :outq0100.writer,
        :outq0100.writerSts, :writerType, :outq0100.nbrFiles, :text;
      pmrRows += 1;
    EndIf;
  EndFor;

End-Proc;
