**Free
// Remote Output Queues - Report Driver. Called with no parameters it prompts for everything; called with
// rmtOtqBrDs it starts from those values, and in a batch job it prints them without prompting.
Dcl-Pr RMTOTQBR ExtPgm;
  pmrKeyPressed like(keyPressed) options(*nopass:*omit);
  pmrRmtOtqBrDs like(rmtOtqBrDs) options(*nopass:*omit);
End-Pr;

// Report parameters: everything the report needs, so a report saved with these values runs again the same
Dcl-Ds rmtOtqBrDs qualified;
  srtCde    like(APLDCT.srtCde) inz(1);
  rptTtl    like(APLDCT.rptTtl) inz('Remote Output Queues');
  otqNme    like(APLDCT.otqNme) inz('*ALL');
  otqLib    like(APLDCT.otqLib) inz('*ALL');
End-Ds;
