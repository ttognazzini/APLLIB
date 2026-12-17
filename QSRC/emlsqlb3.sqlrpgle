**Free
Ctl-Opt Option(*SrcStmt:*nounref) DftActGrp(*No) BndDir('APLLIB/APLLIB') Main(Main);

// Create a JSON file from an SQL Statement
// Called by EMLSQL (EMLSQLB1) and the SQL command for TYPE(*JSON)
//
// 2026-12-11  Fixes JSON that was not valid: a number between -1 and 1 was written .50
//             or -.25 (JSON needs the 0: 0.50, -0.25), a null number was written as
//             nothing, and integer columns were quoted as text.  Now nulls are null and
//             the file is UTF-8.  It writes the JSON itself instead of with YAJL, so it
//             no longer needs library YAJL (on WINCH400, but not on WINCHTST, where
//             every TYPE(*JSON) failed with MCH3401).  The layout is the same as before:
//               one query:   {"title_1": ..., "data": [{"COLUMN": value, ...}, ...]}
//               more queries (ADDSQL): {"datasets": [ that object for each query ]}
//             Ticket 4403.
// 2026-12-17  Binding directory named APLLIB/APLLIB (APLLIB library-list work).

Dcl-S rowAdded ind;
Dcl-S multipleQueries ind;

Dcl-Ds columns LikeDs(#$SQLColumns);

// Input parameters so they are global
Dcl-S SQLCmd Char(5000);
Dcl-S file Char(128);
Dcl-S empty Char(4);
Dcl-S readable Char(4);
Dcl-S UseText Char(4);
Dcl-S title1 Char(80);
Dcl-S title2 Char(80);
Dcl-S title3 Char(80);
Dcl-S title4 Char(80);
Dcl-S title5 Char(80);

// The JSON file: open descriptor, and text waiting to be written
Dcl-S fd int(10) Inz(-1);
Dcl-S pending Varchar(65535);
Dcl-S started ind;

/Copy QSRC,BASFNCV1PR // prototypes for all #$ procedures
/Copy QSRC,SQLCMDV1PR // Protypes and definitions for the SQL command

// open() with the CCSID to convert from, so the job's text is written as UTF-8
Dcl-Pr openFile int(10) ExtProc('open');
  path Pointer Value Options(*String);
  flags int(10) Value;
  mode uns(10) Value Options(*NoPass);
  fileCcsid uns(10) Value Options(*NoPass);
  dataCcsid uns(10) Value Options(*NoPass);
End-Pr;
Dcl-Pr writeFile int(10) ExtProc('write');
  descriptor int(10) Value;
  data Pointer Value;
  length uns(10) Value;
End-Pr;
Dcl-Pr closeFile int(10) ExtProc('close');
  descriptor int(10) Value;
End-Pr;
Dcl-C O_TEXT_CREAT 33554432;
Dcl-C FILE_MODE 420;           // rw-r--r--
Dcl-C UTF8 1208;
Dcl-C INDENT '    ';
Dcl-C JSON_LF x'25';

Exec SQL Set Option Commit = *NONE;


Dcl-Proc Main;
  Dcl-Pi *n ExtPgm('EMLSQLB3');
    pmrSQLCmd Char(5000);
    pmrFile Char(128);
    pmrEmpty Char(4);
    pmrReadable Char(4);
    pmrUseText Char(4);
    pmrTitle1 Char(80);
    pmrTitle2 Char(80);
    pmrTitle3 Char(80);
    pmrTitle4 Char(80);
    pmrTitle5 Char(80);
    pmrQueries likeds(queries) dim(300);
  End-Pi;
  Dcl-S i packed(5);
  Dcl-S first ind;

  // Move input paramaters to global variables
  SQLCmd =pmrSQLCmd;
  file = pmrFile;
  empty = pmrEmpty;
  readable = pmrReadable;
  UseText = pmrUseText;
  title1 = pmrTitle1;
  title2 = pmrTitle2;
  title3 = pmrTitle3;
  title4 = pmrTitle4;
  title5 = pmrTitle5;
  queries = pmrQueries;

  // if *none is passed in the title, clear it out1
  If title1='*NONE';
    title1=' ';
  EndIf;
  If title2='*NONE';
    title2=' ';
  EndIf;
  If title3='*NONE';
    title3=' ';
  EndIf;
  If title4='*NONE';
    title4=' ';
  EndIf;
  If title5='*NONE';
    title5=' ';
  EndIf;

  // if the file name does not have the correct extension, add it
  If #$UPIFY(#$LAST(file:5)) <> '.JSON';
    file=%trim(file)+'.json';
  EndIf;

  // indicator to see if any detail lines are added
  rowAdded = *OFF;

  // see if more than one query is passed
  multipleQueries = *off;
  For i = 1 To 300;
    If queries(i).sql <> '';
      multipleQueries = *on;
      Leave;
    EndIf;
  EndFor;

  // create the file, UTF-8, converted from the job's CCSID as it is written
  unlink(%trim(file));
  fd = openFile(%trim(file) : O_WRONLY + O_CREAT + O_TRUNC + O_CCSID + O_TEXTDATA + O_TEXT_CREAT :
                FILE_MODE : UTF8 : 0);
  If fd < 0;
    #$SNDMSG('FILE ''' + %trim(file) + ''' COULD NOT BE CREATED.');
    Return;
  EndIf;

  // if more than one query is passed we create an array of results with each set
  If multipleQueries;
    Put('{');
    NewLine(1);
    Put('"datasets"' + Colon() + '[');
    AddQuery(SQLCmd:title1:title2:title3:title4:title5:2:*on);
    For i = 1 To 300;
      If queries(i).sql <> '';
        AddQuery(queries(i).sql:queries(i).title1:queries(i).title2:queries(i).title3
                :queries(i).title4:queries(i).title5:2:*off);
      EndIf;
    EndFor;
    NewLine(1);
    Put(']');
    NewLine(0);
    Put('}');
  Else;
    AddQuery(SQLCmd:title1:title2:title3:title4:title5:0:*on);
  EndIf;
  If readable='*YES';
    Put(JSON_LF);
  EndIf;

  // close the json file
  Flush();
  closeFile(fd);

  // emtpy = *no and no detail lines added, delete the output file
  If empty='*NO' and not rowAdded;
    unlink(%trim(file));
    #$SNDMSG('NO DETAIL RECORDS FOUND, FILE not CREATED.');
  Else;
    #$SNDMSG('FILE ''' + %trim(file) + ''' CREATED.');
  EndIf;

End-Proc;


// add a JSON object to the file for one query
Dcl-Proc AddQuery;
  Dcl-Pi *n;
    psSQL Char(5000);
    psTitle1 Char(80);
    psTitle2 Char(80);
    psTitle3 Char(80);
    psTitle4 Char(80);
    psTitle5 Char(80);
    level int(5) Const;   // how deep the object is (for READABLE(*YES))
    first ind Const;      // the first object in the datasets array
  End-Pi;
  Dcl-S rows int(10);

  // build column headers
  columns = #$SQLGetColumns(psSQL);

  If not first;
    Put(',');
  EndIf;
  NewLine(level);
  Put('{');

  // add any titles that were passed
  If psTitle1<>' ';
    NewLine(level + 1);
    Put('"title_1"' + Colon() + Quoted(%trim(psTitle1)) + ',');
  EndIf;
  If psTitle2<>' ';
    NewLine(level + 1);
    Put('"title_2"' + Colon() + Quoted(%trim(psTitle2)) + ',');
  EndIf;
  If psTitle3<>' ';
    NewLine(level + 1);
    Put('"title_3"' + Colon() + Quoted(%trim(psTitle3)) + ',');
  EndIf;
  If psTitle4<>' ';
    NewLine(level + 1);
    Put('"title_4"' + Colon() + Quoted(%trim(psTitle4)) + ',');
  EndIf;
  If psTitle5<>' ';
    NewLine(level + 1);
    Put('"title_5"' + Colon() + Quoted(%trim(psTitle5)) + ',');
  EndIf;

  NewLine(level + 1);
  Put('"data"' + Colon() + '[');

  // prepare select, declare and open a cursor
  Exec SQL Prepare sqlStm From :psSQL;

  Exec SQL Declare SQLCRS Cursor For sqlStm;
  Exec SQL Open SQLCRS;

  // loop through the result and add each row
  Monitor;
    Exec SQL Fetch Next From SQLCRS Into :MYDS :nulls;
  On-Error;
  EndMon;
  DoW SQLCODE = 0 or SQLCODE=326;
    rows += 1;
    addDetail(level + 2 : rows = 1);
    Monitor;
      Exec SQL Fetch Next From SQLCRS Into :MYDS :nulls;
    On-Error;
    EndMon;
  EndDo;

  // Close SQL cursor
  Exec SQL Close SQLCRS;

  If rows > 0;
    NewLine(level + 1);
  EndIf;
  Put(']');
  NewLine(level);
  Put('}');

End-Proc;


// add a detail line to the json object
Dcl-Proc addDetail;
  Dcl-Pi *n;
    level int(5) Const;
    first ind Const;
  End-Pi;
  Dcl-S i packed(5);
  Dcl-S value Varchar(3000);

  rowAdded = *ON;

  If not first;
    Put(',');
  EndIf;
  NewLine(level);
  Put('{');

  // add detail record
  For i=1 To columns.count;
    If nulls(i) < 0;
      value = 'null';
    // the type names come from #$SQLGetColumns, some in mixed case ('Integer')
    ElseIf #$UPIFY(columns.Col(i).Type) = 'DECFLOAT' or
          #$UPIFY(columns.Col(i).Type) = 'NUMERIC' or
          #$UPIFY(columns.Col(i).Type) = 'DECIMAL' or
          #$UPIFY(columns.Col(i).Type) = 'FLOAT' or
          #$UPIFY(columns.Col(i).Type) = 'REAL' or
          #$UPIFY(columns.Col(i).Type) = 'DOUBLE' or
          #$UPIFY(columns.Col(i).Type) = 'INTEGER' or
          #$UPIFY(columns.Col(i).Type) = 'SMALLINT' or
          #$UPIFY(columns.Col(i).Type) = 'BIGINT';
      value = Number(%trim(val(i)));
    Else;
      value = Quoted(%trimr(val(i)));
    EndIf;
    NewLine(level + 1);
    Put(Quoted(%trim(columns.Col(i).name)) + Colon() + value);
    If i < columns.count;
      Put(',');
    EndIf;
  EndFor;

  NewLine(level);
  Put('}');

End-Proc;


// A number as JSON wants it: .5 is 0.5, -.5 is -0.5, 5. is 5, blank is null
Dcl-Proc Number;
  Dcl-Pi *n Varchar(1000);
    text Varchar(1000) Const;
  End-Pi;
  Dcl-S n Varchar(1000);

  n = text;
  If n = '';
    Return 'null';
  EndIf;
  If %subst(n:1:1) = '.';
    n = '0' + n;
  ElseIf %len(n) > 1 and %subst(n:1:2) = '-.';
    n = '-0' + %subst(n:2);
  EndIf;
  If %subst(n:%len(n):1) = '.';
    n = %subst(n:1:%len(n)-1);
  EndIf;
  Return n;
End-Proc;


// A JSON string: in quotes, with \ " and control characters escaped
Dcl-Proc Quoted;
  Dcl-Pi *n Varchar(3000);
    text Varchar(1000) Const;
  End-Pi;
  Dcl-S controls Char(64);
  Dcl-S blanks Char(64) Inz(*blanks);
  Dcl-S s Varchar(3000);

  controls = x'000102030405060708090A0B0C0D0E0F101112131415161718191A1B1C1D1E1F' +
             x'202122232425262728292A2B2C2D2E2F303132333435363738393A3B3C3D3E3F';

  s = %scanrpl('\' : '\\' : text);
  s = %scanrpl('"' : '\"' : s);
  s = %scanrpl(x'25' : '\n' : s);
  s = %scanrpl(x'0D' : '\r' : s);
  s = %scanrpl(x'05' : '\t' : s);
  // any other control character becomes a blank
  s = %xlate(controls : blanks : s);
  Return '"' + s + '"';
End-Proc;


// ": " with READABLE(*YES), otherwise ":"
Dcl-Proc Colon;
  Dcl-Pi *n Varchar(2) End-Pi;
  If readable='*YES';
    Return ': ';
  EndIf;
  Return ':';
End-Proc;


// with READABLE(*YES), a new line indented to this level
Dcl-Proc NewLine;
  Dcl-Pi *n;
    level int(5) Const;
  End-Pi;
  Dcl-S i int(5);

  If readable<>'*YES';
    Return;
  EndIf;
  If started;
    Put(JSON_LF);
  EndIf;
  For i = 1 To level;
    Put(INDENT);
  EndFor;
End-Proc;


// add text to the file, writing it out in large pieces
Dcl-Proc Put;
  Dcl-Pi *n;
    text Varchar(4000) Const;
  End-Pi;

  started = *on;
  If %len(pending) + %len(text) > 60000;
    Flush();
  EndIf;
  pending += text;
End-Proc;


Dcl-Proc Flush;
  If %len(pending) > 0 and fd >= 0;
    writeFile(fd : %addr(pending : *data) : %len(pending));
  EndIf;
  pending = '';
End-Proc;
