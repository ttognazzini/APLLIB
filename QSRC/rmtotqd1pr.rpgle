**Free
// Remote Output Queues - List. Command WRKRMTOUTQ calls it through RMTOTQC1 with the output queue to list
// (name then library) and the output (* or *PRINT).
Dcl-Pr RMTOTQD1 ExtPgm;
  pmrOption Like(APLDCT.Option) options(*nopass);
  pmrKeyPressed Like(keyPressed) options(*nopass);
  pmrSchVal like(APLDCT.schVal) options(*nopass);
  pmrOutQ Char(20) Const options(*nopass);
  pmrOutput Char(6) Const options(*nopass);
End-Pr;
