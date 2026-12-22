@echo OFF

:top
:: recursively get/put missing file(s) via FTP
:: manual run:    ftpRecurse <GET|PUT> <SERVER> <folderRemote> <folderLocal> [-recurse|singlefilename.ext]
:: automated run: create a ftpRecurse_custom.cmd batch in same folder with values below to automate the batch:
::  set DIRECTION=PUT|GET
::  set SERVER=SERVER
::  set folderLocal=C:\local\folder
::  set folderRemote=/folder
::  set RECURSE=empty|-recurse|singlefilename.ext  < empty value = get/put all files but not recursively
::  set USER=USER
::  set PASSWORD=PASSWORD

set author=lderewonko
set version=1.7
:: 1.7  bugfix
:: 1.6  now checking also file size
:: 1.5  nice printout between DEBUG, VERBOSE, and aligned values in echo
:: 1.4  mget recursively, all files + checking if they exist locally
:: 1.3  mget recursively, all files without checking if they exist locally

REM set DEBUG=true
REM set VERBOSE=true
REM set DRYRUN=true

:defaults
set FUNCTION=default
set SEPARATOR=------------------------------------------------------------------------------------------------------------------------
set "BLANKS=                                                                                                                        "
set LISTE_ASCII=%dirname%FTP_LISTE_ASCII.txt
set basename=%~n0
set dirname=%~sdp0
set PATH=%PATH%;%dirname%
set LOGFILE=%TEMP%\%basename%.log
set LOGFTP_root=%TEMP%\%basename%.FTP
set LOGFTP_list=%TEMP%\%basename%.FTPLIST
set RC=99
set singleFile=
set fromTo=


:preChecks
if NOT EXIST %LISTE_ASCII% set "RC=1" & call :ERROR exist %LISTE_ASCII%
del /f /q %LOGFILE% 2>NUL
where busybox >NUL 2>&1 || call :ERROR busybox not found

:arguments
set DIRECTION=%~1
set SERVER=%~2
set folderLocal=%~3
set folderRemote=%~4
set RECURSE=%~5

if NOT DEFINED folderRemote IF EXIST %dirname%%basename%_custom.cmd call %dirname%%basename%_custom.cmd
if NOT DEFINED folderRemote goto :USAGE

if /I "%DIRECTION%"=="PUT" set fromTo=to
if /I "%DIRECTION%"=="GET" set fromTo=from

IF NOT DEFINED fromTo call :ERROR invalid DIRECTION=%DIRECTION%
if NOT EXIST "%folderLocal%" call :ERROR invalid folderLocal=%folderLocal%

:: 5th argument is a single file to PUT/GET
if /I NOT "x%RECURSE%x"=="x-recursex" if /I NOT "x%RECURSE%x"=="xx" (
  if /I "%DIRECTION%"=="PUT" if NOT EXIST "%folderLocal%\%RECURSE%" call :ERROR PUT file not found: "%folderLocal%\%RECURSE%"
  set "singleFile=%RECURSE%"
)

set BATCH_FTP=%TEMP%\%DIRECTION%_%SERVER%.ftp

IF NOT DEFINED USER     set /P USER=USER? 
IF NOT DEFINED PASSWORD set /P PASSWORD=PASSWORD ? 


::###########################################
::MAIN #*************************************#
::###########################################
:MAIN
set FUNCTION=MAIN

call :INITLOG
:: if using recursivity, we will exit MAIN from here
call :buildBATCH_FTP || goto :END

set LOGFTP=%LOGFTP%.%RANDOM%.log
echo ** %DIRECTION% FTP : GO ..............   ** | busybox tee -a %LOGFILE%
echo %folderRemote%   ftp -i -n -s: %BATCH_FTP% %SERVER% | busybox tee -a %LOGFILE%
ftp -i -n -s:%BATCH_FTP% %SERVER% >%LOGFTP% 2>&1
set RC=%ERRORLEVEL%
findstr failed %LOGFTP% >NUL && set RC=1

echo %folderRemote%   RC=%RC% ------------- | busybox tee -a %LOGFILE%
pause
if %RC% NEQ 0 (
  type %LOGFTP% | busybox tee -a %LOGFILE%
) ELSE (
  IF DEFINED DEBUG (
    type %LOGFTP% | busybox tee -a %LOGFILE%
  ) ELSE findstr 150 %LOGFTP% | busybox tee -a %LOGFILE%
)


goto :END
::###########################################
::*****************************************#
::###########################################


::##########################################################################
::##########################################################################
::##########################################################################
:USAGE
echo "*********************************************************************************"
echo "USAGE:    %~nx0 <GET|PUT> <SERVER> <folderRemote> <folderLocal> [-recurse|fileToPut/Get] "
echo "*********************************************************************************"
goto :END


::----------------------------------------------
:buildBATCH_FTP
set FUNCTION=buildBATCH_FTP

call :initBATCH_FTP

set lastMode=void
call :%DIRECTION%_BATCH_FTP || exit /b 1
echo bye >>%BATCH_FTP%

goto :EOF
::##########################################################################
::##########################################################################
::##########################################################################


::##########################################################################
::##########################################################################
:GET_BATCH_FTP
set FUNCTION=GET_BATCH_FTP

if "x%RECURSE%x"=="xx" (
  IF DEFINED DRYRUN (echo DRYRUN: mget *) ELSE echo mget * >>%BATCH_FTP%
)

if DEFINED singleFile (
  call :getModeFromFileExt "%singleFile%"
  IF DEFINED DRYRUN (echo DRYRUN: get "%singleFile%") ELSE echo get "%singleFile%" >>%BATCH_FTP%
)

REM echo on
set loop=0
if /I "x%RECURSE%x" == "x-recursex" (
  REM :: process the remote root
  call :mgetRecurse "%folderRemote%" "%folderLocal%" 0
)

exit /b 1
goto :EOF


:mgetRecurse folderRemote folderLocal loop
setlocal
set folderRemote=%~1
set folderLocal=%~2
set loop=%3
set /A loop+=1
call :printR "%loop%" 3 loopR
set MBperSec=0
set LOGFTPLIST=%LOGFTP_list%.%RANDOM%.log
set LOGFTP=%LOGFTP_root%.%RANDOM%.log

IF DEFINED VERBOSE echo %folderRemote%   :mgetRecurse %~1 -^> %~2

IF NOT EXIST "%folderLocal%" (
  IF NOT DEFINED DRYRUN (md "%folderLocal%")
)

REM call echo ---------- LOOP %loopR% ----------------- | busybox tee -a %LOGFILE%
:: loop list
call :initBATCH_FTP
call :listRemote %BATCH_FTP%
echo bye >>%BATCH_FTP%

IF DEFINED VERBOSE call echo %folderRemote%   ftp -v -i -n -s: %BATCH_FTP% %SERVER% | busybox tee -a %LOGFILE%
ftp -v -i -n -s:%BATCH_FTP% %SERVER% >%LOGFTPLIST% 2>&1
set RC=%ERRORLEVEL%
findstr failed %LOGFTPLIST% >NUL && set RC=1

IF DEFINED DEBUG type %LOGFTPLIST%
IF DEFINED VERBOSE call echo %folderRemote%   LOOP %loopR% RC=%RC% - got list: %LOGFTPLIST% | busybox tee -a %LOGFILE%
IF DEFINED VERBOSE echo:
IF DEFINED DEBUG pause

:: loop get files
IF %RC% NEQ 0 type %LOGFTPLIST% & call :ERROR get file from %SERVER%:%folderRemote%

call :initBATCH_FTP
call :addFiles2Get %BATCH_FTP% %LOGFTPLIST% "%folderLocal%"
set total2get=%ERRORLEVEL%
call :printR "%total2get%" 4 total2getR

IF %total2get% GTR 0 (
  echo bye >>%BATCH_FTP%
  
  IF DEFINED VERBOSE call echo %folderRemote%   ftp -d -i -n -s: %BATCH_FTP% %SERVER% | busybox tee -a %LOGFILE%
  set /P "=%folderRemote%   LOOP %loopR% - %DIRECTION% %total2getR% files: " < NUL
  
  REM :: cannot get ERRORLEVEL inside a loop
  ftp -d -i -n -s:%BATCH_FTP% %SERVER% >%LOGFTP% 2>&1 || set RC=1
  findstr failed %LOGFTP% >NUL && set RC=1 && type %LOGFTP%
  
  call :getFTPspeed %LOGFTP% MBperSec
) ELSE (
  set /P "=%folderRemote%   LOOP %loopR% - %DIRECTION% %total2getR% files: " < NUL
)

call :printR "%MBperSec%" 2 MBperSecR
echo RC=%RC% %MBperSecR%MB/s : %LOGFTP% | busybox tee -a %LOGFILE%

IF DEFINED DEBUG type %LOGFTP%
IF DEFINED VERBOSE echo:
IF DEFINED DEBUG pause

setlocal EnableDelayedExpansion
for /f "tokens=1-8*" %%a in ('findstr /B d %LOGFTPLIST%') DO (
  IF DEFINED DEBUG call echo  set "folderRemote=%folderRemote%/%%~i" | busybox tee -a %LOGFILE%
        call set "folderRemote=%folderRemote%/%%~i"
  IF DEFINED DEBUG call echo  set  "folderLocal=%folderLocal%\%%~i" | busybox tee -a %LOGFILE%
        call set  "folderLocal=%folderLocal%\%%~i"
  IF DEFINED DEBUG call echo call :mgetRecurse "!folderRemote!" "!folderLocal!" | busybox tee -a %LOGFILE%
  call :mgetRecurse "!folderRemote!" "!folderLocal!" !loop!
  call set /A loop+=1
  
)

endlocal
goto :EOF

:listRemote BATCH_FTP
echo ls -l >>%1
  REM 150 Here comes the directory listing.
  REM drwxr-xr-x    2 ftp      ftp         36864 Sep 13 03:57 00
  REM drwxr-xr-x    2 ftp      ftp         49152 Sep 13 03:57 01
goto :EOF

:addFiles2Get BATCH_FTP LOGFTPLIST folderLocal
set folderLocal=%~3

REM echo LOGFTPLIST= %2
REM pause

:: apparently EnableDelayedExpansion is still ON and we lose the ! in filenames
setlocal DisableDelayedExpansion
set totalRemote=0
set total2get=0

:: count remote files by excluding keywords starting with d (folder) and other messages
for /f "tokens=1-8*" %%a in ('findstr /V /B "d Local ftp" %2') DO set /A totalRemote+=1
:: minus files locally
for /f %%a in ('dir /b /a-d "%folderLocal%\" 2^>NUL') DO set /A totalRemote-=1
:: shortcut if 0 files to download
IF %totalRemote% LEQ 0 exit /b 0

:: if files to download, determine which and addup in the BATCH_FTP
for /f "tokens=1-8*" %%a in ('findstr /V /B "d Local ftp" %2') DO (
  IF NOT "%%~i"=="" (
    IF NOT EXIST "%folderLocal%\%%~i" (
      IF DEFINED DEBUG (echo get    "%%~i" | busybox tee -a %LOGFILE%) ELSE echo get    "%%~i" >>%LOGFILE%
      IF NOT DEFINED DRYRUN echo get "%%~i" >>%BATCH_FTP%
      set /A total2get+=1
    ) ELSE (
      REM :: file exist locally, check the remote size %%~e vs local size
      for %%l in ("%folderLocal%\%%~i") do (
        IF "%%~e" NEQ "%%~zl" (
          IF NOT DEFINED DRYRUN echo get "%%~i" >>%BATCH_FTP%
          set /A total2get+=1
        ) ELSE (
          IF DEFINED DEBUG (echo ignore "%%~i" | busybox tee -a %LOGFILE%) ELSE echo ignore "%%~i" >>%LOGFILE%
        )
      )
    )
  )
)
:: exit with CR=number of files to download
exit /b %total2get%
goto :EOF

::##########################################################################
REM type %LOGFTPLIST%
  REM ftp> user kjzz pass
  REM ftp> lcd "S:\GPT\BiasBuster\kjzz\2025"
  REM Local directory now S:\GPT\BiasBuster\kjzz\2025.
  REM ftp> cd /kjzz/2025
  REM ftp> ls -l
  REM drwxr-xr-x    2 ftp      ftp         36864 Sep 13 20:18 00
  REM drwxr-xr-x    2 ftp      ftp         49152 Sep 13 20:18 01
  REM ...
::##########################################################################


::##########################################################################
::##########################################################################
:PUT_BATCH_FTP
set FUNCTION=PUT_BATCH_FTP

::Si l'option -recurse est utilisee alors...
::------------------------------------------
if /I "x%RECURSE%x" == "x-recursex" (
  rem Pour chaque ligne de sous repertoires, mkdir et transfert
  rem ---------------------------------------------------------
  echo ** RECUPERATION sous repertoires...... ** | busybox tee -a %LOGFILE%
  for %%a in ('ffind -type d') do call :Boucle_mkdir_mput_FTP %%a
)
if DEFINED singleFile (
  rem Pas de recursif, envoie 1 seul fichier
  rem ----------------------------------------------------
  call :getModeFromFileExt "%singleFile%"
  echo ** ENVOI de %singleFile%.... ** | busybox tee -a %LOGFILE%
  echo put "%singleFile%" >>%BATCH_FTP%
)
if /I "x%RECURSE%x" == "xx" (
  rem Pas de recursif, on envoie les fichiers seuls
  rem et difference entre bin et ascii pour l'envoi
  rem ----------------------------------------------------
  echo ** RECUPERATION liste des fichiers.... ** | busybox tee -a %LOGFILE%
  ls -lA | tail +2 | busybox grep -v "^d" | awk "{$1=$2=$3=$4=$5=$6=$7=$8=\"\";print \"put\",$0}" >>%BATCH_FTP%
)
goto :EOF

:Boucle_mkdir_mput_FTP
set FUNCTION=Boucle_mkdir_mput_FTP
echo mkdir %*>>%BATCH_FTP%
echo mput %*/* %*>>%BATCH_FTP%
echo bye >>%BATCH_FTP%
echo mkdir %* BATCH_FTP
echo mput %*/* %* BATCH_FTP

goto :EOF
::##########################################################################
::##########################################################################


:INITLOG
set FUNCTION=INITLOG
echo ********************************************** | busybox tee -a %LOGFILE%
IF "%DIRECTION%"=="GET" (echo %DATE% %TIME% GET %SERVER%:%folderRemote% to %folderLocal% | busybox tee -a %LOGFILE%) ELSE echo %DATE% %TIME% PUT %folderLocal%\* to %SERVER%:%folderRemote% | busybox tee -a %LOGFILE%
echo ********************************************** | busybox tee -a %LOGFILE%
goto :EOF


:getModeFromFileExt

set FIC=%~1

findstr /I /X /C:%FIC:~-4,-1% %LISTE_ASCII% >NUL
if %ERRORLEVEL% EQU 0 (
  if "%lastMode%" NEQ "ascii" echo ascii >>%BATCH_FTP%
  set lastMode=ascii
  ) ELSE (
  if "%lastMode%" NEQ "bin" echo bin >>%BATCH_FTP%
  set lastMode=bin
)
goto :EOF


:initBATCH_FTP
set FUNCTION=initBATCH_FTP

setlocal DisableDelayedExpansion

echo user %USER% %PASSWORD%  >%BATCH_FTP%
REM echo -------------initBATCH_FTP-------------- lcd "%folderLocal%"      %BATCH_FTP%
IF NOT DEFINED DRYRUN echo lcd "%folderLocal%"    >>%BATCH_FTP%
REM echo -------------initBATCH_FTP--------------  cd %folderRemote%        %BATCH_FTP%
echo cd %folderRemote%      >>%BATCH_FTP%

goto :EOF


:getFTPspeed LOGFTP VARIABLE MB/KB
set FUNCTION=getFTPspeed

REM ftp: 28835840 bytes received in 4.55Seconds 6330.59Kbytes/sec.

set KbytesPerSec=0
set MBperSec=0
set nbFiles=0
for /f "tokens=7" %%a in ('findstr /C:"Kbytes/sec" %1') DO (
  for /f "tokens=1 delims=." %%r in ("%%a") DO (
    IF "%%r" LEQ "999999" set /A KbytesPerSec+=%%r
    set /A nbFiles+=1
  )
)

IF %KbytesPerSec% GTR 0 set /A MBperSec=KbytesPerSec / 1024 / nbFiles

IF /I "KB"=="KB" (
  set "%~2=%KbytesPerSec%"
  exit /b %KbytesPerSec%
) ELSE (
  set "%~2=%MBperSec%"
  exit /b %MBperSec%
)
goto :EOF


:printR text width variable
:: right alighed
set "col=%BLANKS%%~1"
call set "%~3=%%col:~-%2%%"
goto :EOF

:printL text width variable
:: left alighed
set "col=%~1%BLANKS%"
call set "%~3=%%col:~0,%2%%"
goto :EOF

:ERROR
echo %DATE% %TIME% %FUNCTION% ERROR: %*
pause
exit 1
goto :END

:END
echo ******************* END RC=%RC% ****************** | busybox tee -a %LOGFILE%

set answer=y
set /P answer=delete logs? [%answer%] 
IF /I %answer%==y del /f /q %LOGFTP_root%* %LOGFTP_list%*

exit /b %RC%
