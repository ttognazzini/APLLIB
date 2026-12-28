**FREE
Ctl-Opt debug option(*srcstmt:*nodebugio:*nounref) DftActGrp(*No) ActGrp(*Caller) BndDir('APLLIB/APLLIB') Main(Main);

// Remote Output Queues - Navigator
// Runs one option from the list on an output queue and its writer, with the user's own authority:
//   5=View              WRKOUTQD, the queue's description
//   6=Work With Outq    WRKOUTQ
//   7=Work With Writer  WRKWTR
//   9=Start Writer      STRRMTWTR, prompted
//  10=Hold Writer       HLDWTR, prompted
//  12=End Writer        ENDWTR, prompted
//  14=Release Writer    RLSWTR, prompted
// The writer is read again here, so the command acts on the writer the queue has now. The command's last
// completion or error message comes back to the list to show; leaving a prompt with F3 or F12 shows nothing.

/Copy APLLIB/QSRC,BASFNCV1PR   // Prototypes for all #$ procedures
/Copy APLLIB/QSRC,APLSRVV1PR   // prototypes for $ procedures used for template programs

Dcl-Pr QCMDEXC ExtPgm('QSYS/QCMDEXC');
  command Char(512) Const;
  length Packed(15:5) Const;
End-Pr;

Dcl-S otqLib like(APLDCT.OtqLib);
Dcl-S otqNme like(APLDCT.OtqNme);
Dcl-S wtrNme Char(10);

Exec SQL Set Option Commit = *none, UsrPrf = *owner, datfmt = *ISO, DynUsrPrf = *owner, CloSQLCsr = *endactgrp;

// Main program entry procedure
Dcl-Proc Main;
  Dcl-Pi *n ExtPgm('RMTOTQB0');
    pmrKey Char(20) Const;
    pmrOption Like(APLDCT.Option) Const;
    pmrKeyPressed Like(keyPressed);
    pmrMessage Varchar(256);
  End-Pi;
  Dcl-S command Varchar(512);
  Dcl-S queue Varchar(21);

  pmrMessage = '';
  otqLib = %subst(pmrKey:1:10);
  otqNme = %subst(pmrKey:11:10);
  queue = %trim(otqLib) + '/' + %trim(otqNme);

  // the writer the queue has now
  Clear wtrNme;
  Exec SQL
    Select coalesce(substr(Writer_Job_Name, locate_in_string(Writer_Job_Name, '/', -1) + 1), '')
      Into :wtrNme
      From QSYS2.Output_Queue_Info
      Where (Output_Queue_Library_Name, Output_Queue_Name) = (:otqLib, :otqNme);
  If sqlState >= '02';
    pmrMessage = 'Output queue ' + queue + ' was not found.';
    Return;
  EndIf;

  Select;
    When pmrOption = '5';
      command = 'QSYS/WRKOUTQD OUTQ(' + queue + ')';
    When pmrOption = '6';
      command = 'QSYS/WRKOUTQ OUTQ(' + queue + ')';
    When pmrOption = '9';
      command = '?QSYS/STRRMTWTR OUTQ(' + queue + ')';
    When wtrNme = '';
      pmrMessage = 'The writer for ' + queue + ' is not started.';
      Return;
    When pmrOption = '7';
      command = 'QSYS/WRKWTR WTR(' + %trim(wtrNme) + ')';
    When pmrOption = '10';
      command = '?QSYS/HLDWTR WTR(' + %trim(wtrNme) + ')';
    When pmrOption = '12';
      command = '?QSYS/ENDWTR WTR(' + %trim(wtrNme) + ')';
    When pmrOption = '14';
      command = '?QSYS/RLSWTR WTR(' + %trim(wtrNme) + ')';
    Other;
      pmrMessage = 'Option ' + %trim(pmrOption) + ' is not valid.';
      Return;
  EndSl;

  pmrMessage = RunCommand(command);

  // a work-with screen left with F3 leaves the list too
  If pmrKeyPressed <> 'F3';
    pmrKeyPressed = '';
  EndIf;

End-Proc;


// Run a command and return the last message it sent: its completion message, or the error it failed with.
// A prompt left with F3 or F12 (CPF6801) returns nothing.
Dcl-Proc RunCommand;
  Dcl-Pi *n Varchar(256);
    command Varchar(512) Const;
  End-Pi;
  Dcl-S before Int(10);
  Dcl-S failed Ind;
  Dcl-S msgId Char(7);
  Dcl-S text Varchar(256);

  // the job log's last message before the command, so only the command's own messages are read back
  Exec SQL
    Select coalesce(max(Ordinal_Position), 0) Into :before From Table(QSYS2.Joblog_Info('*')) j;

  Monitor;
    QCMDEXC(command:%len(command));
  On-Error;
    failed = *on;
    msgId = psdsExcTyp + psdsExcNbr;
  EndMon;

  If failed and msgId = 'CPF6801';
    Return '';
  EndIf;

  Exec SQL
    Select cast(Message_Text as varchar(256))
      Into :text
      From Table(QSYS2.Joblog_Info('*')) j
      Where Ordinal_Position > :before
        and Message_Type in ('COMPLETION', 'ESCAPE', 'DIAGNOSTIC')
        and coalesce(Message_Id, '') not in ('CPF6801', 'CPF9999')
      Order By Ordinal_Position Desc
      Fetch First Row Only;
  If sqlState >= '02';
    text = '';
    If failed;
      text = 'The command ended in error (' + msgId + '); see the job log.';
    EndIf;
  EndIf;

  Return text;

End-Proc;
