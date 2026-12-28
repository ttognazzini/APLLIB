**free
// ENDOLKB1 - End the jobs that hold a lock on an object.
//             The program behind command APLLIB/ENDOBJLCK.
//
// Reads the locks from QSYS2.OBJECT_LOCK_INFO (held and waiting, and for
// a file its member locks too), then for each job:
//   - never ends the job that runs the command;
//   - never ends system, subsystem monitor or SCPF jobs;
//   - ends only the job types in JOBTYPE (default *INTER);
//   - spares a job whose user is a member of a group in EXCLGRP, as
//     primary or supplemental group (QUSRJOBI JOBI0600);
//   - ends it with QSYS/ENDJOB OPTION(*IMMED), or with PREVIEW(*YES)
//     only says it would.
// One message per job ended, spared by group or not ended goes to the
// caller's job log (CPF9897).  It ends with completion message CPF9897
// giving the counts, or with escape message CPF9898 when a job could not
// be ended (for example CPF1344, not authorized), so a CL program can
// MONMSG it.  A job that ended by itself meanwhile is not an error.
//
// No adopted authority: USRPRF(*USER).  Ending another user's job needs
// *JOBCTL, from the user or adopted from the calling program.
//
// Runs without APLLIB in the library list when called as
// APLLIB/ENDOBJLCK: the command names APLLIB/ENDOLKB1 and APLLIB/ENDOLKP1,
// and every system program, SQL service and the message file are named
// with their library.  Keep it that way: nothing found through the
// library list.

ctl-opt main(Main) dftactgrp(*no) actgrp(*new)
        option(*srcstmt : *nodebugio);

exec sql set option commit = *none, naming = *sys, usrprf = *user,
                    dynusrprf = *user, closqlcsr = *endmod;

dcl-c MAX_JOBS 5000;

// API error code, format ERRC0100.
dcl-ds ApiError qualified;
  bytesProvided int(10) inz(%size(ApiError));
  bytesAvailable int(10) inz(0);
  messageId char(7);
  reserved char(1);
  messageData char(512);
end-ds;

dcl-pr RetrieveObjectDesc extpgm('QSYS/QUSROBJD');
  receiver char(90) options(*varsize);
  receiverLength int(10) const;
  format char(8) const;
  qualifiedObject char(20) const;
  objectType char(10) const;
  error likeds(ApiError);
end-pr;

dcl-pr RetrieveJobInfo extpgm('QSYS/QUSRJOBI');
  receiver char(400) options(*varsize);
  receiverLength int(10) const;
  format char(8) const;
  qualifiedJob char(26) const;
  internalJobId char(16) const;
  error likeds(ApiError);
end-pr;

dcl-pr RunCommand extpgm('QSYS/QCMDEXC');
  command char(300) const;
  commandLength packed(15 : 5) const;
end-pr;

dcl-pr SendProgramMessage extpgm('QSYS/QMHSNDPM');
  messageId char(7) const;
  messageFile char(20) const;
  messageData char(512) const;
  messageDataLength int(10) const;
  messageType char(10) const;
  callStackEntry char(10) const;
  callStackCounter int(10) const;
  messageKey char(4);
  error likeds(ApiError);
end-pr;

// QUSROBJD format OBJD0100 (the part used here).
dcl-ds Objd0100 qualified template;
  bytesReturned int(10);
  bytesAvailable int(10);
  objectName char(10);
  libraryName char(10);
  objectType char(10);
  returnLibrary char(10);
  filler char(42);
end-ds;

// QUSRJOBI format JOBI0600 (the part used here).
dcl-ds Jobi0600 qualified template;
  bytesReturned int(10);
  bytesAvailable int(10);
  jobName char(10);
  userName char(10);
  jobNumber char(6);
  internalJobId char(16);
  jobStatus char(10);
  jobType char(1);
  jobSubtype char(1);
  filler1 char(74);
  groupProfile char(10);
  supplementalGroup char(10) dim(15);
  filler2 char(104);
end-ds;

// A list parameter: number of entries, then the entries.
dcl-ds NameList qualified template;
  count int(5);
  entry char(10) dim(10);
end-ds;

dcl-ds Psds psds qualified;
  messageId char(7) pos(40);
  jobName char(10) pos(244);
  userName char(10) pos(254);
  jobNumber char(6) pos(264);
end-ds;

// The jobs found, read in full before any job is ended.
dcl-ds JobList qualified dim(MAX_JOBS);
  jobName char(10);
  userName char(10);
  jobNumber char(6);
  locks varchar(200);
end-ds;

dcl-proc Main;
  dcl-pi *n extpgm('ENDOLKB1');
    qualifiedObject char(20);
    objectType char(7);
    jobTypes likeds(NameList);
    excludeGroups likeds(NameList);
    logLimit int(10);
    preview char(4);
  end-pi;

  dcl-ds object likeds(Objd0100) inz;
  dcl-ds job likeds(Jobi0600) inz;
  dcl-s library char(10);
  dcl-s objectText varchar(40);
  dcl-s jobText varchar(40);
  dcl-s kind varchar(10);
  dcl-s group char(10);
  dcl-s command varchar(300);
  dcl-s nFound int(10);
  dcl-s i int(10);
  dcl-s ended int(10);
  dcl-s spared int(10);
  dcl-s otherType int(10);
  dcl-s gone int(10);
  dcl-s failed int(10);
  dcl-s wQualified varchar(28);
  dcl-s slash1 int(10);
  dcl-s slash2 int(10);
  dcl-s wLocks varchar(200);
  dcl-s wLib char(10);
  dcl-s wObj char(10);
  dcl-s wType char(7);

  // Which object: a library is always QSYS/name.
  library = %subst(qualifiedObject : 11 : 10);
  if objectType = '*LIB' and (library = '*LIBL' or library = '*CURLIB');
    library = 'QSYS';
  endif;
  RetrieveObjectDesc(object : %size(object) : 'OBJD0100' :
                     %subst(qualifiedObject : 1 : 10) + library :
                     objectType : ApiError);
  if ApiError.bytesAvailable > 0;
    ResendError();
    return;
  endif;
  wLib = object.returnLibrary;
  wObj = object.objectName;
  wType = objectType;
  objectText = %trim(wLib) + '/' + %trim(wObj) + ' ' + %trim(wType);

  // Every job with a lock on it, held or waiting, one row per job.
  // Only JOB_NAME (number/user/name): WINCH400's level of the view has no
  // JOB_USER or JOB_NUMBER columns.
  exec sql declare Locks cursor for
    select job_name,
           listagg(lock_text, ', ') within group (order by lock_text)
      from (select distinct job_name,
                   trim(lock_state) concat
                     case when lock_status = 'HELD' then ''
                          else ' ' concat lower(trim(lock_status)) end
                     as lock_text
              from qsys2.object_lock_info
             where system_object_schema = :wLib
               and system_object_name = :wObj
               and object_type = :wType
               and job_name is not null) l
     group by job_name
     order by job_name;
  exec sql open Locks;
  if sqlcode < 0;
    SendMessage('CPF9898' : 'ENDOBJLCK could not read the locks on ' +
                objectText + ' (SQL code ' + %char(sqlcode) + ').' :
                '*ESCAPE');
    return;
  endif;
  dow nFound < MAX_JOBS;
    exec sql fetch Locks into :wQualified, :wLocks;
    if sqlcode <> 0;
      leave;
    endif;
    slash1 = %scan('/' : wQualified);
    slash2 = 0;
    if slash1 > 0;
      slash2 = %scan('/' : wQualified : slash1 + 1);
    endif;
    if slash1 <> 7 or slash2 = 0;
      iter;                    // not number/user/name: not a job
    endif;
    nFound += 1;
    JobList(nFound).jobNumber = %subst(wQualified : 1 : 6);
    JobList(nFound).userName = %subst(wQualified : 8 : slash2 - 8);
    JobList(nFound).jobName = %subst(wQualified : slash2 + 1);
    JobList(nFound).locks = wLocks;
  enddo;
  exec sql close Locks;

  for i = 1 to nFound;
    jobText = JobList(i).jobNumber + '/' + %trim(JobList(i).userName) + '/' +
              %trim(JobList(i).jobName);

    // Never the job that runs the command.
    if JobList(i).jobName = Psds.jobName and
       JobList(i).userName = Psds.userName and
       JobList(i).jobNumber = Psds.jobNumber;
      otherType += 1;
      iter;
    endif;

    RetrieveJobInfo(job : %size(job) : 'JOBI0600' :
                    JobList(i).jobName + JobList(i).userName + JobList(i).jobNumber :
                    '' : ApiError);
    if ApiError.bytesAvailable > 0;
      gone += 1;               // ended by itself since the locks were read
      iter;
    endif;

    kind = JobKind(job.jobType : job.jobSubtype);
    if kind = '' or not Wanted(kind : jobTypes);
      otherType += 1;          // system job, or a type not asked for
      iter;
    endif;

    group = ExcludedGroup(job : excludeGroups);
    if group <> '';
      spared += 1;
      SendMessage('CPF9897' : 'ENDOBJLCK did not end job ' + jobText +
                  ' (' + kind + '): its user is in group ' + %trim(group) +
                  '. It holds ' + JobList(i).locks + ' on ' + objectText +
                  '.' : '*INFO');
      iter;
    endif;

    if preview = '*YES';
      ended += 1;
      SendMessage('CPF9897' : 'ENDOBJLCK would end job ' + jobText +
                  ' (' + kind + '), which holds ' + JobList(i).locks + ' on ' +
                  objectText + '.' : '*INFO');
      iter;
    endif;

    command = 'QSYS/ENDJOB JOB(' + jobText + ') OPTION(*IMMED)';
    if logLimit = -2;
      command += ' LOGLMT(*NOMAX)';
    elseif logLimit >= 0;
      command += ' LOGLMT(' + %char(logLimit) + ')';
    endif;
    monitor;
      RunCommand(command : %len(command));
      ended += 1;
      SendMessage('CPF9897' : 'ENDOBJLCK ended job ' + jobText + ' (' +
                  kind + '), which held ' + JobList(i).locks + ' on ' +
                  objectText + '.' : '*INFO');
    on-error;
      if Psds.messageId = 'CPF1321' or Psds.messageId = 'CPF1362';
        gone += 1;             // job not found / already completed
      else;
        failed += 1;
        SendMessage('CPF9897' : 'ENDOBJLCK could not end job ' + jobText +
                    ' (' + kind + '): ' + Psds.messageId + '. It holds ' +
                    JobList(i).locks + ' on ' + objectText + '.' : '*DIAG');
      endif;
    endmon;
  endfor;

  if failed > 0;
    SendMessage('CPF9898' : 'ENDOBJLCK could not end ' + %char(failed) +
                ' of the jobs holding a lock on ' + objectText +
                '. See the messages before this one.' : '*ESCAPE');
    return;
  endif;
  if nFound = MAX_JOBS;
    SendMessage('CPF9897' : 'ENDOBJLCK read only the first ' +
                %char(MAX_JOBS) + ' jobs; run it again.' : '*INFO');
  endif;
  if preview = '*YES';
    SendMessage('CPF9897' : 'ENDOBJLCK ' + objectText + ' (preview): ' +
                %char(ended) + ' jobs would end, ' + %char(spared) +
                ' spared by group, ' + %char(otherType) +
                ' of other types left, ' + %char(gone) + ' already gone.' :
                '*COMP');
  else;
    SendMessage('CPF9897' : 'ENDOBJLCK ' + objectText + ': ' +
                %char(ended) + ' jobs ended, ' + %char(spared) +
                ' spared by group, ' + %char(otherType) +
                ' of other types left, ' + %char(gone) + ' already gone.' :
                '*COMP');
  endif;
end-proc;

// The JOBTYPE value for a job, or '' for a job that is never ended
// (system, subsystem monitor, SCPF).
dcl-proc JobKind;
  dcl-pi *n varchar(10);
    jobType char(1) const;
    jobSubtype char(1) const;
  end-pi;

  select;
    when jobType = 'I';
      return '*INTER';
    when jobType = 'B' and jobSubtype = 'J';
      return '*PRESTART';
    when jobType = 'B';
      return '*BATCH';
    when jobType = 'A';
      return '*AUTOSTART';
    when jobType = 'W' or jobType = 'R';
      return '*WRITER';
  endsl;
  return '';
end-proc;

dcl-proc Wanted;
  dcl-pi *n ind;
    kind varchar(10) const;
    jobTypes likeds(NameList);
  end-pi;
  dcl-s i int(10);

  for i = 1 to jobTypes.count;
    if jobTypes.entry(i) = '*ALL' or jobTypes.entry(i) = kind;
      return *on;
    endif;
  endfor;
  return *off;
end-proc;

// The first EXCLGRP group the job's user belongs to, or ''.
dcl-proc ExcludedGroup;
  dcl-pi *n char(10);
    job likeds(Jobi0600);
    excludeGroups likeds(NameList);
  end-pi;
  dcl-s i int(10);
  dcl-s s int(10);

  for i = 1 to excludeGroups.count;
    if excludeGroups.entry(i) = '*NONE' or excludeGroups.entry(i) = '';
      iter;
    endif;
    if job.groupProfile = excludeGroups.entry(i);
      return excludeGroups.entry(i);
    endif;
    for s = 1 to %elem(job.supplementalGroup);
      if job.supplementalGroup(s) = excludeGroups.entry(i);
        return excludeGroups.entry(i);
      endif;
    endfor;
  endfor;
  return '';
end-proc;

dcl-proc SendMessage;
  dcl-pi *n;
    messageId char(7) const;
    text varchar(512) const;
    messageType char(10) const;
  end-pi;
  dcl-s key char(4);
  dcl-ds sendError likeds(ApiError) inz(*likeds);

  SendProgramMessage(messageId : 'QCPFMSG   QSYS' : text : %len(text) :
                     messageType : '*PGMBDY' : 1 : key : sendError);
end-proc;

// Send the API's error (e.g. CPF9801) to the caller as an escape message.
dcl-proc ResendError;
  dcl-s dataLength int(10);
  dcl-s key char(4);
  dcl-ds sendError likeds(ApiError) inz(*likeds);

  dataLength = ApiError.bytesAvailable - 16;
  if dataLength < 0;
    dataLength = 0;
  endif;
  if dataLength > %size(ApiError.messageData);
    dataLength = %size(ApiError.messageData);
  endif;
  SendProgramMessage(ApiError.messageId : 'QCPFMSG   QSYS' :
                     ApiError.messageData : dataLength : '*ESCAPE' :
                     '*PGMBDY' : 1 : key : sendError);
end-proc;
