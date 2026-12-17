**Free
// Curl Email History - Navigator: 5=View (the email, then its server conversation), 6=Resend, 7=Forward.
Dcl-Pr CRLLOGB0 ExtPgm;
  pmrCrlLogIdn Like(APLDCT.CrlLogIdn) Const;
  pmrSel Like(APLDCT.Option) Const;
  pmrKeyPressed Like(keyPressed);
End-Pr;
