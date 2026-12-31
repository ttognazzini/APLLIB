**Free
// Remote Output Queues - Load
Dcl-Pr RMTOTQB2 ExtPgm('RMTOTQB2');
  pmrOtqNme Char(10) Const;  // queue name, generic name (ABC*) or *ALL
  pmrOtqLib Char(10) Const;  // library, *ALL, *LIBL or *CURLIB
  pmrTable Char(10) Const;   // the table in QTEMP to fill, one for each program that uses it
  pmrRows Packed(9);         // the number of remote output queues loaded
End-Pr;
