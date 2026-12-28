**Free
// Remote Output Queues - Navigator: runs the list's options on one queue and its writer.
Dcl-Pr RMTOTQB0 ExtPgm;
  pmrKey Char(20) Const;
  pmrSel Like(APLDCT.Option) Const;
  pmrKeyPressed Like(keyPressed);
  pmrMessage Varchar(256);
End-Pr;
