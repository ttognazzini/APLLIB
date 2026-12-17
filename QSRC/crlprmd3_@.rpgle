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
End-Ds;

// Data structure of field attribute fields only used for key fields
Dcl-Ds FldAtrKey;
End-Ds;

// Data structure of field attribute fields used for all other fields
Dcl-Ds FldAtrDta;
  DTLDYS@ Char(1);
  CPYDYS@ Char(1);
  ACVDES@ Char(1);
  LOGDYS@ Char(1);
  CPYEMLDES@ Char(1);
  ALWDMN@ Char(1);
  CPYPTH@ Char(1);
  CPYMAX@ Char(1);
End-Ds;
