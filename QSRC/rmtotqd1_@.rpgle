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
  ROWCLR@ Char(1);
  SEL@ Char(1);
  WTRNME1@ Char(1);
  RMTSYS1@ Char(1);
  SEL1@ Char(1);
  OTQNME1@ Char(1);
  OTQLIB1@ Char(1);
End-Ds;

// Data structure of fields for SQL select into for a SFL program
Dcl-Ds dta Qualified Dim(14);
  Key CHAR(20);
  OTQLIB CHAR(10);
  OTQNME CHAR(10);
  OTQSTS CHAR(3);
  RMTSYS CHAR(20);
  WTRNME CHAR(10);
  WTRSTS CHAR(4);
  NBRFLE CHAR(6);
End-Ds;

// Data structure of fields for columns in a SFL
// This is used to move all values from DTA to field names on the screen
Dcl-Ds sflFields;
  Key CHAR(20);
  OTQLIB CHAR(10);
  OTQNME CHAR(10);
  OTQSTS CHAR(3);
  RMTSYS CHAR(20);
  WTRNME CHAR(10);
  WTRSTS CHAR(4);
  NBRFLE CHAR(6);
End-Ds;

// Data structure of fields for position to columns, used in a SFL program
Dcl-Ds pos Qualified;
  Key CHAR(20);
  OTQLIB CHAR(10);
  OTQNME CHAR(10);
  OTQSTS CHAR(3);
  RMTSYS CHAR(20);
  WTRNME CHAR(10);
  WTRSTS CHAR(4);
  NBRFLE CHAR(6);
End-Ds;

// Data structure of default values for position to columns
// This DS is used to compare POS to to see if any position to fields are set.
Dcl-Ds posDefault LikeDs(pos) inz;

// Data structure of position to entry fields
// This is used to move values on line1 to other DS's or to compare them
Dcl-Ds line1;
  Key1 CHAR(20);
  OTQLIB1 CHAR(10);
  OTQNME1 CHAR(10);
  OTQSTS1 CHAR(3);
  RMTSYS1 CHAR(20);
  WTRNME1 CHAR(10);
  WTRSTS1 CHAR(4);
  NBRFLE1 CHAR(6);
End-Ds;

// Data structure of position to entry field defaults.
// This is used to compare to lines1 ds to see if any values are entered.
Dcl-Ds line1Defaults LikeDs(line1) inz;

// Data structure containing array of order by values
// This is used so the order by value can be added using the srtCde as the array index.
// This prevents the need to hard code the order by values.
Dcl-Ds orderByDS Qualified;
  values char(160)
    inz('upper(OTQLIB)       +
         upper(OTQNME)       +
         upper(OTQSTS)       +
         upper(RMTSYS)       +
         upper(WTRNME)       +
         upper(WTRSTS)       +
         upper(NBRFLE)       +
          ');
  Value char(20) dim(8) overlay(values);
End-Ds;

// contains the SFLPAG value, or largest value if multiple are present
Dcl-S SFLPage packed(5:0) Inz(14);
