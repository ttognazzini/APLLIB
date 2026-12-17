**Free
// Curl Email History - Send Again. Option 6 resends to the email's own addresses, 7 forwards it to others.
Dcl-Pr CRLLOGD4 ExtPgm;
  pmrCrlLogIdn Like(APLDCT.CrlLogIdn) Const;
  pmrOption Like(APLDCT.Option) Const;
  pmrKeyPressed Like(keyPressed);
End-Pr;
