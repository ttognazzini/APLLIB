**free
// ************************************************************************************
// *                              *** Warning ***                                     *
// ************************************************************************************
// * Do not manually build or change this, it is rebuilt from the screen, any changes *
// * will be overridden. It can be rebuilt manually using custom PDM option SC in     *
// * front of the display file. If SC is not setup add it with the following command  *
// *    call scrlocb1 (&l &f &n)                                                      *
// ************************************************************************************

// Data structure of field attribute fields only used for copy Options
Dcl-Ds FldAtrCpy;
  SYSNMECPY@ Char(1);
  FRMKEYS@ Char(1);
End-Ds;

// Data structure of field attribute fields only used for key fields
Dcl-Ds FldAtrKey;
  SYSNME@ Char(1);
End-Ds;

// Data structure of field attribute fields used for all other fields
Dcl-Ds FldAtrDta;
  DES@ Char(1);
  VFYCERDES@ Char(1);
  OAUSCP@ Char(1);
  TKNURL@ Char(1);
  FRMEML@ Char(1);
  PWDNEW@ Char(1);
  EMLSECDES@ Char(1);
  EMLSVR@ Char(1);
  OAUCLT@ Char(1);
  CERPTH@ Char(1);
  ACVDES@ Char(1);
  EMLPOR@ Char(1);
  FRMNME@ Char(1);
  SGNMTDDES@ Char(1);
  SGNUSR@ Char(1);
End-Ds;
