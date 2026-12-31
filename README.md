# APLLIB
A program development application library for the IBM i environment

This is a work in process. It is really only intended for me, but others may
use it if they find it helpful. - Tim Tognazzini

The package includes a list of useful tools. Some of the major groups are listed
below.

- **The SQL Command** - A command that acts as an SQL query manager, as well as 
a command line tool that can convert the output of an SQL statement to Excel, 
CSV, or XML and facilitate sending it via email. It has its own documentation.

- **Shortcut Commands** - A bunch of commands that make developing on the IBM i 
easier. Some are just shortcuts like C = Call and WO = WRKOBJ. Others allow for
options that did not exist on the IBM. For example, the DSM command will 
display a source member in SEU, it will figure out which library the source 
member is in as well. Information about the commands can be found in 
documentation for the APLLIB project.

- **Programming Development Tools** - These tools consist of a dictionary
system that is used in the file master system to make a consistent database as
well as a program master system and templating environment that makes writing
interactive RPG programs a breeze. Documentation for this is in a separate 
document.

- **Email** - Commands that send email from the IBM i without RJS, SNDDST or
KeyesMail. Programs send with SNDEML, which hands the email to the mail product
the system uses (curl by default, through the SNDCURLEML module, which logs
every email and can send it again). SPLTOPDF makes report PDFs that print at
actual size. Each has its own document in
[`APLLIB Documentation/`](APLLIB%20Documentation/), listed below.

- **APLLIBGUI** - A browser-based front end for the APLLIB tools, starting
with the dictionary system (segments, dictionaries, fields, enumerated
values). It is a Vue single-page app served entirely by the IBM i: Apache
serves the built site and dispatches API calls to a single CGI program
that runs SQL stored procedures as the signed-on user. The web app lives
in [`APLLIBGUI/`](APLLIBGUI/) (see its README.md and BACKEND.md); its IBM i
sources are `api*` members in [`QSRC/`](QSRC/).

# Prerequisites
The package is pretty self contained with the exception of the #$XLSX project
used to create pretty Excel files in RPG. At some point I will integrate it 
into this project, but I need to bring it up the current coding standards
first.

# Installation Instructions

TODO

## Installing from Binaries

TODO

## Installing form Source

TODO

# Commands Must Run Without APLLIB on the Library List

Every command in APLLIB must work when it is run as `APLLIB/<command>` from a job
whose library list has no APLLIB. Job descriptions, job scheduler jobs and server
jobs often don't have it: on WINCH400 none of the job descriptions do. A command
that looks anything up through the library list fails in those jobs, sometimes
quietly, and a test from an interactive or ODBC job that has APLLIB won't show it.

**The command (CRTCMD)**
- Name the program, help panel group, prompt override program and validity checker
  with the library: `PGM(APLLIB/SNDEMLB1)`, `HLPPNLGRP(APLLIB/SNDEMLP1)`. Never `*LIBL`.
- Name the message file `MSGF(QSYS/QCPFMSG)` unless the command has its own.
- A value on the CMD statement in the source overrides CRTCMD (CPD079A), so a
  `HLPPNLGRP` there must be qualified too.
- Display files name their help the same way: `HLPPNLGRP(... APLLIB/xxxP1)`.

**The program**
- System APIs and programs from QSYS: `extpgm('QSYS/QUSRSPLA')`, `CALL QSYS/QCMDEXC`.
- Message files with their library: `'QCPFMSG   QSYS'` for QMHSNDPM.
- Its own programs, commands, files, data areas and binding directories with their
  library. A program that may run from a copy in another library finds its own
  library at run time (the program status data structure) and uses that, instead
  of a hard-coded `APLLIB`. SNDCRLB1 and CRLLOGB1 point QTEMP aliases at the
  tables in their own library.
- Work objects in QTEMP. Never `ADDLIBLE APLLIB` to get around it.
- Compile with a plain PDM option 14; anything the program needs goes in its
  `Ctl-Opt` or `Exec SQL Set Option`, not on the compile command.

**Prove it** with a batch job that has only QGPL and QTEMP:

    SBMJOB CMD(APLLIB/MYCMD ...) JOB(NOLIBL) INLLIBL(QGPL QTEMP) CURLIB(*CRTDFT)
           LOG(4 00 *SECLVL) LOGCLPGM(*YES)

It must end normally. In the same setup an unqualified `CALL MYPGM1` must fail
(CPD0170), which proves APLLIB really was missing. Then check that
`DSPPGMREF PGM(APLLIB/MYPGM1)` shows no `*LIBL`, and that `QSYS2.COMMAND_INFO`
shows APLLIB as the program's and help's library.

Most of APLLIB's commands were changed to this in December 2026. The interactive
screens (SQL, WRKFLE, CRLPRM, CRLLOG, the dictionary and program master screens)
still find their programs through the library list; every interactive sign-on
has APLLIB, and they are next.

# Documentation

The documents are Word files in [`APLLIB Documentation/`](APLLIB%20Documentation/),
written from `Documentation Template.docx` to the rules in `Documentation Standards.docx`.

| Document | What it covers |
|---|---|
| SNDCURLEML Email Module V1 | Sending email with curl: setting up a server, the settings (CRLPRM), the history with resend and forward (CRLLOG), the purge (CRLPURGE), troubleshooting |
| SNDEML Send Email V1 | The command programs send email with, choosing the mail product (SNDEMLCFG), GETEML and VALEML |
| SPLTOPDF Spooled File to PDF V1 | Report PDFs on real paper with margins |
| MOVSPLF Move Spooled Files V1 | Moving spooled files between output queues (replaces TK/MOVESPLF) |
| DUPSPLF Duplicate Spooled File V1 | Copying a spooled file (replaces TAATOOL/DUPSPLF) |
| Print Programs | The standard for a report: the prompt, driver and report programs, the report parameters, date values such as *MONTHEND-1, the output options and the Excel, CSV or XML file |
| Fast List Programs V1 | The standard for a list over system information: load it once by API into QTEMP, reload on F5 |
| SQL Command Documentation | The SQL command |
| APLLIB commands, Program Master System, User Role System and the others | The older tools |

# Keeping the Repository Current

The source on the IBM i (APLLIB/QSRC) is the master copy. `tools/sync_from_ibmi.py`
pulls every member down into `QSRC/` so git shows what changed there:

    python tools/sync_from_ibmi.py --dry-run          # list what changed, write nothing
    python tools/sync_from_ibmi.py                    # refresh QSRC/, review with git diff
    python tools/sync_from_ibmi.py --commit --push    # ...and commit and push the current branch

It signs on with Kerberos as whoever runs it, so nothing is stored. Each member is written
as `<member>.<source type>` in lower case with trailing blanks trimmed. SEU colour
attributes become blanks so columns stay put, and a character the IBM i could not hold
(an em dash in a comment) keeps the repository's copy when there is one.

## The nightly refresh

The Windows scheduled task "APLLIB sync to GitHub" on Tim's PC runs `tools/nightly_sync.ps1`
every day at 4:30 PM. It refreshes the separate clone `C:\APLLIB-sync` from WINCH400 and
publishes the result. `main` on GitHub only takes changes through a pull request, so the
script commits the refresh on a branch `sync/ibmi-<date>-<time>`, pushes it, opens a pull
request and merges it (no approval is needed), then deletes the branch. When nothing changed
on the IBM i it publishes nothing.

Everything git, gh and Python say goes to `%LOCALAPPDATA%\APLLIB-sync\sync.log`; a run that
could not publish ends with `NOT published` and keeps its branch in `C:\APLLIB-sync`.
Until 2026-12-17 the task pushed straight to `main`, which the pull-request rule rejected:
the refreshes from 2026-10-22 on stayed in the sync clone and reached GitHub on 2026-12-17.

# The Story of APLLIB

The APLLIB project came as the result of a set of events that happened 
throughout my programming career. There are a lot developers that helped 
influence its development. Some are listed below. 

I started my career working for Computer Software Solutions (CSS) in Tulsa, Ok.
I worked there for nearly 20 years. In that time, I modified an existing ERP 
package to fit the needs of clients in many niche industries.

The large amount of coding required the creation of many tools. At CSS I 
inherited good development techniques since we had many clients to 
support. I learned to always code thinking of the future. This instilled many 
skills I didn’t think about till much later, such DRY techniques and so on.

 I left CSS for my next job and quickly realized that not all programming shops
 have developed programming tools, programming standards or even standard
 screen formatting. In this job I started to recreate many of the tools I had
 used or written while working at CSS.

 At this point I was still not thinking of portability. I thought I would just 
 develop these tools for that job. During this period, I picked up a contract
 side job and realized I wanted to bring all my tools over there. My program
 development manager at the time got me the side job, so he was ok with me 
 porting many of the tools to the new company.

 After leaving that job and starting a new one, I realized that recreating
 this stuff again was not going to be easy. I decided to put the tools into
 a single package and make it open source so I could use it at any job I
 work at in the future.

 The following are some of the people that gave me ideas for the tools.

 **Bill and Mark McClendon** at CSS. These were my programming mentors and during
 my time working with them I developed many of the skills and tools that I 
 ended up recreating in this package.

 **Bryan Younger**, with the help of **Stacy Grady**. These were fellow 
 programmers at my second job. They came up with the 3 character shortcut codes 
 used to assist in development. I'm not sure if they got them from somewhere 
 else or not, but once you start using them it's hard to not have them.

 **Scott Kelement** everyone’s favorite RPG programmer they never pay. Some of
 his open-source projects have been integrated into this package. 

 **Gary West** was the inspiration for the entire dictionary system. It was  
 built using tactics he developed at a previous jobs. This system grew into
 the file master system and the program master system. Even though I didn't meet
 Gary till years after I left CSS, he originally started CSS, partnering with 
 Bill McClendon. It was kind of interesting seeing how his new development
 paralleled some of the development I did at CSS.
