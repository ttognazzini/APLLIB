**free
Ctl-Opt Option(*SrcStmt) DftActGrp(*No) ActGrp(*new) BndDir('APLLIB/APLLIB') Main(Main);

// Export Journal Entries - EXPJRN CPP

// This program writes the journal entries of an object to a file.  For a database file every
// entry is split back into the columns of the original file, so the output can be queried like
// the file itself.
//   1. DSPJRN writes the raw entries to a work file in QTEMP.
//   2. The raw entries are reformatted to our header columns followed by the record image.
//   3. The output file is created with the same header columns, followed by the columns of the
//      template file.  It is created from SQL if the template file was created from SQL, and from DDS
//      if not, so every column has the same type, length and format as the original.
//   4. CPYF FMTOPT(*NOCHK) lays the record images over the columns.  This is a straight copy of
//      the bytes, so invalid numbers in the original file stay the way they are.
//   5. Columns that were null in the entry are set to null.

/Copy APLLIB/QSRC,BASFNCV1PR // prototypes for all #$ procedures

// Work files
Dcl-C RAW 'QTEMP/EXPJRNW1';
Dcl-C WORK 'QTEMP/EXPJRNW2';
Dcl-C ADDED 'QTEMP/EXPJRNW3';
Dcl-C DDS 'QTEMP/EXPJRNW4';
Dcl-C FIELDS 'QTEMP/EXPJRNW5';

// Entry types to export for each object type
Dcl-C FILE_ENTRIES 'JRNCDE(*ALL) ENTTYP(BR DL DR PT PX UB UP UR CR DM)';
Dcl-C NO_IMAGE '(''CR'',''DM'',''DR'')'; // file entries that do not hold a record
Dcl-C DTAARA_ENTRIES 'JRNCDE(E) ENTTYP(EE EA EB)';
Dcl-C DTAQ_ENTRIES 'JRNCDE(Q) ENTTYP(QS QR QK QL QJ QC)';

// Header columns, in the order they are in the output file
Dcl-C HEADER 'JOENTL, JOSEQN, JOCODE, JOENTT, JODATE, JOTIME, JOJOB, JOUSER, JONBR, JOPGM, +
              JOOBJ, JOLIB, JOMBR, JOCTRR, JOFLAG, JOCCID, JOINCDAT, JOMINESD, JOTSTP, JOUSPF, +
              JOPGMLIB, JORADR, JORCV';

Dcl-S objNme char(10);
Dcl-S objLib char(10);
Dcl-S objTyp char(10);
Dcl-S mbr char(10);
Dcl-S outNme char(10);
Dcl-S outLib char(10);
Dcl-S mbrOpt char(10);
Dcl-S tplNme char(10);
Dcl-S tplLib char(10);
Dcl-S jrnNme char(10);
Dcl-S jrnLib char(10);
Dcl-S rcvRng varchar(50);
Dcl-S frmDte date;
Dcl-S toDte date;
Dcl-S imgLen int(10); // length of the record image
Dcl-S colCnt int(10); // number of columns in the template file
Dcl-S sqlFile ind; // the output file is created from SQL and not from DDS
Dcl-S target varchar(21); // file the entries are built in
Dcl-S tgtSql varchar(25); // same file, as used in an SQL statement
Dcl-S entCnt int(20);
Dcl-S noImgCnt int(20); // number of entries that do not hold a record
Dcl-S errMsg varchar(500); // an error was found if this is not blank

// Parameter data structures for the journal receiver range
Dcl-Ds rcvRngDs Template Qualified;
  count int(5);
  frmRcv char(20);
  toRcv char(20);
End-Ds;

// default SQL options, rarely do any of these change
Exec SQL Set Option Commit = *none, UsrPrf = *user, DynUsrPrf = *user, datfmt = *ISO, CloSQLCsr = *endmod;


// Main procedure
Dcl-Proc Main;
  Dcl-Pi *n ExtPgm('EXPJRNB1');
    pmrObj char(20);
    pmrObjTyp char(10);
    pmrMbr char(10);
    pmrFrmDte char(10);
    pmrFrmTim char(6);
    pmrToDte char(10);
    pmrToTim char(6);
    pmrOutFile char(20);
    pmrMbrOpt char(10);
    pmrTplFile char(20);
    pmrJrn char(20);
    pmrRcvRng LikeDs(rcvRngDs);
  End-Pi;

  objNme = %subst(pmrObj:1:10);
  objLib = %subst(pmrObj:11:10);
  objTyp = pmrObjTyp;
  mbr = pmrMbr;
  outNme = %subst(pmrOutFile:1:10);
  outLib = %subst(pmrOutFile:11:10);
  mbrOpt = pmrMbrOpt;
  tplNme = %subst(pmrTplFile:1:10);
  tplLib = %subst(pmrTplFile:11:10);
  jrnNme = %subst(pmrJrn:1:10);
  jrnLib = %subst(pmrJrn:11:10);
  SetRcvRng(pmrRcvRng);

  GetDate(pmrFrmDte:frmDte);
  GetDate(pmrToDte:toDte);
  If errMsg = '';
    FindObject();
  EndIf;
  If errMsg = '';
    FindTemplate();
  EndIf;
  If errMsg = '';
    CheckOutput();
  EndIf;
  If errMsg = '';
    ReadJournal(pmrFrmTim:pmrToTim);
  EndIf;
  If errMsg = '';
    BuildWork();
  EndIf;
  If errMsg = '';
    BuildOutput();
  EndIf;
  If errMsg = '';
    SetNulls();
  EndIf;
  If errMsg = '' and mbrOpt = '*ADD' and target = ADDED;
    AddToOutput();
  EndIf;
  CleanUp();

  If errMsg <> '';
    #$SNDMSG(errMsg:'*ESCAPE');
  ElseIf entCnt = 0;
    #$SNDMSG('No journal entries found for ' + Qual(objLib:objNme) + '. File ' + Qual(outLib:outNme) +
             ' has no new records.':'*COMP');
  Else;
    #$SNDMSG(%char(entCnt) + ' journal entries for ' + Qual(objLib:objNme) + ' exported to ' +
             Qual(outLib:outNme) + '.':'*COMP');
  EndIf;

End-Proc;


// Build the receiver range parameter for DSPJRN
Dcl-Proc SetRcvRng;
  Dcl-Pi *n;
    rng LikeDs(rcvRngDs) Const;
  End-Pi;

  rcvRng = %trim(%subst(rng.frmRcv:1:10));
  If %subst(rcvRng:1:1) <> '*';
    rcvRng = Qual(%subst(rng.frmRcv:11:10):%subst(rng.frmRcv:1:10));
    If rng.count < 2 or %subst(rng.toRcv:1:1) = '*';
      rcvRng += ' *CURRENT';
    Else;
      rcvRng += ' ' + Qual(%subst(rng.toRcv:11:10):%subst(rng.toRcv:1:10));
    EndIf;
  EndIf;

End-Proc;


// Convert a date parameter.  It can be *CURRENT, a number of days back, or a date.
Dcl-Proc GetDate;
  Dcl-Pi *n;
    pmrDte char(10) Const;
    dte date;
  End-Pi;
  Dcl-S dgt varchar(10);

  dgt = %scanrpl('/':'':%scanrpl('-':'':%scanrpl('.':'':%trim(pmrDte))));

  Monitor;
    Select;
      When pmrDte = '*CURRENT';
        dte = %date();
      When %subst(pmrDte:5:1) = '-';
        dte = %date(dgt:*iso0);
      When %len(dgt) < 6;
        dte = %date() - %days(%int(dgt));
      When JobDatFmt() = 'YYMMDD' and %len(dgt) = 8;
        dte = %date(dgt:*iso0);
      When JobDatFmt() = 'YYMMDD';
        dte = %date(dgt:*ymd0);
      When JobDatFmt() = 'DDMMYY' and %len(dgt) = 8;
        dte = %date(dgt:*eur0);
      When JobDatFmt() = 'DDMMYY';
        dte = %date(dgt:*dmy0);
      When %len(dgt) = 8;
        dte = %date(dgt:*usa0);
      Other;
        dte = %date(dgt:*mdy0);
    EndSl;
  On-Error;
    errMsg = 'Date ' + %trim(pmrDte) + ' is not valid. Enter *CURRENT, a number of days back, or a date.';
  EndMon;

End-Proc;


// Returns the format of dates in this job, in the form SQL uses
Dcl-Proc JobDatFmt;
  Dcl-Pi *n varchar(6) End-Pi;
  Dcl-S tst varchar(8);

  tst = %char(d'2001-02-03':*jobrun0);
  Select;
    When tst = '010203';
      Return 'YYMMDD';
    When tst = '030201';
      Return 'DDMMYY';
    When tst = '01034';
      Return 'YYDDD';
    Other;
      Return 'MMDDYY';
  EndSl;

End-Proc;


// Find the object and the journal it is journaled to
Dcl-Proc FindObject;
  Dcl-S journaled varchar(3);
  Dcl-S objJrn varchar(10);
  Dcl-S objJrnLib varchar(10);

  #$ObjD = #$RTVOBJD(objNme:objLib:objTyp);
  If #$ODRtnLib = '';
    errMsg = 'Object ' + Qual(objLib:objNme) + ' type ' + %trim(objTyp) + ' not found.';
    Return;
  EndIf;
  objLib = #$ODRtnLib;

  Exec SQL
    Select coalesce(journaled,'NO'), coalesce(journal_name,''), coalesce(journal_library,'')
      into :journaled, :objJrn, :objJrnLib
      from Table(QSYS2.OBJECT_STATISTICS(rtrim(:objLib),rtrim(:objTyp),rtrim(:objNme))) as o
      fetch first row only;

  // The journal can be passed for an object that is not journaled any more
  If jrnNme = '*OBJ';
    If sqlState <> '00000' or journaled <> 'YES';
      errMsg = 'Object ' + Qual(objLib:objNme) + ' is not journaled. Enter the journal in JRN if +
                it was journaled before.';
      Return;
    EndIf;
    jrnNme = objJrn;
    jrnLib = objJrnLib;
  EndIf;

End-Proc;


// Find the template file, and get the length and the number of columns of its records
Dcl-Proc FindTemplate;
  Dcl-S lobCnt int(10);
  Dcl-S tblTyp char(1);

  // Data areas and data queues have no columns, the entry is exported as text
  If objTyp <> '*FILE';
    imgLen = 2100;
    colCnt = 1;
    sqlFile = *on;
    Return;
  EndIf;

  If tplNme = '*OBJ';
    tplNme = objNme;
    tplLib = objLib;
  EndIf;
  #$ObjD = #$RTVOBJD(tplNme:tplLib:'*FILE');
  If #$ODRtnLib = '';
    errMsg = 'Template file ' + Qual(tplLib:tplNme) + ' not found.';
    Return;
  EndIf;
  tplLib = #$ODRtnLib;

  Exec SQL
    Select row_length, column_count, table_type into :imgLen, :colCnt, :tblTyp
      from QSYS2.SYSTABLES
      where system_table_schema = :tplLib and system_table_name = :tplNme and table_type in ('T','P');
  If sqlState <> '00000';
    errMsg = 'File ' + Qual(tplLib:tplNme) + ' is not a physical file.';
    Return;
  EndIf;
  sqlFile = (tblTyp = 'T');

  // The data of a large object is not in the record image
  Exec SQL
    Select count(*) into :lobCnt
      from QSYS2.SYSCOLUMNS
      where system_table_schema = :tplLib and system_table_name = :tplNme
        and data_type in ('CLOB','BLOB','DBCLOB','XML','DATALINK');
  If lobCnt > 0;
    errMsg = 'File ' + Qual(tplLib:tplNme) + ' has large object columns, which can not be exported.';
  EndIf;

End-Proc;


// Set the default output file name and make sure it is OK to write to it
Dcl-Proc CheckOutput;
  Dcl-S chkStm varchar(200);

  // The default name is the object name, without PF at the end, followed by RJ
  If outNme = '*DFT';
    outNme = objNme;
    If #$LAST(%trim(objNme):2) = 'PF' and %len(%trim(objNme)) > 2;
      outNme = %subst(objNme:1:%len(%trim(objNme))-2);
    EndIf;
    outNme = %trim(%subst(outNme:1:8)) + 'RJ';
  EndIf;
  If outLib = '*USER';
    Exec SQL Set :outLib = current_user;
  EndIf;
  If not #$ISLIB(outLib);
    errMsg = 'Output library ' + %trim(outLib) + ' not found.';
    Return;
  EndIf;

  // Only write to a file this command created, so a real file is never replaced by mistake
  If #$ISFILE(outNme:outLib);
    chkStm = 'Select JOENTL, JOSEQN, JOCODE, JOENTT, JOCTRR from ' + Quoted(outLib:outNme);
    Exec SQL Prepare chkFile from :chkStm;
    If sqlCode < 0;
      errMsg = 'File ' + Qual(outLib:outNme) + ' already exists and does not hold journal entries. +
                It was not changed.';
      Return;
    EndIf;
    target = ADDED;
  EndIf;
  If mbrOpt = '*REPLACE' or target = '';
    target = Qual(outLib:outNme);
  EndIf;

End-Proc;


// Read the entries from the journal to the raw work file
Dcl-Proc ReadJournal;
  Dcl-Pi *n;
    frmTim char(6) Const;
    toTim char(6) Const;
  End-Pi;
  Dcl-S cmd varchar(1000);

  CleanUp();
  cmd = 'DSPJRN JRN(' + Qual(jrnLib:jrnNme) + ') RCVRNG(' + rcvRng + ')';
  Select;
    When objTyp = '*FILE';
      cmd += ' FILE((' + Qual(objLib:objNme) + ' ' + %trim(mbr) + ')) ' + FILE_ENTRIES;
    When objTyp = '*DTAARA';
      cmd += ' OBJ((' + Qual(objLib:objNme) + ' *DTAARA)) ' + DTAARA_ENTRIES;
    Other;
      cmd += ' OBJ((' + Qual(objLib:objNme) + ' *DTAQ)) ' + DTAQ_ENTRIES;
  EndSl;
  cmd += ' FROMTIME(''' + %char(frmDte:*jobrun0) + ''' ''' + frmTim + ''')';
  cmd += ' TOTIME(''' + %char(toDte:*jobrun0) + ''' ''' + toTim + ''')';
  cmd += ' OUTPUT(*OUTFILE) OUTFILFMT(*TYPE5) OUTFILE(' + RAW + ')';
  cmd += ' ENTDTALEN(' + %char(imgLen) + ') NULLINDLEN(' + %char(colCnt) + ')';

  // DSPJRN ends with an error if there are no entries, export an empty file in that case
  Monitor;
    #$CMD(cmd:2);
  On-Error;
    If not NoEntries();
      errMsg = 'Journal ' + Qual(jrnLib:jrnNme) + ' could not be read. See the job log.';
      Return;
    EndIf;
  EndMon;

  If not #$ISFILE('EXPJRNW1':'QTEMP');
    Exec SQL Create Table QTEMP.EXPJRNW1 as (Select * from QSYS.QADSPJR5) with no data;
  EndIf;

End-Proc;


// Returns *on if the last DSPJRN ended because there are no entries
Dcl-Proc NoEntries;
  Dcl-Pi *n Ind End-Pi;
  Dcl-S msgId char(7);

  Exec SQL
    Select message_id into :msgId
      from Table(QSYS2.JOBLOG_INFO('*')) as j
      where message_type = 'ESCAPE'
      order by ordinal_position desc
      fetch first row only;
  Return msgId in %list('CPF7062':'CPF7057');

End-Proc;


// Reformat the raw entries to the header columns followed by the record image
Dcl-Proc BuildWork;
  Dcl-S minCnt int(10);

  RunSql('Create Table ' + WORK + ' (+
    JOENTL numeric(5,0) not null, +
    JOSEQN decimal(20,0) not null, +
    JOCODE char(1) not null, +
    JOENTT char(2) not null, +
    JODATE char(6) not null, +
    JOTIME numeric(6,0) not null, +
    JOJOB char(10) not null, +
    JOUSER char(10) not null, +
    JONBR numeric(6,0) not null, +
    JOPGM char(10) not null, +
    JOOBJ char(10) not null, +
    JOLIB char(10) not null, +
    JOMBR char(10) not null, +
    JOCTRR decimal(20,0) not null, +
    JOFLAG char(1) not null, +
    JOCCID decimal(20,0) not null, +
    JOINCDAT char(1) not null, +
    JOMINESD char(1) not null, +
    JOTSTP timestamp not null, +
    JOUSPF char(10) not null, +
    JOPGMLIB char(10) not null, +
    JORADR char(46) not null, +
    JORCV char(10) not null, +
    JOESD char(' + %char(imgLen) + ')' + ImageType() + ' not null, +
    JONVI char(' + %char(colCnt) + ') not null)');
  RunSql('Label on Column ' + WORK + ' (+
    JOENTL text is ''Length of entry'', +
    JOSEQN text is ''Sequence number'', +
    JOCODE text is ''Journal code'', +
    JOENTT text is ''Entry type'', +
    JODATE text is ''Date of entry: job date format'', +
    JOTIME text is ''Time of entry: hour/minute/second'', +
    JOJOB text is ''Name of job'', +
    JOUSER text is ''Name of user'', +
    JONBR text is ''Number of job'', +
    JOPGM text is ''Name of program'', +
    JOOBJ text is ''Name of object'', +
    JOLIB text is ''Object library'', +
    JOMBR text is ''Name of member'', +
    JOCTRR text is ''Count or relative record number changed'', +
    JOFLAG text is ''Flag: 1 or 0'', +
    JOCCID text is ''Commit cycle identifier'', +
    JOINCDAT text is ''Incomplete data: 1 or 0'', +
    JOMINESD text is ''Minimized entry data: 0, 1 or 2'', +
    JOTSTP text is ''Timestamp of entry'', +
    JOUSPF text is ''User profile the job was running under'', +
    JOPGMLIB text is ''Program library'', +
    JORADR text is ''Remote address'', +
    JORCV text is ''Journal receiver'', +
    JOESD text is ''Entry data'')');
  If errMsg <> '';
    Return;
  EndIf;

  RunSql('Insert into ' + WORK + ' +
    Select JOENTL, dec(JOSEQN,20,0), JOCODE, JOENTT, varchar_format(JOTSTP,''' + JobDatFmt() + '''), +
           int(varchar_format(JOTSTP,''HH24MISS'')), JOJOB, JOUSER, JONBR, JOPGM, JOOBJ, JOLIB, JOMBR, +
           dec(JOCTRR,20,0), JOFLAG, dec(JOCCID,20,0), JOINCDAT, JOMINESD, JOTSTP, JOUSPF, +
           JOPGMLIB, JORADR, JORCV, JOESD, JONVI +
      from ' + RAW + ' as r +
      order by rrn(r)');

  Exec SQL Select count(*) into :entCnt from QTEMP.EXPJRNW2;

  // Shortened entries only hold the parts of the record that changed, they can not be split up
  If objTyp = '*FILE';
    Exec SQL Select count(*) into :minCnt from QTEMP.EXPJRNW2 where JOMINESD <> '0';
    If minCnt > 0;
      errMsg = 'Journal ' + Qual(jrnLib:jrnNme) + ' holds minimized entries for ' + Qual(objLib:objNme) +
               ', which can not be exported.';
      Return;
    EndIf;

    // Give entries without a record the image of another entry, because blanks are not valid in every
    // type of column.  The columns are set to null after the copy.
    Exec SQL Select count(*) into :noImgCnt from QTEMP.EXPJRNW2 where JOENTT in ('CR','DM','DR');
    If noImgCnt > 0 and noImgCnt < entCnt;
      RunSql('Update ' + WORK + ' set JOESD = (Select JOESD from ' + WORK + ' where JOENTT not in ' + NO_IMAGE +
             ' fetch first row only) where JOENTT in ' + NO_IMAGE);
    EndIf;
  EndIf;

End-Proc;


// The record image of a file is raw data, the entry of a data area or data queue is text
Dcl-Proc ImageType;
  Dcl-Pi *n varchar(15) End-Pi;

  If objTyp = '*FILE';
    Return ' for bit data';
  EndIf;
  Return '';

End-Proc;


// Create the output file and copy the entries to it
Dcl-Proc BuildOutput;
  Dcl-S tgtLib char(10);
  Dcl-S tgtNme char(10);

  tgtLib = %subst(target:1:%scan('/':target)-1);
  tgtNme = %subst(target:%scan('/':target)+1);
  tgtSql = Quoted(tgtLib:tgtNme);
  If #$ISFILE(tgtNme:tgtLib);
    Monitor;
      #$CMD('DLTF FILE(' + target + ')':2);
    On-Error;
      errMsg = 'File ' + target + ' could not be replaced. See the job log.';
      Return;
    EndMon;
  EndIf;

  // All the columns can be null, for entries that do not hold a record.  The outer join does that in SQL.
  If objTyp <> '*FILE';
    RunSql('Create Table ' + tgtSql + ' as (Select ' + HEADER + ', JOESD from ' + WORK + ') +
            with no data rcdfmt EXPJRNR');
  ElseIf sqlFile;
    RunSql('Create Table ' + tgtSql + ' as (+
      Select ' + HEADER + ', t.* +
        from ' + WORK + ' as w left join ' + Quoted(tplLib:tplNme) + ' as t on 1 = 0) +
      with no data rcdfmt EXPJRNR');
  Else;
    CreateFromDds();
  EndIf;
  If errMsg <> '';
    Return;
  EndIf;

  #$CMD('CHGOBJD OBJ(' + target + ') OBJTYPE(*FILE) TEXT(''Journal entries for ' +
        Qual(objLib:objNme) + ''')':1);

  // Nothing to split up if none of the entries hold a record
  If entCnt = 0 or noImgCnt = entCnt;
    RunSql('Insert into ' + tgtSql + ' (' + HEADER + ') +
      Select ' + HEADER + ' from ' + WORK + ' as w order by rrn(w)');
    Return;
  EndIf;
  Monitor;
    #$CMD('CPYF FROMFILE(' + WORK + ') TOFILE(' + target + ') MBROPT(*ADD) FMTOPT(*NOCHK)':2);
  On-Error;
    errMsg = 'The journal entries could not be copied to ' + target + '. See the job log.';
  EndMon;

End-Proc;


// Create the output file from DDS that refers to the columns of the template file
Dcl-Proc CreateFromDds;
  Dcl-S colNme char(10);
  Dcl-S dftVal varchar(20);

  Monitor;
    #$CMD('CRTSRCPF FILE(' + DDS + ') RCDLEN(92) MBR(EXPJRNW4)':2);
    #$CMD('DSPFFD FILE(' + Qual(tplLib:tplNme) + ') OUTPUT(*OUTFILE) OUTFILE(' + FIELDS + ')':2);
  On-Error;
    errMsg = 'The columns of ' + Qual(tplLib:tplNme) + ' could not be read. See the job log.';
    Return;
  EndMon;

  // Header columns
  AddDds('R EXPJRNR':'');
  For-Each colNme in %split(HEADER:', ');
    AddDds('  ' + colNme + 'R':'REFFLD(' + %trim(colNme) + ' ' + WORK + ')');
  EndFor;

  // Columns of the template file.  A date with a year of two digits must have a default value.
  Exec SQL Declare tplCols cursor for
    Select whflde, case when whfldt <> 'L' then ''
                        when whfmt in ('*MDY','*DMY') then '01' concat whsep concat '01' concat whsep concat '40'
                        when whfmt = '*YMD' then '40' concat whsep concat '01' concat whsep concat '01'
                        when whfmt = '*JUL' then '40' concat whsep concat '001'
                        else '' end
      from QTEMP.EXPJRNW5
      order by whfobo;
  Exec SQL Open tplCols;
  Exec SQL Fetch next from tplCols into :colNme, :dftVal;
  DoW %subst(sqlState:1:2) < '02' and errMsg = '';
    AddDds('  ' + colNme + 'R':'REFFLD(' + %trim(colNme) + ' +');
    AddDds('':Qual(tplLib:tplNme) + ')');
    AddDds('':'ALWNULL');
    If dftVal <> '';
      AddDds('':'DFT(''' + dftVal + ''')');
    EndIf;
    Exec SQL Fetch next from tplCols into :colNme, :dftVal;
  EndDo;
  Exec SQL Close tplCols;
  If errMsg <> '';
    Return;
  EndIf;

  Monitor;
    #$CMD('CRTPF FILE(' + target + ') SRCFILE(' + DDS + ') SRCMBR(EXPJRNW4) OPTION(*NOLIST *NOSRC) +
           SIZE(*NOMAX) LVLCHK(*NO)':2);
  On-Error;
    errMsg = 'File ' + target + ' could not be created. See the job log.';
  EndMon;

End-Proc;


// Write a line of DDS.  The name starts in position 17 and the keywords in position 45.
Dcl-Proc AddDds;
  Dcl-Pi *n;
    name varchar(28) Const;
    keywords varchar(36) Const;
  End-Pi;
  Dcl-S line char(80);

  line = '     A';
  %subst(line:17) = name;
  %subst(line:45) = keywords;
  Exec SQL Insert into QTEMP.EXPJRNW4 values(0, 0, :line);
  If sqlState <> '00000';
    errMsg = 'Work file ' + DDS + ' could not be written. SQL error ' + sqlState + '.';
  EndIf;

End-Proc;


// Set the columns to null that were null in the entry.  The copy leaves them blank or zero.
Dcl-Proc SetNulls;
  Dcl-S colNme varchar(128);
  Dcl-S colPos int(10);
  Dcl-S setLst varchar(30000);

  If objTyp <> '*FILE' or entCnt = 0 or noImgCnt = entCnt;
    Return;
  EndIf;

  // Entries that do not hold a record, like a member that was cleared
  If noImgCnt > 0;
    Exec SQL
      Select listagg(cast('"' concat system_column_name concat '"=null' as varchar(30000)),',')
             within group (order by ordinal_position) into :setLst
        from QSYS2.SYSCOLUMNS
        where system_table_schema = :tplLib and system_table_name = :tplNme;
    RunSql('Update ' + tgtSql + ' set ' + setLst + ' where JOENTT in ' + NO_IMAGE);
  EndIf;

  // Set the null columns, one column at a time.  The records of both files are in the same order.
  Exec SQL Declare nullCols cursor for
    Select system_column_name, ordinal_position
      from QSYS2.SYSCOLUMNS
      where system_table_schema = :tplLib and system_table_name = :tplNme and is_nullable = 'Y'
        and exists (Select 1 from QTEMP.EXPJRNW2 where substr(JONVI,ordinal_position,1) = '1')
      order by ordinal_position;
  Exec SQL Open nullCols;
  Exec SQL Fetch next from nullCols into :colNme, :colPos;
  DoW %subst(sqlState:1:2) < '02' and errMsg = '';
    RunSql('Update ' + tgtSql + ' as o set "' + colNme + '" = null where rrn(o) in (+
             Select rrn(w) from ' + WORK + ' as w where substr(w.JONVI,' + %char(colPos) + ',1) = ''1'')');
    Exec SQL Fetch next from nullCols into :colNme, :colPos;
  EndDo;
  Exec SQL Close nullCols;

End-Proc;


// Add the new entries to an output file that is already there
Dcl-Proc AddToOutput;

  Monitor;
    #$CMD('CPYF FROMFILE(' + ADDED + ') TOFILE(' + Qual(outLib:outNme) + ') MBROPT(*ADD) FMTOPT(*NONE)':2);
  On-Error;
    errMsg = 'The entries could not be added to ' + Qual(outLib:outNme) + ', its layout is different. +
              Use another file, or MBROPT(*REPLACE).';
  EndMon;

End-Proc;


// Run an SQL statement
Dcl-Proc RunSql;
  Dcl-Pi *n;
    stm varchar(32000) Const;
  End-Pi;
  Dcl-S sqlStm varchar(32000);

  If errMsg <> '';
    Return;
  EndIf;
  sqlStm = stm;
  Exec SQL Execute Immediate :sqlStm;
  If %subst(sqlState:1:2) > '02';
    errMsg = 'SQL error ' + sqlState + ': ' + #$SQLMessage(sqlCode:sqlErrMc);
  EndIf;

End-Proc;


// Delete the work files
Dcl-Proc CleanUp;

  Exec SQL Drop Table if exists QTEMP.EXPJRNW1;
  Exec SQL Drop Table if exists QTEMP.EXPJRNW2;
  Exec SQL Drop Table if exists QTEMP.EXPJRNW3;
  Exec SQL Drop Table if exists QTEMP.EXPJRNW4;
  Exec SQL Drop Table if exists QTEMP.EXPJRNW5;

End-Proc;


// Returns library/name for a command
Dcl-Proc Qual;
  Dcl-Pi *n varchar(21);
    lib char(10) Const;
    name char(10) Const;
  End-Pi;

  Return %trim(lib) + '/' + %trim(name);

End-Proc;


// Returns library.name for an SQL statement
Dcl-Proc Quoted;
  Dcl-Pi *n varchar(25);
    lib char(10) Const;
    name char(10) Const;
  End-Pi;

  Return '"' + %trim(lib) + '"."' + %trim(name) + '"';

End-Proc;
