**Free
Ctl-Opt Option(*SrcStmt:*nounref) DftActGrp(*No) actgrp(*Caller) BndDir('APLLIB/APLLIB') Main(Main);

// Remote Output Queues - Report
// The remote output queues the report parameters select, printed (RMTOTQO1) and written to the output file
// (Excel, CSV or XML), then sent where the output options say: printed, emailed, archived.

/Copy APLLIB/QSRC,BASFNCV1PR // prototypes for all #$ procedures
/Copy APLLIB/QSRC,APLSRVV1PR // prototypes for $ procedures used for template programs
/COPY APLLIB/QSRC,OTOSRVV1PR // Output Options DS and prototypes
/Copy APLLIB/QSRC,OUTFLEV1PR // creates output files in the IFS in Excel, csv, or xml format
/COPY QSRC,RMTOTQBRPR // Remote Output Queues - Report Driver

Dcl-F RMTOTQO1 printer usropn OFLIND(overflow) ;
Dcl-S overflow ind;

Dcl-S sqlStm varchar(2000);

// the whole remote system, printer queue and text go to the output file; the printed report cuts them
Dcl-S rmtSysFul varchar(255);
Dcl-S rmtPrtQue varchar(255);
Dcl-S txtFul varchar(50);
Dcl-S wtrTyp varchar(7);

// Default SQL options, rarely do any of these change
Exec SQL Set Option Commit = *none, UsrPrf = *owner, DatFmt = *ISO, DynUsrPrf = *owner, CloSQLCsr = *endmod;


Dcl-Proc Main;
  Dcl-Pi *n ExtPgm('RMTOTQB1');
    pmrRmtOtqBrDs like(rmtOtqBrDs);
    pmrOtoDs char(4096);
  End-Pi;

  rmtOtqBrDs = pmrRmtOtqBrDs;
  otoDs = pmrOtoDs;

  // Override the print file
  OTOOVRC1(otoDs);

  Open RMTOTQO1;

  // Get some report header values
  #date = %dec(%date():*ISO);
  #time = %dec(%time():*HMS);
  prtUser = user;
  pgmNme = psdsPgmNam;
  prtTitle = #$CNTR(rmtOtqBrDs.rptTtl:50);
  environmnt = #$CNTR(#$envNme():50);

  Write #PAGEHDR;
  AddOutfHeaders();

  // build sql statement based on selection and sort criteria. The writer's name is the last part of its job
  // name (number/user/name).
  sqlStm = '+
    Select +
      q.Output_Queue_Library_Name, +
      q.Output_Queue_Name, +
      case q.Output_Queue_Status when ''HELD'' then ''HLD'' when ''RELEASED'' then ''RLS'' +
        else coalesce(q.Output_Queue_Status, '''') end, +
      coalesce(q.Remote_System_Name, ''''), +
      coalesce(q.Remote_Printer_Queue, ''''), +
      coalesce(substr(q.Writer_Job_Name, locate_in_string(q.Writer_Job_Name, ''/'', -1) + 1), ''''), +
      coalesce(q.Writer_Job_Status, ''''), +
      coalesce(q.Writer_Type, ''''), +
      q.Number_Of_Files, +
      coalesce(q.Text_Description, '''') +
    From QSYS2.Output_Queue_Info q +
    Where q.Remote_System_Name is not null';

  // Add selection criteria
  sqlStm += QueueWhere(rmtOtqBrDs.otqNme:rmtOtqBrDs.otqLib);

  // Add order by
  If rmtOtqBrDs.srtCde = 2;
    sqlStm += ' Order by 2, 1';
  ElseIf rmtOtqBrDs.srtCde = 3;
    sqlStm += ' Order by 4, 1, 2';
  ElseIf rmtOtqBrDs.srtCde = 4;
    sqlStm += ' Order by 6, 1, 2';
  Else;
    sqlStm += ' Order by 1, 2';
  EndIf;

  // loop through the entries and print/add each one
  Exec SQL Prepare sqlStm from :sqlStm;
  Exec SQL Declare sqlCrs Cursor For sqlStm;
  Exec SQL Open sqlCrs;
  Exec SQL Fetch Next From sqlCrs
    Into :otqLib, :otqNme, :otqSts, :rmtSysFul, :rmtPrtQue, :wtrNme, :wtrSts, :wtrTyp, :nbrFle, :txtFul;
  DoW sqlState < '02';
    AddDetailRecord();
    Exec SQL Fetch Next From sqlCrs
      Into :otqLib, :otqNme, :otqSts, :rmtSysFul, :rmtPrtQue, :wtrNme, :wtrSts, :wtrTyp, :nbrFle, :txtFul;
  EndDo;
  Exec SQL Close sqlCrs;

  If overflow;
    Write #PAGEHDR;
    overflow = *off;
  EndIf;
  Write #TOT;

  Close RMTOTQO1;
  #$CloseOut();

  // Apply the output options to the spool file
  OTOPRCC1(otoDs);

End-Proc;



// Add a detail line to the report and output file
Dcl-Proc AddDetailRecord;

  // Handle printed overflow
  If overflow;
    Write #PAGEHDR;
    overflow = *off;
  EndIf;

  // Write detail record to printed report
  rmtSys = rmtSysFul;
  txt = txtFul;
  Write #DETAIL;

  // Add detail record to output file
  #$NextRec();
  #$AddChar(otqLib);
  #$AddChar(otqNme);
  #$AddChar(otqSts);
  #$AddChar(rmtSysFul);
  #$AddChar(rmtPrtQue);
  #$AddChar(wtrNme);
  #$AddChar(wtrSts);
  #$AddChar(wtrTyp);
  #$AddNum(nbrFle);
  #$AddChar(txtFul);

End-Proc;



// Open output file and add headers, for Excel, CSV or XML output
Dcl-Proc AddOutfHeaders;

  // set column widths and open file.
  #$OutFWidths(01) = 11;  // Library
  #$OutFWidths(02) = 11;  // Output Queue
  #$OutFWidths(03) = 8;   // Status
  #$OutFWidths(04) = 30;  // Remote System
  #$OutFWidths(05) = 30;  // Remote Printer Queue
  #$OutFWidths(06) = 11;  // Writer
  #$OutFWidths(07) = 10;  // Writer Status
  #$OutFWidths(08) = 10;  // Writer Type
  #$OutFWidths(09) = 8;   // Files
  #$OutFWidths(10) = 50;  // Text
  #$OpenOut(#$CrtPath(ataNme):ataTyp:#$OutFWidths);

  // add header record 1
  #$AddChar(environmnt:'C');
  #$AddChar('');
  #$AddChar('');
  #$AddChar(psDsPgmNam);
  #$AddDate(#date);
  #$AddChar(%editw(#TIME:' 0:  :  '));
  // add header record 2
  #$NextRec();
  #$AddChar(rmtOtqBrDs.rptTtl:'T');

  // skip a line
  #$NextRec();
  // add column header
  #$NextRec();
  #$AddChar('Library':'H');
  #$AddChar('Output Queue':'H');
  #$AddChar('Status':'H');
  #$AddChar('Remote System':'H');
  #$AddChar('Remote Printer Queue':'H');
  #$AddChar('Writer':'H');
  #$AddChar('Writer Status':'H');
  #$AddChar('Writer Type':'H');
  #$AddChar('Files':'HR');
  #$AddChar('Text':'H');

End-Proc;


// QueueWhere: the output queues to list, shared with the list RMTOTQD1
/Copy QSRC,RMTOTQWH
