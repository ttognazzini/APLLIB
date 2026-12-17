**Free
// Curl Email Parameters - Sign-in Secret
// Keeps each system's sign-in password or OAuth client secret, encrypted, in validation list CRLVLDL in
// CRLPRMB2's own library. Only SNDCRLB1 may *GET; only CRLPRMD2 may *SET, *REMOVE or *EXISTS.
//   action   *GET, *SET, *REMOVE or *EXISTS
//   system   the CRLPRM system name (SYSNME)
//   secret   *GET returns it, *SET saves it
//   found    Y when it worked (*EXISTS: the entry exists)
//   message  why not, when found is N
Dcl-Pr CRLPRMB2 ExtPgm('CRLPRMB2');
  pmrAction Char(10) Const;
  pmrSystem Char(8) Const;
  pmrSecret Varchar(512);
  pmrFound Char(1);
  pmrMessage Varchar(256);
End-Pr;
