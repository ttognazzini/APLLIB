**free
// CVTOUQB1 - Convert an output queue to a database file.
//             The program behind command APLLIB/CVTOUTQ.
//
// Writes one record per spooled file on the output queue into OUTFILE in
// OUTLIB, record format SPLREC of the model file CVTOUTQP (the format
// TAATOOL/CVTOUTQ wrote before 2014, which MRPS38S/OUTQP, FINVSPLDTA and
// FPOREPRINT still have).  When OUTFILE doesn't exist it is created from
// CVTOUTQP in this program's own library (CPYF CRTFILE(*YES)); when it
// does, it is cleared first.
//
// Lists the queue with QUSLSPL (format SPLF0100) and reads each spooled
// file's attributes with QUSRSPLA (format SPLA0200).  A spooled file that
// is deleted between the two is skipped.
//
// Replaces TAATOOL/CVTOUTQ (TAA Productivity Tools, a paid product we no
// longer want to depend on).  The keywords the callers use are the same.
//
// Ends with completion message CPF9897, or escape message CPF9898 when the
// output queue is not found, the outfile can't be made or written, or the
// queue has no spooled files (as TAA did; the outfile is then empty).
// In a CL program use MONMSG MSGID(CPF9898).
//
// Runs without APLLIB in the library list when called as APLLIB/CVTOUTQ:
// the command names APLLIB/CVTOUQB1 and APLLIB/CVTOUQP1, every system
// program and the message file are named with QSYS/, the model file is
// taken from this program's own library, and the user space is in QTEMP.
// Keep it that way: nothing found through the library list.
//
// 2026-12-17  First version.  Ticket 4477.

ctl-opt main(Main) dftactgrp(*no) actgrp(*new)
        option(*srcstmt : *nodebugio);

// The outfile.  EXTDESC is only for the compile; at run time the file is
// OUTLIB/OUTFILE (OutFileName).
dcl-f CVTOUTQP usage(*output) extdesc('CVTOUTQP') extfile(OutFileName)
        usropn;

dcl-s OutFileName varchar(21);

// Error code for the APIs: 0 bytes, so an error is signalled
dcl-ds ApiError qualified;
  bytesProvided int(10) inz(0);
  bytesAvailable int(10) inz(0);
end-ds;

// Spooled file attributes, format SPLA0200 (positions are offset + 1)
dcl-ds Attr qualified;
  data char(4000);
  jobName char(10) pos(49);
  userName char(10) pos(59);
  jobNumber char(6) pos(69);
  fileName char(10) pos(75);
  fileNumber int(10) pos(85);
  formType char(10) pos(89);
  userData char(10) pos(99);
  status char(10) pos(109);
  fileAvailable char(10) pos(119);
  holdFile char(10) pos(129);
  saveFile char(10) pos(139);
  totalPages int(10) pos(149);
  currentPage int(10) pos(153);
  startPage int(10) pos(157);
  endPage int(10) pos(161);
  lastPagePrinted int(10) pos(165);
  restartPrinting int(10) pos(169);
  totalCopies int(10) pos(173);
  copiesLeft int(10) pos(177);
  linesPerInch int(10) pos(181);
  charsPerInch int(10) pos(185);
  priority char(2) pos(189);
  outqName char(10) pos(191);
  outqLibrary char(10) pos(201);
  dateOpened char(7) pos(211);
  timeOpened char(6) pos(218);
  deviceFile char(10) pos(224);
  deviceFileLibrary char(10) pos(234);
  program char(10) pos(244);
  programLibrary char(10) pos(254);
  accountingCode char(15) pos(264);
  printText char(30) pos(279);
  recordLength int(10) pos(309);
  maximumRecords int(10) pos(313);
  deviceType char(10) pos(317);
  printerDeviceType char(10) pos(327);
  documentName char(12) pos(337);
  folderName char(64) pos(349);
  printFidelity char(10) pos(421);
  pageLength int(10) pos(433);
  pageWidth int(10) pos(437);
  separators int(10) pos(441);
  overflowLine int(10) pos(445);
  graphicCharSet char(10) pos(493);
  codePage char(10) pos(503);
  sourceDrawer int(10) pos(533);
  printerFont char(10) pos(537);
  pageRotation int(10) pos(553);
  justification int(10) pos(557);
  duplex char(10) pos(561);
  foldRecords char(10) pos(571);
  controlChar char(10) pos(581);
  alignForms char(10) pos(591);
  printQuality char(10) pos(601);
  totalRecords int(10) pos(729);
  fileOpen char(1) pos(1019);
  userText char(100) pos(3321);
  originSystem char(8) pos(3421);
  userDefinedData char(255) pos(3461);
  size int(10) pos(3777);
  sizeMultiplier int(10) pos(3781);
  writerStartDate char(7) pos(3791);
  writerStartTime char(6) pos(3798);
  writerEndDate char(7) pos(3804);
  writerEndTime char(6) pos(3811);
  jobSystem char(8) pos(3817);
  expirationDate char(7) pos(3835);
end-ds;

// One entry of the QUSLSPL list, format SPLF0100
dcl-ds ListEntry qualified based(EntryPtr);
  internalJobId char(16) pos(51);
  internalSplfId char(16) pos(67);
end-ds;

// The generic header of a list API's user space
dcl-ds ListHeader qualified based(SpacePtr);
  listOffset int(10) pos(125);
  entryCount int(10) pos(133);
  entrySize int(10) pos(137);
end-ds;

// Object description, format OBJD0100 (to find an object's library)
dcl-ds ObjectDesc qualified;
  data char(90);
  library char(10) pos(39);      // where *LIBL/*CURLIB found it
end-ds;

// A qualified name as a command passes it: name, then library
dcl-ds QualifiedName qualified template;
  name char(10);
  library char(10);
end-ds;

dcl-pr ListSplf extpgm('QSYS/QUSLSPL');
  userSpace char(20) const;
  format char(8) const;
  userName char(10) const;
  qualifiedOutq char(20) const;
  formType char(10) const;
  userData char(10) const;
  errorCode likeds(ApiError);
end-pr;

dcl-pr RetrieveSplfAttr extpgm('QSYS/QUSRSPLA');
  receiver char(4000) options(*varsize);
  receiverLength int(10) const;
  format char(8) const;
  qualifiedJob char(26) const;
  internalJobId char(16) const;
  internalSplfId char(16) const;
  splfName char(10) const;
  splfNumber int(10) const;
  errorCode likeds(ApiError);
end-pr;

dcl-pr RetrieveObjectDesc extpgm('QSYS/QUSROBJD');
  receiver char(90) options(*varsize);
  receiverLength int(10) const;
  format char(8) const;
  qualifiedObject char(20) const;
  objectType char(10) const;
  errorCode likeds(ApiError);
end-pr;

dcl-pr CreateUserSpace extpgm('QSYS/QUSCRTUS');
  qualifiedName char(20) const;
  extendedAttribute char(10) const;
  initialSize int(10) const;
  initialValue char(1) const;
  publicAuthority char(10) const;
  description char(50) const;
  replace char(10) const;
  errorCode likeds(ApiError);
end-pr;

dcl-pr ChangeUserSpaceAttr extpgm('QSYS/QUSCUSAT');
  returnedLibrary char(10);
  qualifiedName char(20) const;
  attributes char(13) const;
  errorCode likeds(ApiError);
end-pr;

dcl-pr UserSpacePointer extpgm('QSYS/QUSPTRUS');
  qualifiedName char(20) const;
  pointer pointer;
  errorCode likeds(ApiError);
end-pr;

dcl-pr DeleteUserSpace extpgm('QSYS/QUSDLTUS');
  qualifiedName char(20) const;
  errorCode likeds(ApiError);
end-pr;

dcl-pr RetrieveNetworkAttr extpgm('QSYS/QWCRNETA');
  receiver char(100) options(*varsize);
  receiverLength int(10) const;
  attributeCount int(10) const;
  attributeNames char(10) const;
  errorCode likeds(ApiError);
end-pr;

dcl-pr RunCommand extpgm('QSYS/QCMDEXC');
  command char(300) const;
  commandLength packed(15 : 5) const;
end-pr;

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

dcl-ds Psds psds qualified;
  messageId char(7) pos(40);
  programLibrary char(10) pos(81);
  exceptionData char(80) pos(91);
end-ds;

// The list of spooled files is built in this user space; deleted at the end
dcl-c USER_SPACE 'CVTOUQUS  QTEMP';


dcl-proc Main;
  dcl-pi *n;
    outqParm likeds(QualifiedName) const;
    outLibParm char(10) const;
    outFileParm char(10) const;
  end-pi;

  dcl-s outqLibrary char(10);
  dcl-s outLibrary char(10);
  dcl-s step varchar(60);
  dcl-s text varchar(512);
  dcl-s spaceMade ind inz(*off);
  dcl-s failed ind inz(*off);
  dcl-s returnedLibrary char(10);
  dcl-s i int(10);
  dcl-s written int(10);
  dcl-s skipped int(10);
  dcl-s thisSystem char(8);
  dcl-s convertDate char(6);
  dcl-s convertTime char(6);

  // The output queue must exist; *LIBL and *CURLIB give its real library
  outqLibrary = LibraryOf(outqParm.name : outqParm.library : '*OUTQ');
  if outqLibrary = *blanks;
    Fail('output queue ' + %trim(outqParm.library) + '/' +
         %trim(outqParm.name) + ' not found');
    return;
  endif;

  outLibrary = outLibParm;
  OutFileName = %trim(outLibrary) + '/' + %trim(outFileParm);

  monitor;
    // The outfile: copy the model if it is missing, otherwise clear it
    step = 'making the outfile';
    if LibraryOf(outFileParm : outLibrary : '*FILE') = *blanks;
      // CPYF of the empty model makes the file and needs only *USE on it
      // (CRTDUPOBJ would need *OBJMGT)
      Command('CPYF FROMFILE(' + %trim(Psds.programLibrary) + '/CVTOUTQP) ' +
              'TOFILE(' + OutFileName + ') CRTFILE(*YES)');
    else;
      step = 'clearing the outfile';
      Command('CLRPFM FILE(' + OutFileName + ')');
    endif;
    step = 'opening the outfile (is its record format CVTOUTQP''s?)';
    open CVTOUTQP;

    step = 'listing the output queue';
    CreateUserSpace(USER_SPACE : 'CVTOUTQ' : 65535 : x'00' : '*ALL' :
                    'CVTOUTQ work space' : '*YES' : ApiError);
    spaceMade = *on;
    // Let the space grow to hold the whole list: key 3 = automatic extend
    ChangeUserSpaceAttr(returnedLibrary : USER_SPACE :
                        x'00000001' + x'00000003' + x'00000001' + '1' :
                        ApiError);
    ListSplf(USER_SPACE : 'SPLF0100' : '*ALL' :
             outqParm.name + outqLibrary : '*ALL' : '*ALL' : ApiError);
    UserSpacePointer(USER_SPACE : SpacePtr : ApiError);

    // The same for every record
    thisSystem = SystemName();
    convertDate = %char(%date() : *mdy0);
    convertTime = %char(%time() : *hms0);

    step = 'writing the outfile';
    for i = 1 to ListHeader.entryCount;
      EntryPtr = SpacePtr + ListHeader.listOffset +
                 (i - 1) * ListHeader.entrySize;
      monitor;
        RetrieveSplfAttr(Attr.data : %size(Attr.data) : 'SPLA0200' : '*INT' :
                         ListEntry.internalJobId : ListEntry.internalSplfId :
                         '*INT' : 0 : ApiError);
      on-error;
        skipped += 1;          // deleted since the list was made
        iter;
      endmon;
      FillRecord(thisSystem : convertDate : convertTime);
      write SPLREC;
      written += 1;
    endfor;
  on-error;
    failed = *on;
    text = %trim(step) + ' failed (' + Psds.messageId + ' ' +
           %trim(Psds.exceptionData) + ')';
  endmon;

  // Tidy up, without hiding the first error
  monitor;
    if %open(CVTOUTQP);
      close CVTOUTQP;
    endif;
  on-error;
  endmon;
  monitor;
    if spaceMade;
      DeleteUserSpace(USER_SPACE : ApiError);
    endif;
  on-error;
  endmon;

  if failed;
    Fail('could not convert output queue ' + %trim(outqLibrary) + '/' +
         %trim(outqParm.name) + ' to file ' + OutFileName + ': ' + text);
    return;
  endif;

  if written = 0;
    Fail('output queue ' + %trim(outqLibrary) + '/' + %trim(outqParm.name) +
         ' has no spooled files to convert');
    return;
  endif;

  text = %char(written) + ' entries converted from output queue ' +
         %trim(outqLibrary) + '/' + %trim(outqParm.name) + ' to file ' +
         OutFileName;
  if skipped > 0;
    text += ' (' + %char(skipped) + ' deleted while converting)';
  endif;
  SendMessage('*COMP' : 'CVTOUTQ: ' + text + '.');
end-proc;


// Move one spooled file's attributes (Attr) into the record fields.
dcl-proc FillRecord;
  dcl-pi *n;
    systemName char(8) const;
    convertDate char(6) const;
    convertTime char(6) const;
  end-pi;

  SPSYS = systemName;
  SPOUTQ = Attr.outqName;
  SPOQLB = Attr.outqLibrary;
  SPCVTD = convertDate;
  SPCVTT = convertTime;
  SPFILE = Attr.fileName;
  SPUSER = Attr.userName;
  SPUDTA = Attr.userData;
  SPSTS = StatusCode(Attr.status);
  SPNREC = Attr.totalRecords;
  SPNPAG = Attr.totalPages;
  SPWRTP = Attr.currentPage;
  SPSTRP = Attr.startPage;
  SPENDP = Attr.endPage;
  SPLSTP = Attr.lastPagePrinted;
  SPRESP = Attr.restartPrinting;
  SPCPY = Attr.totalCopies;
  SPCPYL = Attr.copiesLeft;
  SPFTYP = Attr.formType;
  SPPTY = %subst(%trim(Attr.priority) + ' ' : 1 : 1);
  SPFNBR = %subst(%editc(%dec(Attr.fileNumber : 6 : 0) : 'X') : 3 : 4);
  SPJNAM = Attr.jobName;
  SPJNBR = Attr.jobNumber;
  SPCEN = %subst(Attr.dateOpened : 1 : 1);
  SPDAT = %subst(Attr.dateOpened : 2 : 6);
  SPTIM = Attr.timeOpened;
  SPSCHD = Attr.fileAvailable;
  SPHOLD = Attr.holdFile;
  SPSAVF = Attr.saveFile;
  SPLPI = Attr.linesPerInch / 10;
  SPCPI = Attr.charsPerInch / 10;
  SPACGC = Attr.accountingCode;
  SPDEV = Attr.deviceFile;
  SPDEVL = Attr.deviceFileLibrary;
  SPPGM = Attr.program;
  SPPGML = Attr.programLibrary;
  SPPRTX = Attr.printText;
  SPPAGL = Attr.pageLength;
  SPPAGW = Attr.pageWidth;
  SPNSEP = Attr.separators;
  SPOFLN = Attr.overflowLine;
  SPFONT = Attr.printerFont;
  SPPGRT = Attr.pageRotation;
  SPJUST = Attr.justification;
  SPBOTH = Attr.duplex;
  SPFOLD = Attr.foldRecords;
  SPALGN = Attr.alignForms;
  SPPQTY = Attr.printQuality;
  SPPFID = Attr.printFidelity;
  SPRLEN = Attr.recordLength;
  SPMAXR = Attr.maximumRecords;
  SPSRCD = Attr.sourceDrawer;
  SPDEVT = Attr.deviceType;
  SPPRTT = Attr.printerDeviceType;
  SPDOC = Attr.documentName;
  SPFLDR = Attr.folderName;
  SPCDEP = Attr.codePage;
  SPGRST = Attr.graphicCharSet;
  SPDUPX = Attr.duplex;
  SPCTLC = Attr.controlChar;
  SPFSIZ = Attr.size * Attr.sizeMultiplier;
  SPFNB2 = %editc(%dec(Attr.fileNumber : 6 : 0) : 'X');
  SPCRTS = Attr.jobSystem;
  SPWSTD = Attr.writerStartDate;
  SPWSTT = Attr.writerStartTime;
  SPWCPD = Attr.writerEndDate;
  SPWCPT = Attr.writerEndTime;
  SPUSRT = Attr.userText;
  SPUSRD = Attr.userDefinedData;
  if Attr.fileOpen = 'Y';
    SPOPEN = '*YES';
  else;
    SPOPEN = '*NO';
  endif;
  SPEXPD = Attr.expirationDate;
  SPSYS2 = Attr.originSystem;
end-proc;


// The 3-letter status WRKOUTQ shows, from QUSRSPLA's *READY, *HELD ...
dcl-proc StatusCode;
  dcl-pi *n char(3);
    status char(10) const;
  end-pi;

  select;
    when status = '*READY';
      return 'RDY';
    when status = '*OPEN';
      return 'OPN';
    when status = '*CLOSED';
      return 'CLO';
    when status = '*SAVED';
      return 'SAV';
    when status = '*WRITING';
      return 'WTR';
    when status = '*HELD';
      return 'HLD';
    when status = '*MESSAGE';
      return 'MSG';
    when status = '*PENDING';
      return 'PND';
    when status = '*PRINTER';
      return 'PRT';
    when status = '*FINISHED';
      return 'FIN';
    when status = '*SENDING';
      return 'SND';
    when status = '*DEFERRED';
      return 'DFR';
  endsl;
  return %subst(status : 2 : 3);
end-proc;


// This system's name (network attribute SYSNAME)
dcl-proc SystemName;
  dcl-pi *n char(8);
  end-pi;

  dcl-ds receiver qualified;
    data char(100);
    firstOffset int(10) pos(5);
  end-ds;

  RetrieveNetworkAttr(receiver.data : %size(receiver.data) : 1 : 'SYSNAME' :
                      ApiError);
  // Each attribute: name 10, type 1, status 1, length 4, then the value
  return %subst(receiver.data : receiver.firstOffset + 17 : 8);
end-proc;


// The library an object is in (blank = not found).  *LIBL and *CURLIB are
// resolved the way the system does.
dcl-proc LibraryOf;
  dcl-pi *n char(10);
    name char(10) const;
    library char(10) const;
    type char(10) const;
  end-pi;

  monitor;
    RetrieveObjectDesc(ObjectDesc.data : %size(ObjectDesc.data) : 'OBJD0100' :
                       name + library : type : ApiError);
  on-error;
    return *blanks;
  endmon;
  return ObjectDesc.library;
end-proc;


// Run a CL command; an error ends up in the caller's MONITOR
dcl-proc Command;
  dcl-pi *n;
    text varchar(300) const;
  end-pi;

  RunCommand(text : %len(text));
end-proc;


dcl-proc Fail;
  dcl-pi *n;
    problem varchar(512) const;
  end-pi;

  // CPF9898 adds a period of its own
  SendMessage('*ESCAPE' : 'CVTOUTQ: ' + problem);
end-proc;


// Send a message to the program that ran the command.
dcl-proc SendMessage;
  dcl-pi *n;
    messageType char(10) const;
    text varchar(600) const;
  end-pi;

  dcl-s messageId char(7);
  dcl-s key char(4);
  dcl-s data char(512);

  messageId = 'CPF9897';
  if messageType = '*ESCAPE';
    messageId = 'CPF9898';
  endif;
  data = text;
  SendProgramMessage(messageId : 'QCPFMSG   QSYS' : data :
                     %min(%len(text) : 512) : messageType : '*PGMBDY' : 1 :
                     key : ApiError);
end-proc;
