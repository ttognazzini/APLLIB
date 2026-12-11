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
  FRMTIM@ Char(1);
  STSIN2@ Char(1);
  STSEX3@ Char(1);
  TORLST@ Char(1);
  STSIN1@ Char(1);
  STSEX1@ Char(1);
  STSIN4@ Char(1);
  STSEX2@ Char(1);
  TODTE@ Char(1);
  STSEX4@ Char(1);
  SRTCDE@ Char(1);
  FRMDTE@ Char(1);
  TOTIM@ Char(1);
  STSIN3@ Char(1);
  STSEX5@ Char(1);
  STSIN5@ Char(1);
End-Ds;
