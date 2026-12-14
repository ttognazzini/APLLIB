**free
// SNDEMLCR - SNDEML: procedures shared by SNDEMLB1, SNDEMLB2 and the back
//            ends.  /COPY member, copied at the end of each program,
//            after its own procedures.  Prototypes are in SNDEMLCP.
//
// 2026-12-10  New.  Ticket 4403.
// 2026-12-11  SndEmlRun: the job log text is cast to CCSID 37.  In a job with CCSID 65535
//             (a green screen) it could not be read (SQL0332), so the caller got SQL's
//             "Trigger program or external routine detected an error" instead of the real
//             message.  Ticket 4403.

dcl-proc SndEmlRun;
  dcl-pi *n varchar(512);
    command varchar(32702) const;
  end-pi;

  dcl-s cmd varchar(32702);
  dcl-s before int(10);
  dcl-s problem varchar(512);

  cmd = command;
  // Only messages that arrive after this point belong to this command
  exec sql
    select coalesce(max(ORDINAL_POSITION), 0) into :before
      from table(QSYS2.JOBLOG_INFO('*'));
  exec sql call QSYS2.QCMDEXC(:cmd);
  if sqlcode >= 0;
    return '';
  endif;
  exec sql get diagnostics condition 1 :problem = MESSAGE_TEXT;
  exec sql
    select cast(MESSAGE_ID concat ': ' concat trim(MESSAGE_TEXT) as varchar(512) ccsid 37) into :problem
      from table(QSYS2.JOBLOG_INFO('*'))
     where MESSAGE_TYPE = 'ESCAPE' and MESSAGE_ID not like 'SQL%'
       and ORDINAL_POSITION > :before
     order by ORDINAL_POSITION
     fetch first row only;
  if problem = '';
    problem = 'the command ended in error';
  endif;
  // A program's own CPF9898 text says it all; the id is noise
  if %subst(problem + '         ' : 1 : 9) = 'CPF9898: ';
    problem = %subst(problem : 10);
  endif;
  return problem;
end-proc;

dcl-proc SndEmlQuoted;
  dcl-pi *n varchar(12000);
    text varchar(5000) const;
  end-pi;

  return '''' + %scanrpl('''' : '''''' : text) + '''';
end-proc;

dcl-proc SndEmlExists;
  dcl-pi *n ind;
    object varchar(21) const;
    type varchar(10) const;
  end-pi;

  dcl-s slash int(10);

  slash = %scan('/' : object);
  if slash < 2;
    return *off;
  endif;
  return SndEmlRun('CHKOBJ OBJ(' + object + ') OBJTYPE(' + type + ')') = '';
end-proc;
