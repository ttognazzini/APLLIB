**free
// RTVLSPB1 - Retrieve the last spooled file created by this job.
//             The program behind command APLLIB/RTVLSTSPLF.
//
// Calls IBM's QSPRILSP API (Retrieve Identity of Last Spooled File
// Created), which returns the spooled file this job or thread created
// last.  It does not look for the highest spooled file number: that is
// not reliable on current IBM i releases.  QSPRILSP returns the job that
// OWNS the file, so a file printed with SPLFOWN(*CURUSRPRF) from a server
// job comes back as the user's QPRTJOB.  Use JOB, USER and JOBNBR from
// this command for CHGSPLFA or DUPSPLF, never the current job's own name.
//
// Returns: JOB, USER, JOBNBR (char 10/10/6), SPLFNBR (char 6, zero
// padded, e.g. 000012), FILE (char 10).  Every return value is optional.
//
// When the job has created no spooled file yet, QSPRILSP's CPF333A is
// sent as an escape message and the return values are left unchanged.
// Any other API error is sent the same way.  In a CL program
// MONMSG MSGID(CPF333A), or CPF0000.
//
// Replaces TAATOOL/RTVLSTSPLF (TAA Productivity Tools), which called
// QSPRILSP too.  The keywords the callers use are the same.
//
// Runs without APLLIB in the library list when called as
// APLLIB/RTVLSTSPLF: the command names APLLIB/RTVLSPB1 and APLLIB/RTVLSPP1,
// and every system program and the message file are named with QSYS/.
// Keep it that way: nothing found through the library list.
//
// 2026-12-18  First version.  Ticket 4477.

ctl-opt main(Main) dftactgrp(*no) actgrp(*new)
        option(*srcstmt : *nodebugio);

// API error code, format ERRC0100.
dcl-ds ApiError qualified;
  bytesProvided int(10) inz(%size(ApiError));
  bytesAvailable int(10) inz(0);
  messageId char(7);
  reserved char(1);
  messageData char(512);
end-ds;

dcl-pr RetrieveLastSpooledFile extpgm('QSYS/QSPRILSP');
  receiver likeds(Sprl0100);
  receiverLength int(10) const;
  formatName char(8) const;
  error likeds(ApiError);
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

// QSPRILSP format SPRL0100.
dcl-ds Sprl0100 qualified template;
  bytesReturned int(10);
  bytesAvailable int(10);
  spooledFileName char(10);
  jobName char(10);
  userName char(10);
  jobNumber char(6);
  spooledFileNumber int(10);
  jobSystemName char(8);
  createDate char(7);
  reserved char(1);
  createTime char(6);
end-ds;

dcl-proc Main;
  dcl-pi *n extpgm('RTVLSPB1');
    job char(10) options(*omit);
    user char(10) options(*omit);
    jobNumber char(6) options(*omit);
    spooledFileNumber char(6) options(*omit);
    spooledFile char(10) options(*omit);
  end-pi;

  dcl-ds last likeds(Sprl0100) inz;

  RetrieveLastSpooledFile(last : %size(last) : 'SPRL0100' : ApiError);
  if ApiError.bytesAvailable > 0;
    ResendError();
    return;
  endif;

  if %addr(job) <> *null;
    job = last.jobName;
  endif;
  if %addr(user) <> *null;
    user = last.userName;
  endif;
  if %addr(jobNumber) <> *null;
    jobNumber = last.jobNumber;
  endif;
  if %addr(spooledFileNumber) <> *null;
    spooledFileNumber = %editc(%dec(last.spooledFileNumber : 6 : 0) : 'X');
  endif;
  if %addr(spooledFile) <> *null;
    spooledFile = last.spooledFileName;
  endif;
end-proc;

// Send the API's error (e.g. CPF333A) to the caller as an escape message.
dcl-proc ResendError;
  dcl-s messageId char(7);
  dcl-s dataLength int(10);
  dcl-s key char(4);
  dcl-ds sendError likeds(ApiError) inz(*likeds);

  messageId = ApiError.messageId;
  dataLength = ApiError.bytesAvailable - 16;
  if dataLength < 0;
    dataLength = 0;
  endif;
  if dataLength > %size(ApiError.messageData);
    dataLength = %size(ApiError.messageData);
  endif;
  SendProgramMessage(messageId : 'QCPFMSG   QSYS' : ApiError.messageData :
                     dataLength : '*ESCAPE' : '*PGMBDY' : 1 :
                     key : sendError);
end-proc;
