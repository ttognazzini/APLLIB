**Free
// Curl Email History - List. Command CRLLOG calls it with no parameters.
Dcl-Pr CRLLOGD1 ExtPgm;
  pmrOption Like(APLDCT.Option) Const options(*nopass);
  pmrKeyPressed Like(keyPressed) options(*nopass);
  pmrSchVal like(APLDCT.schVal) options(*nopass);
End-Pr;
