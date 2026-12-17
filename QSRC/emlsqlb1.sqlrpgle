**free
Ctl-Opt Option(*SrcStmt:*nounref) DftActGrp(*No) BndDir('APLLIB/APLLIB') actgrp(*new) Main(Main);

// Email the results of an sql table as an excel file

// Uses command EMLSQL, also called from the SQL command which should be used going forward
//
// 2026-12-11  Send with command SNDEML instead of RJS SMTPSEND, so the email goes
//             out through the service set up for SNDEML (SNDEMLCFG).  EMAIL(*CURRENT)
//             now sends to the job user (SNDEML looks the address up).  The file is
//             made in a private folder of this job's under /tmp/emlsql (it was
//             /ACOM/EMAIL/TMP), which is removed after the send.  RPTDSTID is gone:
//             distribution lists are Microsoft 365 lists, sent to like any address.
//             Ticket 4403.
// 2026-12-17  Runs without APLLIB on the library list: EMLSQLB2, EMLSQLB3 and SNDEML are
//             called from this program's own library.

Dcl-Ds emailDs Template Qualified;
  Count int(5);
  email Char(50) dim(50);
End-Ds;

Dcl-S cmd Varchar(32702);
Dcl-S i int(5);
Dcl-S file Char(128);
Dcl-S zipName Char(128);
Dcl-S workDir Varchar(64);
Dcl-S email Char(50);
Dcl-S bodyFile Varchar(128);
Dcl-S html Ind;
Dcl-S subjectOut Varchar(128);

/Copy QSRC,BASFNCV1PR // prototypes for all #$ procedures
/Copy QSRC,SQLCMDV1PR // Protypes and definitions for the SQL command

// BuildPCFile and BuildJson in SQLCMDV1PR call EMLSQLB2/EMLSQLB3 through the library list;
// these call them from this program's own library
Dcl-S pcFileProgram Char(21);
Dcl-S jsonProgram Char(21);
Dcl-Pr BuildPCFileOwn ExtPgm(pcFileProgram);
  SQLCmd Char(5000);
  file Char(128);
  fileType Char(5);
  empty Char(4);
  useText Char(4);
  sheet Char(32);
  title1 Char(80);
  title2 Char(80);
  title3 Char(80);
  title4 Char(80);
  title5 Char(80);
  queries likeDs(queries) dim(300);
End-Pr;
Dcl-Pr BuildJsonOwn ExtPgm(jsonProgram);
  SQLCmd Char(5000);
  file Char(128);
  empty Char(4);
  readable Char(4);
  useText Char(4);
  title1 Char(80);
  title2 Char(80);
  title3 Char(80);
  title4 Char(80);
  title5 Char(80);
  queries likeDs(queries) dim(300);
End-Pr;

Exec SQL Set Option Commit    = *none,
                    CloSQLCsr = *endactgrp,
                    UsrPrf    = *owner,
                    datfmt    = *ISO,
                    DynUsrPrf = *owner;

Dcl-Proc Main;
  Dcl-Pi *n ExtPgm('EMLSQLB1');
    SQLCmd Char(5000);
    fileName Char(123);
    fileType Char(5);
    readAble Char(4);
    zip Char(4);
    useText Char(4);
    sheet Char(32);
    title1 Char(80);
    title2 Char(80);
    title3 Char(80);
    title4 Char(80);
    title5 Char(80);
    emails LikeDs(emailDs);
    subject Char(128);
    message LikeDs(messDs);
    empty Char(4);
    psObjects LikeDs(objectsDs);
    psQueries likeDs(queriesDs);
  End-Pi;
  Dcl-S tpSheet char(32);
  tpSheet=sheet;


  // The objects parameter is passed with a 5i field followed by an array of 6 bytes for each
  // element, then the data, we have to trim off the first part to get the real data
  Clear objects;
  If psObjects.count>0;
    For i=1 To psObjects.count;
      objects(i)=%subst(%subst(psObjects.data:(psObjects.count*2)+1:9000):(i-1)*140+1:140);
    EndFor;
  EndIf;

  // the queries parameter is passed with a 5i field followed by
  // an array of 6 bytes for each element, then the data
  // we have to trim off the first part to get the real data
  Clear queries;
  If psQueries.count>0;
    For i=1 To psQueries.count;
      queries(psQueries.count-i+1)=%subst(psQueries.data:((i-1)*5432)+1+(psQueries.count*2)+(i*2)
                                          :5432);
    EndFor;
  EndIf;

  // *CURRENT (passed as blanks) is left for SNDEML, which looks up the job user's address

  // Make sure the email address is valid
  For i=1 To emails.count;
    If emails.email(i)>' ' and %trim(#$UPIFY(emails.email(i)))<>'*CURRENT';
      If #$VEML(emails.email(i));
        #$DSPWIN('Error - Invalid email address: ' + %trim(emails.email(i)) );
        Return;
      EndIf;
    EndIf;
  EndFor;

  // Build default file name if one is not passed
  If fileName=' ';
    fileName='TEMP-' +
        %editw(%dec(%char(%date():*ISO0):8:0):'    -  - 0') + '-' +
        %trim(%editw(%dec(%char(%time():*HMS0):6:0):'  -  -  '));
  EndIf;

  // If the file name does have the correct extension, add it
  If fileType='*XML' and #$UPIFY(#$LAST(fileName:4)) <> '.XML';
    fileName=%trim(fileName)+'.xml';
  EndIf;
  If fileType='*CSV' and #$UPIFY(#$LAST(fileName:4)) <> '.CSV';
    fileName=%trim(fileName)+'.csv';
  EndIf;
  If fileType='*XLS' and #$UPIFY(#$LAST(fileName:5)) <> '.XLSX';
    fileName=%trim(fileName)+'.xlsx';
  EndIf;
  If fileType='*JSON' and #$UPIFY(#$LAST(fileName:5)) <> '.JSON';
    fileName=%trim(fileName)+'.json';
  EndIf;

  // The file is made in a private folder of this job's under /tmp/emlsql
  workDir=MakeWorkDir();
  file=workDir + '/' + %trim(fileName);

  // Build file, with EMLSQLB2/EMLSQLB3 from this program's own library
  pcFileProgram=%trim(psdsPgmLib) + '/EMLSQLB2';
  jsonProgram=%trim(psdsPgmLib) + '/EMLSQLB3';
  If fileType='*JSON';
    BuildJsonOwn(SQLCmd:file:empty:readAble:useText:title1:title2:title3:title4:title5:queries);
  Else;
    BuildPCFileOwn(SQLCmd:file:fileType:empty:useText:
                tpSheet:title1:title2:title3:title4:title5:queries);
  EndIf;

  // Zip the file if requested
  If zip='*YES';
    // build full zip file path
    zipName=%trim(fileName);
    file=%trim(file)+'.zip';
    cmd='ZIPFILE FROMFILE('''+%trim(fileName)+''') +
                   TOFILE('''+%trim(zipName)+''') +
                   DIRSTR(''' + workDir + ''')';
    #$CMD(cmd:2);
  EndIf;

  // Make sure the file is there, if empty=*no then the file may not have been created
  If empty='*NO' and access(%trim(file): F_OK) < 0;
    RemoveWorkDir();
    #$SNDMSG('Empty result set, email not sent.');
    Return;
  EndIf;

  // Build the email command.  SNDEML sends it with the email service set up by
  // SNDEMLCFG, and ends with an escape message if it can't.  SNDEML is the one in this
  // program's own library.
  cmd=%trim(psdsPgmLib) + '/SNDEML TOADDR(';

  // Add all passed email addresses, *CURRENT for the job user
  For i=1 To emails.count;
    If emails.email(i)=' ' or %trim(#$UPIFY(emails.email(i)))='*CURRENT';
      cmd+= ' *CURRENT';
    Else;
      cmd+= ' ''' + %trim(#$DBLQ(emails.email(i))) + '''';
    EndIf;
  EndFor;
  cmd+= ')'; // End the emails section

  // The subject; SNDEML needs one, so the file name is used when none is passed
  subjectOut=%trim(subject);
  If subjectOut='' or subjectOut='*NONE';
    subjectOut=%trim(fileName);
  EndIf;
  cmd+= ' SUBJECT(''' + #$DBLQ(subjectOut) + ''')';

  // Add the message if passed
  html=message.type='*TEXTHTML';
  If message.message<>' ' and message.message<>'*NONE';
    cmd+= ' MSG(''' + %trim(#$DBLQ(message.message)) +''')';
  EndIf;

  // Add the sql output, this will always be the first attachment
  cmd+= ' ATTACH((''' + %trim(#$DBLQ(file)) + ''')';
  // Add any passed objects: *TEXTPLAIN/*TEXTHTML/*NOTE is the message body (the
  // first one; any more are attached), *NO is skipped, the rest are attached
  // (the list arrives last entry first, so it is read backwards)
  bodyFile='';
  If psObjects.count>0;
    For i=psObjects.count DownTo 1;
      If objects(i).name=' ' or objects(i).type='*NO';
        Iter;
      EndIf;
      If bodyFile='' and (objects(i).type='*TEXTPLAIN' or objects(i).type='*TEXTHTML' or
                          objects(i).type='*NOTE');
        bodyFile=%trim(objects(i).name);
        html=objects(i).type='*TEXTHTML';
      Else;
        cmd+= ' (''' + %trim(#$DBLQ(objects(i).name)) + ''')';
      EndIf;
    EndFor;
  EndIf;
  cmd+= ')'; // End the attachments section

  If bodyFile<>'';
    cmd+= ' MSGSTMF(''' + #$DBLQ(bodyFile) + ''')';
  EndIf;
  If html;
    cmd+= ' MSGTYPE(*HTML)';
  EndIf;

  // Run the email command, then remove the work folder whether it was sent or not.
  // A failure is shown in a window when interactive, or ends the program with an
  // escape message in batch, as before.
  Monitor;
    #$CMD(cmd:2);
  On-Error;
    RemoveWorkDir();
    If #$INTACT()='I';
      #$DSPWIN(psdsExcDta);
      Return;
    EndIf;
    #$SNDMSG('Email not sent: ' + %trim(psdsExcDta):'*ESCAPE');
  EndMon;
  RemoveWorkDir();

End-Proc;

// A private work folder for this job: /tmp/emlsql/<job number>-<timestamp>.  Anyone may
// make a folder in /tmp/emlsql, but only its owner can see into or remove their own.
Dcl-Proc MakeWorkDir;
  Dcl-Pi *n Varchar(64) End-Pi;
  Dcl-S dir Varchar(64);

  #$CMD('MKDIR DIR(''/tmp/emlsql'') DTAAUT(*RWX) OBJAUT(*NONE)':1);
  #$CMD('CHGATR OBJ(''/tmp/emlsql'') ATR(*RSTDRNMUNL) VALUE(*YES)':1);
  dir='/tmp/emlsql/' + psdsJobNbr + '-' + %char(%timestamp():*iso0);
  #$CMD('MKDIR DIR(''' + dir + ''') DTAAUT(*EXCLUDE) OBJAUT(*NONE)':2);
  Return dir;
End-Proc;

// Remove the work folder and everything in it
Dcl-Proc RemoveWorkDir;
  If workDir<>'';
    #$CMD('RMVDIR DIR(''' + workDir + ''') SUBTREE(*ALL)':1);
    workDir='';
  EndIf;
End-Proc;
