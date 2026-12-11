**Free
// Curl Email History - Email: one log row, display only.
Dcl-Pr CRLLOGD2 ExtPgm;
  pmrCrlLogIdn Like(APLDCT.CrlLogIdn) Const;
  pmrOption Like(APLDCT.Option) Const;
  pmrKeyPressed Like(keyPressed);
End-Pr;
