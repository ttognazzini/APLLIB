**free
// SPLPDFB1 - Copy a spooled file to a PDF that prints the way it looks.
//             The program behind command APLLIB/SPLTOPDF.
//
// CPYSPLF WSCST(*PDF) sizes the PDF page to the report itself (132 columns
// at 10 CPI make a page 13.2 inches wide), so the text touches the edge of
// the paper and a PDF viewer shrinks it to print it.  Reprinting the report
// as *AFPDS with a margin works only up to 20 CPI (about 200 columns on
// letter), and printer files go to 378 columns.  So this program writes the
// PDF itself, the way RJS's MAILSPLF does:
//   1. copies the report to a work file in QTEMP, with its first-character
//      forms control (CPYSPLF CTLCHAR(*FCFC)), so page breaks are kept;
//   2. measures it: the longest line, and the most lines on any page;
//   3. picks portrait or landscape and the point size that fit that inside
//      the margins on the paper asked for, whichever gives the larger print
//      (12 point at most);
//   4. writes the PDF: one page per report page, the paper's real size, the
//      lines in Courier (every PDF viewer has it) at that size.
// The original spooled file is never changed.
//
// Any width up to 378 columns fits on one page width; a wide report just
// gets smaller print (198 columns on letter landscape with 1/4 inch margins
// is 6.3 point).  Overprinted lines (bold, underline) print over each other
// as on paper.
//
// By printer device type (QUSRSPLA):
//   *SCS          the usual report: as above.
//   *AFPDS, *LINE, *AFPDSLINE: already laid out on a page by its printer
//                 file (PAGESIZE *UOM, FRONTMGN, fonts, overlays, barcodes),
//                 and CPYSPLF can't copy it as text (CPF3429).  IBM's
//                 CPYSPLF WSCST(*PDF) converts it with all of that kept.
//   *IPDS         as above, from its text: IBM's converter refuses IPDS
//                 (CPF6DF8), and CPYSPLF copies only the text, so barcodes,
//                 fields printed as barcodes and graphics are left out.  The
//                 completion message says so.
//   *USERASCII    refused: it is already in one printer's own language.
// Anything else CPYSPLF can't copy is converted as it is by IBM's CPYSPLF.
//
// The PDF is a stream file with CCSID 1252 (Windows Latin 1): the report's
// characters are converted from the job's CCSID as it is written.
//
// Ends with completion message CPF9897 naming the PDF, or escape message
// CPF9898 saying what went wrong.  Uses nothing from APLLIB's service
// programs.
//
// 2026-12-09  New.  Ticket 4403.
// 2026-12-09  Writes the PDF itself instead of reprinting as *AFPDS, so any
//             width up to 378 fits; paper *LEDGER and *A3; margin 1/4 inch.
// 2026-12-09  By device type: *AFPDS straight to IBM's converter, *IPDS
//             warns that barcodes are left out, *USERASCII refused.
// 2026-12-11  The job log text is cast to CCSID 37, so the real error shows in a job
//             with CCSID 65535 (a green screen).  Ticket 4403.
// 2026-12-16  Runs with APLLIB off the library list: the APIs and QCPFMSG are named in QSYS.

ctl-opt main(Main) dftactgrp(*no) actgrp(*new) bnddir('QSYS/QC2LE')
        option(*srcstmt : *nodebugio);

// Options are here, not on the compile command: it is a plain PDM option 14
exec sql set option commit = *none;

dcl-c WORK_FILE 'SPLPDFW';      // CPYSPLF copy: control character + 378
dcl-c LAST_NUMBER -1;
dcl-c ONLY_NUMBER 0;
dcl-c LF x'25';                 // written to the PDF as a line feed
dcl-c CHAR_WIDTH 0.6;           // a Courier character is 0.6 of its point size wide
dcl-c LARGEST_PRINT 12;         // points; a short report isn't blown up
dcl-c BASELINE 0.8;             // a line's baseline sits this far (x point size) below its top
dcl-c MAX_PAGES 20000;

// IFS
dcl-pr openFile int(10) extproc('open');
  path pointer value options(*string);
  flags int(10) value;
  mode uns(10) value options(*nopass);
  fileCcsid uns(10) value options(*nopass);
  dataCcsid uns(10) value options(*nopass);
end-pr;
dcl-pr writeFile int(10) extproc('write');
  descriptor int(10) value;
  data pointer value;
  length uns(10) value;
end-pr;
dcl-pr closeFile int(10) extproc('close');
  descriptor int(10) value;
end-pr;
dcl-pr access int(10) extproc('access');
  path pointer value options(*string);
  mode int(10) value;
end-pr;
dcl-pr unlink int(10) extproc('unlink');
  path pointer value options(*string);
end-pr;
dcl-pr ErrnoPointer pointer extproc('__errno') end-pr;
dcl-pr strerror pointer extproc('strerror');
  errno int(10) value;
end-pr;

dcl-c O_WRONLY 2;
dcl-c O_CREAT 8;
dcl-c O_EXCL 16;
dcl-c O_CCSID 32;
dcl-c O_TRUNC 64;
dcl-c O_TEXTDATA 16777216;
dcl-c O_TEXT_CREAT 33554432;
dcl-c FILE_MODE 420;            // rw-r--r--
dcl-c PDF_CCSID 1252;

// Error code for the APIs: 0 bytes, so an error is signalled.
dcl-ds ApiError qualified;
  bytesProvided int(10) inz(0);
  bytesAvailable int(10) inz(0);
end-ds;

dcl-pr SendProgramMessage extpgm('QSYS/QMHSNDPM');
  messageId char(7) const;
  messageFile char(20) const;
  messageData char(512) const;
  dataLength int(10) const;
  messageType char(10) const;
  callStackEntry char(10) const;
  callStackCounter int(10) const;
  messageKey char(4);
  errorCode likeds(ApiError);
end-pr;

// Retrieve Spooled File Attributes.  Number -1 = *LAST, 0 = *ONLY, as SPLNBR.
dcl-pr SpooledFileAttributes extpgm('QSYS/QUSRSPLA');
  receiver char(1500);
  receiverLength int(10) const;
  format char(8) const;
  job char(26) const;
  internalJob char(16) const;
  internalSpooledFile char(16) const;
  splfName char(10) const;
  splfNumber int(10) const;
  errorCode likeds(ApiError);
end-pr;

dcl-ds Psds psds qualified;
  jobNumber char(6) pos(264);
end-ds;

// How the report is laid out on the paper, in points (72 to the inch).
dcl-ds Layout qualified template;
  landscape ind;
  pageWidth packed(7:2);
  pageHeight packed(7:2);
  printSize packed(5:2);        // point size of the print
  leading packed(5:2);          // distance from one line to the next
end-ds;

dcl-s CommandError varchar(512);

// The PDF being written
dcl-s Descriptor int(10) inz(-1);
dcl-s Written int(20);                          // bytes so far
dcl-s ObjectOffset int(20) dim(40010);          // byte offset of each object
dcl-s ObjectCount int(10);
dcl-s PageCount int(10);
dcl-s Content varchar(4000000);                 // one page's drawing commands
dcl-s WriteFailed varchar(256);

// Characters that can't be printed (x'00' to x'3F', x'FF') become blanks
dcl-s Unprintable varchar(65);
dcl-s Blanks varchar(65);


dcl-proc Main;
  dcl-pi *n;
    splfName char(10);
    jobIn char(26);
    splfNumber int(10);
    toStmf varchar(5000);
    stmfOption char(8);
    margin packed(3:2);
    paper char(7);
    orientation char(10);
  end-pi;

  dcl-s job varchar(28);
  dcl-s number varchar(8);
  dcl-s path varchar(5000);

  // The spooled file, as CPYSPLF wants it
  if %subst(jobIn : 1 : 1) = '*';
    job = '*';
  else;
    job = %trim(%subst(jobIn : 21 : 6)) + '/' + %trim(%subst(jobIn : 11 : 10)) +
          '/' + %trim(%subst(jobIn : 1 : 10));
  endif;
  select;
  when splfNumber = LAST_NUMBER;
    number = '*LAST';
  when splfNumber = ONLY_NUMBER;
    number = '*ONLY';
  other;
    number = %char(splfNumber);
  endsl;

  path = %trim(toStmf);
  if path = '*DFT' or path = '';
    path = DefaultPath(splfName : jobIn : number);
  endif;

  DropWorkFile();
  monitor;
    MakePdf(splfName : jobIn : splfNumber : job : number : path : stmfOption : margin : paper :
            orientation);
  on-error;
    ClosePdf();
    DropWorkFile();
    Fail('it ended with an unexpected error, see the job log');
  endmon;
end-proc;


// Steps 1 to 4 (see the top of this source).
dcl-proc MakePdf;
  dcl-pi *n;
    splfName char(10) const;
    jobIn char(26) const;
    splfNumber int(10) const;
    job varchar(28) const;
    number varchar(8) const;
    path varchar(5000) const;
    stmfOption char(8) const;
    margin packed(3:2) const;
    paper char(7) const;
    orientation char(10) const;
  end-pi;

  dcl-s columns int(10);
  dcl-s lines int(10);
  dcl-s pages int(10);
  dcl-ds use likeds(Layout);
  dcl-s note varchar(300);
  dcl-s side varchar(9);
  dcl-s deviceType varchar(10);
  dcl-s warning varchar(400);

  if stmfOption = '*NONE' and access(path : 0) = 0;
    Fail(path + ' already exists, and STMFOPT(*NONE) says to leave it');
  endif;

  // What kind of spooled file it is decides how it is converted.
  deviceType = DeviceTypeOf(splfName : jobIn : splfNumber);
  select;
  when deviceType = '*AFPDS' or deviceType = '*AFPDSLINE' or deviceType = '*LINE';
    // Already laid out on a page by its printer file (PAGESIZE, FRONTMGN,
    // fonts, overlays, barcodes): IBM's converter keeps all of that.  This
    // program can't copy it as text anyway (CPF3429).
    if not ConvertAsIs(splfName : job : number : path : stmfOption);
      Fail('spooled file ' + %trim(splfName) + ' is ' + deviceType + ' and IBM''s CPYSPLF +
            could not convert it (' + CommandError + ')');
    endif;
    SendMessage('*COMP' : 'SPLTOPDF: ' + %trim(splfName) + ' is ' + deviceType + ', so it was +
                converted by IBM''s CPYSPLF WSCST(*PDF) to ' + path + ', with the page size, +
                margins, fonts and barcodes its printer file sets.');
    return;
  when deviceType = '*USERASCII';
    Fail('spooled file ' + %trim(splfName) + ' is *USERASCII: it is already in one printer''s +
          own language, so it can''t be made into a PDF. Print it from a printer file with +
          DEVTYPE(*SCS) or *AFPDS instead');
  when deviceType = '*IPDS';
    warning = ' It is *IPDS: barcodes and graphics are not in the PDF (CPYSPLF copies only +
               its text), and neither are fields printed as barcodes. To keep them, print it +
               as *AFPDS (OVRPRTF DEVTYPE(*AFPDS)).';
  endsl;

  // 1. Copy the report as text.  If that's not possible, convert it as it is.
  if not RunCommand('CRTPF FILE(QTEMP/' + WORK_FILE + ') RCDLEN(379) SIZE(*NOMAX)');
    Fail('the work file QTEMP/' + WORK_FILE + ' could not be created (' + CommandError + ')');
  endif;
  if not RunCommand('CPYSPLF FILE(' + %trim(splfName) + ') TOFILE(QTEMP/' + WORK_FILE +
                    ') JOB(' + job + ') SPLNBR(' + number + ') MBROPT(*REPLACE) CTLCHAR(*FCFC)');
    note = CommandError;
    if not ConvertAsIs(splfName : job : number : path : stmfOption);
      DropWorkFile();
      Fail('spooled file ' + %trim(splfName) + ' could not be copied (' + note +
           ') nor converted as it is (' + CommandError + ')');
    endif;
    DropWorkFile();
    SendMessage('*COMP' : 'SPLTOPDF: ' + %trim(splfName) + ' was converted to ' + path +
                ' as it is, without margins, because it is not a text report (' +
                note + ').');
    return;
  endif;

  // 2. Measure it
  Measure(columns : lines : pages);
  if columns < 1;
    columns = 1;
  endif;
  if lines < 1;
    lines = 1;
  endif;
  if pages > MAX_PAGES;
    DropWorkFile();
    Fail('the report has ' + %char(pages) + ' pages; a PDF can have ' + %char(MAX_PAGES) +
         ' at most');
  endif;

  // 3. Choose how to lay it out
  use = ChooseLayout(columns : lines : margin : paper : orientation);

  // 4. Write the PDF
  WritePdf(splfName : path : use : margin);
  DropWorkFile();

  side = 'portrait';
  if use.landscape;
    side = 'landscape';
  endif;
  SendMessage('*COMP' : 'SPLTOPDF: ' + %trim(splfName) + ' (' + %char(PageCount) + ' pages, ' +
              %char(columns) + ' columns x ' + %char(lines) + ' lines) copied to ' + path +
              ': ' + %trim(%subst(paper : 2)) + ' ' + side + ', ' + Decimal(use.printSize) +
              ' point print, ' + Decimal(margin) + ' inch margins.' + warning);
end-proc;


// The spooled file's printer device type (*SCS, *IPDS, *AFPDS, *LINE,
// *AFPDSLINE or *USERASCII) from the QUSRSPLA API, format SPLA0100.  ''
// when it can't be read; the copy then reports what is wrong.
dcl-proc DeviceTypeOf;
  dcl-pi *n varchar(10);
    splfName char(10) const;
    jobIn char(26) const;
    splfNumber int(10) const;
  end-pi;

  dcl-s receiver char(1500);
  dcl-ds error likeds(ApiError) inz;

  error.bytesProvided = %size(error);
  monitor;
    SpooledFileAttributes(receiver : %size(receiver) : 'SPLA0100' : jobIn : ' ' : ' ' :
                          splfName : splfNumber : error);
  on-error;
    return '';
  endmon;
  if error.bytesAvailable > 0;
    return '';
  endif;
  return %trim(%subst(receiver : 319 : 10));
end-proc;


// The PDF's name when TOSTMF(*DFT): /tmp/<file>_<job number>_<number>.pdf
dcl-proc DefaultPath;
  dcl-pi *n varchar(5000);
    splfName char(10) const;
    jobIn char(26) const;
    number varchar(8) const;
  end-pi;

  dcl-s jobNumber char(6);

  jobNumber = %subst(jobIn : 21 : 6);
  if %subst(jobIn : 1 : 1) = '*';
    jobNumber = Psds.jobNumber;
  endif;
  return '/tmp/' + %trim(splfName) + '_' + jobNumber + '_' +
         %scanrpl('*' : '' : number) + '.pdf';
end-proc;


// The longest line (not counting the control character), the most lines on
// one page, and the number of pages.  First-character forms control: 1 =
// new page, blank = next line, 0 = skip one line, - = skip two, + = print
// over the same line.
dcl-proc Measure;
  dcl-pi *n;
    columns int(10);
    lines int(10);
    pages int(10);
  end-pi;

  dcl-s statement varchar(2000);

  columns = 0;
  lines = 0;
  pages = 0;
  statement =
    'with R as (select rrn(W) N, substr(' + WORK_FILE + ', 1, 1) C, ' +
    'length(rtrim(substr(' + WORK_FILE + ', 2))) L from QTEMP.' + WORK_FILE + ' W), ' +
    'P as (select N, L, sum(case when C = ''1'' then 1 else 0 end) over (order by N) PG, ' +
    'case C when ''+'' then 0 when ''0'' then 2 when ''-'' then 3 else 1 end ADV from R), ' +
    'Q as (select L, PG, sum(ADV) over (partition by PG order by N) LINE from P) ' +
    'select coalesce(max(L), 0), coalesce(max(LINE), 0), ' +
    'coalesce(count(distinct PG), 0) from Q';
  exec sql prepare MeasureStatement from :statement;
  exec sql declare MeasureCursor cursor for MeasureStatement;
  exec sql open MeasureCursor;
  exec sql fetch MeasureCursor into :columns, :lines, :pages;
  exec sql close MeasureCursor;
end-proc;


// Pick the orientation and print size.  In each orientation the print is
// the largest that fits both the longest line across and the longest page
// down (12 point at most); the orientation with the larger print wins, a
// tie going to portrait.  Lines are spaced to fill the page, but never more
// than 1.2 times the print size apart.
dcl-proc ChooseLayout;
  dcl-pi *n likeds(Layout);
    columns int(10) const;
    lines int(10) const;
    margin packed(3:2) const;
    paper char(7) const;
    orientation char(10) const;
  end-pi;

  dcl-s shortSide packed(7:2);
  dcl-s longSide packed(7:2);
  dcl-ds portrait likeds(Layout);
  dcl-ds landscape likeds(Layout);

  // Paper sizes in points
  select;
  when paper = '*LEGAL';
    shortSide = 612;
    longSide = 1008;
  when paper = '*LEDGER';
    shortSide = 792;
    longSide = 1224;
  when paper = '*A4';
    shortSide = 595.28;
    longSide = 841.89;
  when paper = '*A3';
    shortSide = 841.89;
    longSide = 1190.55;
  other;
    shortSide = 612;
    longSide = 792;
  endsl;

  portrait = Fit(columns : lines : margin : shortSide : longSide);
  portrait.landscape = *off;
  landscape = Fit(columns : lines : margin : longSide : shortSide);
  landscape.landscape = *on;

  select;
  when orientation = '*PORTRAIT';
    return portrait;
  when orientation = '*LANDSCAPE';
    return landscape;
  when portrait.printSize >= landscape.printSize;
    return portrait;
  other;
    return landscape;
  endsl;
end-proc;


// The print size and line spacing that fit columns x lines on a page of
// width x height points inside the margin.
dcl-proc Fit;
  dcl-pi *n likeds(Layout);
    columns int(10) const;
    lines int(10) const;
    margin packed(3:2) const;
    width packed(7:2) const;
    height packed(7:2) const;
  end-pi;

  dcl-ds result likeds(Layout) inz;
  dcl-s across float(8);
  dcl-s down float(8);
  dcl-s size float(8);
  dcl-s spacing float(8);

  result.pageWidth = width;
  result.pageHeight = height;
  across = width - 2 * margin * 72;
  down = height - 2 * margin * 72;
  if across < 1;
    across = 1;
  endif;
  if down < 1;
    down = 1;
  endif;

  spacing = down / lines;
  size = across / (columns * CHAR_WIDTH);
  if size > spacing;
    size = spacing;
  endif;
  if size > LARGEST_PRINT;
    size = LARGEST_PRINT;
  endif;
  if spacing > size * 1.2;
    spacing = size * 1.2;
  endif;

  // Rounded down, so the report never ends up wider or longer than it fits
  result.printSize = %dec(size : 5 : 2);
  result.leading = %dec(spacing : 5 : 2);
  if result.printSize < 0.5;
    result.printSize = 0.5;
  endif;
  if result.leading < result.printSize;
    result.leading = result.printSize;
  endif;
  return result;
end-proc;


// Write the PDF: the header, the font, one content stream and one page
// object per report page, the page tree, the document information, then
// the cross-reference table that says where each object starts.
//
// Object numbers: 1 catalog, 2 page tree, 3 font, 4 document information,
// then for each page n a content stream (3 + 2n) and the page (4 + 2n).
dcl-proc WritePdf;
  dcl-pi *n;
    splfName char(10) const;
    path varchar(5000) const;
    use likeds(Layout) const;
    margin packed(3:2) const;
  end-pi;

  dcl-s statement varchar(500);
  dcl-s control char(1);
  dcl-s text varchar(378);
  dcl-s position int(10);
  dcl-s started ind;
  dcl-s left packed(7:2);
  dcl-s top packed(7:2);
  dcl-s y packed(9:2);
  dcl-s errorText varchar(200);
  dcl-s i int(10);
  dcl-s xref int(20);
  dcl-s stamp varchar(20);

  // The characters to blank out
  BuildUnprintable();

  // Start a new file.  An old one is removed first, so the new one gets
  // CCSID 1252 (O_TEXT_CREAT only sets the CCSID of a file it creates).
  unlink(path);
  Descriptor = openFile(path : O_WRONLY + O_CREAT + O_EXCL + O_CCSID + O_TEXTDATA + O_TEXT_CREAT :
                    FILE_MODE : PDF_CCSID : 0);
  if Descriptor < 0;
    errorText = %str(strerror(%int(ErrnoValue())));
    DropWorkFile();
    Fail('the PDF could not be created at ' + path + ' (' + errorText + '). Check that the +
          directory exists and that this job''s user may write to it');
  endif;
  Written = 0;
  ObjectCount = 4;
  PageCount = 0;
  clear ObjectOffset;
  WriteFailed = '';

  Put('%PDF-1.4' + LF);
  StartObject(1);
  Put('<< /Type /Catalog /Pages 2 0 R >>' + LF + 'endobj' + LF);
  StartObject(3);
  Put('<< /Type /Font /Subtype /Type1 /BaseFont /Courier /Encoding /WinAnsiEncoding >>' + LF +
      'endobj' + LF);
  exec sql values varchar_format(current timestamp, 'YYYYMMDDHH24MISS') into :stamp;
  StartObject(4);
  Put('<< /Title (' + Escaped(%trim(splfName)) + ') /Producer (SPLTOPDF) /CreationDate (D:' +
      stamp + ') >>' + LF + 'endobj' + LF);

  // The pages
  left = margin * 72;
  top = use.pageHeight - margin * 72;
  statement = 'select substr(' + WORK_FILE + ', 1, 1), rtrim(substr(' + WORK_FILE + ', 2)) ' +
              'from QTEMP.' + WORK_FILE + ' W order by rrn(W)';
  exec sql prepare LineStatement from :statement;
  exec sql declare LineCursor cursor for LineStatement;
  exec sql open LineCursor;
  exec sql fetch LineCursor into :control, :text;
  dow sqlcode = 0 and WriteFailed = '';
    if control = '1' and started;
      EndPage(use);
      position = 0;
    endif;
    if not started;
      StartPage(use);
      started = *on;
    endif;
    select;
    when control = '+';
      if position = 0;
        position = 1;
      endif;
    when control = '0';
      position += 2;
    when control = '-';
      position += 3;
    other;
      position += 1;
    endsl;
    text = %trimr(%xlate(Unprintable : Blanks : text));
    if text <> '';
      y = top - (position - 1) * use.leading - BASELINE * use.printSize;
      Content += '1 0 0 1 ' + Decimal(left) + ' ' + Decimal(y) + ' Tm (' + Escaped(text) +
                 ') Tj' + LF;
    endif;
    exec sql fetch LineCursor into :control, :text;
  enddo;
  exec sql close LineCursor;
  if not started;
    StartPage(use);         // an empty report still makes one (blank) page
  endif;
  EndPage(use);

  // The page tree: every page object, in order
  StartObject(2);
  Put('<< /Type /Pages /Count ' + %char(PageCount) + ' /Kids [');
  for i = 1 to PageCount;
    Put(%char(4 + 2 * i) + ' 0 R ');
  endfor;
  Put(']' + LF + '>>' + LF + 'endobj' + LF);

  // Where each object starts
  xref = Written;
  Put('xref' + LF + '0 ' + %char(ObjectCount + 1) + LF + '0000000000 65535 f ' + LF);
  for i = 1 to ObjectCount;
    Put(%editc(%dec(ObjectOffset(i) : 10 : 0) : 'X') + ' 00000 n ' + LF);
  endfor;
  Put('trailer' + LF + '<< /Size ' + %char(ObjectCount + 1) + ' /Root 1 0 R /Info 4 0 R >>' +
      LF + 'startxref' + LF + %char(xref) + LF + '%%EOF' + LF);

  if closeFile(Descriptor) <> 0 and WriteFailed = '';
    WriteFailed = %str(strerror(%int(ErrnoValue())));
  endif;
  Descriptor = -1;
  if WriteFailed <> '';
    unlink(path);
    DropWorkFile();
    Fail('the PDF could not be written to ' + path + ' (' + WriteFailed + ')');
  endif;
end-proc;


// The characters x'00' to x'3F' and x'FF', and as many blanks.
dcl-proc BuildUnprintable;
  dcl-s code uns(3);
  dcl-ds oneByte;
    byte uns(3);
    character char(1) pos(1);
  end-ds;

  Unprintable = '';
  Blanks = '';
  for code = 0 to 63;
    byte = code;
    Unprintable += character;
    Blanks += ' ';
  endfor;
  byte = 255;
  Unprintable += character;
  Blanks += ' ';
end-proc;


// Begin a page's content: the font and size.
dcl-proc StartPage;
  dcl-pi *n;
    use likeds(Layout) const;
  end-pi;

  Content = 'BT' + LF + '/F1 ' + Decimal(use.printSize) + ' Tf' + LF;
end-proc;


// Write the page's content stream and the page object.
dcl-proc EndPage;
  dcl-pi *n;
    use likeds(Layout) const;
  end-pi;

  dcl-s contentObject int(10);

  Content += 'ET' + LF;
  PageCount += 1;
  contentObject = 3 + 2 * PageCount;
  StartObject(contentObject);
  Put('<< /Length ' + %char(%len(Content)) + ' >>' + LF + 'stream' + LF);
  PutContent();
  Put(LF + 'endstream' + LF + 'endobj' + LF);
  StartObject(contentObject + 1);
  Put('<< /Type /Page /Parent 2 0 R /MediaBox [0 0 ' + Decimal(use.pageWidth) + ' ' +
      Decimal(use.pageHeight) + '] /Resources << /Font << /F1 3 0 R >> >> /Contents ' +
      %char(contentObject) + ' 0 R >>' + LF + 'endobj' + LF);
  Content = '';
end-proc;


// Note where an object starts and write its first line.
dcl-proc StartObject;
  dcl-pi *n;
    number int(10) const;
  end-pi;

  ObjectOffset(number) = Written;
  if number > ObjectCount;
    ObjectCount = number;
  endif;
  Put(%char(number) + ' 0 obj' + LF);
end-proc;


// Write text to the PDF.  Every character is one byte in CCSID 1252, so
// the byte count is the character count.
dcl-proc Put;
  dcl-pi *n;
    text varchar(2000) const;
  end-pi;

  dcl-s buffer varchar(2000);

  if WriteFailed <> '' or %len(text) = 0;
    return;
  endif;
  buffer = text;
  if writeFile(Descriptor : %addr(buffer : *data) : %len(buffer)) <> %len(buffer);
    WriteFailed = %str(strerror(%int(ErrnoValue())));
    return;
  endif;
  Written += %len(buffer);
end-proc;


// Write the page's content stream.
dcl-proc PutContent;
  if WriteFailed <> '' or %len(Content) = 0;
    return;
  endif;
  if writeFile(Descriptor : %addr(Content : *data) : %len(Content)) <> %len(Content);
    WriteFailed = %str(strerror(%int(ErrnoValue())));
    return;
  endif;
  Written += %len(Content);
end-proc;


// Close the PDF if it is still open (after an unexpected error).
dcl-proc ClosePdf;
  if Descriptor >= 0;
    closeFile(Descriptor);
    Descriptor = -1;
  endif;
end-proc;


dcl-proc ErrnoValue;
  dcl-pi *n int(10) end-pi;

  dcl-s errno int(10) based(where);
  dcl-s where pointer;

  where = ErrnoPointer();
  return errno;
end-proc;


// Text inside a PDF string: \ ( and ) need a backslash in front.
dcl-proc Escaped;
  dcl-pi *n varchar(1200);
    text varchar(400) const;
  end-pi;

  return %scanrpl(')' : '\)' : %scanrpl('(' : '\(' : %scanrpl('\' : '\\' : text)));
end-proc;


// A spooled file that isn't plain text goes to the PDF as it is.
dcl-proc ConvertAsIs;
  dcl-pi *n ind;
    splfName char(10) const;
    job varchar(28) const;
    number varchar(8) const;
    path varchar(5000) const;
    stmfOption char(8) const;
  end-pi;

  return RunCommand('CPYSPLF FILE(' + %trim(splfName) + ') TOFILE(*TOSTMF) JOB(' + job +
                    ') SPLNBR(' + number + ') TOSTMF(''' + Quoted(path) +
                    ''') WSCST(*PDF) STMFOPT(' + %trim(stmfOption) + ')');
end-proc;


// Deleting the work file never replaces the error being reported.
dcl-proc DropWorkFile;
  dcl-s keep varchar(512);

  keep = CommandError;
  RunCommand('DLTF FILE(QTEMP/' + WORK_FILE + ')');
  CommandError = keep;
end-proc;


// A number for the PDF or a message: no leading zeros, no trailing zeros
// after the point.
dcl-proc Decimal;
  dcl-pi *n varchar(14);
    value packed(9:2) const;
  end-pi;

  dcl-s text varchar(14);

  text = %trim(%editc(value : 'P'));
  if %scan('.' : text) > 0;
    dow %subst(text : %len(text) : 1) = '0';
      text = %subst(text : 1 : %len(text) - 1);
    enddo;
    if %subst(text : %len(text) : 1) = '.';
      text = %subst(text : 1 : %len(text) - 1);
    endif;
  endif;
  if text = '' or text = '.' or text = '-';
    return '0';
  endif;
  if %subst(text : 1 : 1) = '.';
    text = '0' + text;
  elseif %len(text) > 1 and %subst(text : 1 : 2) = '-.';
    text = '-0' + %subst(text : 2);
  endif;
  return text;
end-proc;


// A path inside a quoted CL value: every ' doubled.
dcl-proc Quoted;
  dcl-pi *n varchar(10000);
    text varchar(5000) const;
  end-pi;

  return %scanrpl('''' : '''''' : text);
end-proc;


// Run a CL command.  Returns *off if it failed, with its message in
// CommandError.  SQL reports every failure as SQL0443, so CommandError is
// the command's own escape message from the job log when there is one.
dcl-proc RunCommand;
  dcl-pi *n ind;
    command varchar(12000) const;
  end-pi;

  dcl-s cmd varchar(12000);
  dcl-s before int(10);

  cmd = command;
  // Only messages that arrive after this point belong to this command
  exec sql
    select coalesce(max(ORDINAL_POSITION), 0) into :before
      from table(QSYS2.JOBLOG_INFO('*'));
  exec sql call QSYS2.QCMDEXC(:cmd);
  if sqlcode >= 0;
    return *on;
  endif;
  exec sql get diagnostics condition 1 :CommandError = MESSAGE_TEXT;
  exec sql
    // cast to CCSID 37: a job with CCSID 65535 cannot take the job log's Unicode text
    select cast(MESSAGE_ID concat ': ' concat trim(MESSAGE_TEXT) as varchar(512) ccsid 37)
      into :CommandError
      from table(QSYS2.JOBLOG_INFO('*'))
     where MESSAGE_TYPE = 'ESCAPE' and MESSAGE_ID not like 'SQL%'
       and ORDINAL_POSITION > :before
     order by ORDINAL_POSITION
     fetch first row only;
  return *off;
end-proc;


dcl-proc Fail;
  dcl-pi *n;
    problem varchar(5600) const;
  end-pi;

  // CPF9898 adds a period of its own
  SendMessage('*ESCAPE' : 'SPLTOPDF: ' + problem);
end-proc;


// Send a message to the program that ran the command.
dcl-proc SendMessage;
  dcl-pi *n;
    messageType char(10) const;
    text varchar(6000) const;
  end-pi;

  dcl-s messageId char(7);
  dcl-s key char(4);
  dcl-s data char(512);

  messageId = 'CPF9897';
  if messageType = '*ESCAPE';
    messageId = 'CPF9898';
  endif;
  data = text;
  SendProgramMessage(messageId : 'QCPFMSG   QSYS' : data : %min(%len(text) : 512) :
                     messageType : '*PGMBDY' : 1 : key : ApiError);
end-proc;
