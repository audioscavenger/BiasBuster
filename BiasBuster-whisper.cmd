@echo OFF
pushd %~sdp0

::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
:: This script will trancribe mp3 chunks of 30mn. It accepts:
:: 1. no arguments = opens a prompt
:: 2. a folder = trancribes *.mp3 in that folder
:: 3. 1 or more files.mp3 = trancribes those files
::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
:: This script requires a file named BiasBuster-whisper_custom.cmd
::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
:: this script requires a compiled faster-whisper from https://github.com/guillaumekln/faster-whisper -> https://github.com/SYSTRAN/faster-whisper
:: but actually on windows we use the binaries provided by https://github.com/Purfview/whisper-standalone-win
:: we started with  faster-whisper 0.9.0      small
:: we curently use  Faster-Whisper-XXL r245.2 distil-large-v3
::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
::  Models go under %WhisperFasterPath%\_models\
::  available models for faster-whisper 0.9.0:
::  https://huggingface.co/guillaumekln
::    tiny tiny.en base base.en small small.en medium medium.en large-v1 large-v2
::    for English radio broadcasts, small gives the best results so far; 12 real seconds/s
::  available models for Faster-Whisper-XXL r245.2:
::  https://huggingface.co/Systran  https://huggingface.co/Purfview
::    tiny tiny.en base base.en small small.en medium medium.en large-v1 large-v2 large-v3 large large-v3-turbo turbo distil-large-v2 distil-medium.en distil-small.en distil-large-v3
::    distil-large-v3 currently give best results and is 3x faster then faster-whisper 0.9.0 + small: 46 real seconds/s
::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
:: to compare performance and quality: see :compareSpeed at the bottom of this script
::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
:: what is diarize? supposedly seperate speakers by voice in files that accept it: json
:: what is distile? https://github.com/huggingface/distil-whisper Distil-Whisper is a distilled version of Whisper for English speech recognition that is 6 times faster, 49% smaller
::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::

:init
set author=AudioscavengeR

:defaults
set LOG="%~sdpn0.log"
set busybox=
set process_folder=
set textsToImport=

set WhisperFasterPath=E:\GPT\Faster-Whisper-XXL
set WhisperBin=faster-whisper-xxl.exe
set existingModels=tiny tiny.en base base.en small small.en medium medium.en large-v1 large-v2 large-v3 large large-v3-turbo turbo distil-large-v2 distil-medium.en distil-small.en distil-large-v3

:: Python path. I recommend using miniconda3 or similar
set PythonPath=E:\users\eric\AppData\Local\Microsoft\WindowsApps
:: model small gives the best results for radio broadcasts, but medium is recommended
:: latest large-v3-turbo seems the best since 2025
set model=large-v3-turbo
:: delete mp3 processed
set deleteMp3=n
:: delete logs
set deleteLogs=y
:: do not reprocess same mp3
set reprocess=n
:: import text files created
set import=y
:: build the html schedule page at the end, and calculate misInformation values
set html=y
set misInfo=y
set language=en

set WhisperOptions=


:prechecks
call :loadCustomValues
IF NOT EXIST "%WhisperFasterPath%\"  echo ERROR: update WhisperFasterPath in %~n0_custom.cmd & pause & exit 1
IF NOT EXIST "%PythonPath%\"         echo ERROR: update PythonPath in %~n0_custom.cmd & pause & exit 1

:: activate venv if any, silent fail otherwise
call %PythonPath%\activate 2>NUL || call %PythonPath%\environment 2>NUL

where busybox.exe >NUL 2>&1 && set busybox=busybox.exe

set models=
for /f %%a in ('dir /b /od "%WhisperFasterPath%\_models\faster-whisper-*"') DO (
  for /f "tokens=3 delims=-" %%A in ("%%a") DO call set "models=%%models%% %%A"
)

IF NOT DEFINED models (
  echo WARNING: no models found under %WhisperFasterPath%\_models
  echo If it's the first time you run this batch, that's normal. If not, that's an error.
  echo:
  set models=%existingModels%
)


::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
:main
title BiasBuster: transcribe sounds to text with Whisper-Faster
set PATH=%WhisperFasterPath%;%PythonPath%;%PATH%

IF "%~1"=="" call :USAGE
echo WhisperBin:          %WhisperBin%
echo existingModels:      %existingModels%

echo availableModels:    %models%
set /P     model=model?              [%model%] 
set /P deleteMp3=deleteMp3 after?    [%deleteMp3%] 
set /P reprocess=reprocess existing? [%reprocess%] 
echo IF EXIST "%~1\*.mp3" set /P      html=generate html?      [%html%] 
IF EXIST "%~1\*.mp3" set /P      html=generate html?      [%html%] 

if /I NOT "%html%"=="y" (
  set /P    import=import texts?       [%import%] 
)

if /I "%html%"=="y" set misInfo=y
IF /I "%reprocess%"=="y" set force=--force

REM no arguments? open a command prompt
IF     "%~1"=="" cmd /k && exit /b 0

IF EXIST "%~1\*.mp3" (
  set "process_folder=%~1"
  call :process_folder %1
) ELSE (
  set "process_folder=%~sdp1"
  IF /I "%~x1"==".mp3" call :process_files %*
)

call :import "%process_folder%"

goto :end
::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::


:process_folder folder
:: folder was passed

set week=%~n1
pushd %1\..
set year=%CD:~-4%
popd
set htmlGen=--html %year%/%week% --autoGenerate
set misInfoGen=--gettext year=%year%+week=%week% --misInformation --noMerge


echo mkdir "%~1\done"
mkdir "%~1\done"

:: first, address reprocess by deleting processed files, in case the batch was interrupted for instance
for %%a in ("%~1\*.mp3") DO (
  IF EXIST "%%~sdpna.text" (
    IF /I "%reprocess%"=="y" (
      call :process %%a && call :post_process %%a
    )
  ) ELSE (
    call :process %%a && call :post_process %%a
  )
)


:process_files files

REM :: short list of files.mp3 was passed
for %%a in (%*) DO (
  IF /I "%%~xa"==".mp3" (
    IF EXIST "%%~sdpna.text" (
      IF /I "%reprocess%"=="y" (
        call :process %%a && call :post_process %%a && call set textsToImport=%textsToImport% "%%~sdpna.text"
      )
    ) ELSE (
      call :process %%a && call :post_process %%a && call set textsToImport=%textsToImport% "%%~sdpna.text"
    )
  )
)
goto :EOF


:process file
:: TODO: 
IF DEFINED busybox (
  echo busybox time %WhisperBin% %1 -pp --language=%language% --model %model% --output_format=all --device=cuda --output_dir %%~sdp1 | busybox tee -a %LOG%
  busybox time %WhisperBin% %1 --language en --model %model% --output_format=all --device=cuda --output_dir %%~sdp1 2>"%%~a.%model%.log" && IF /I "%deleteMp3%"=="y" del /q "%%~a"
) ELSE (
  echo %WhisperBin% %1 -pp --language=%language% --model %model% --output_format=all --device=cuda --output_dir %%~sdp1 >>%LOG%
  echo %WhisperBin% %1 -pp --language=%language% --model %model% --output_format=all --device=cuda --output_dir %%~sdp1
  %WhisperBin% %1 -pp --language=%language% --model %model% --output_format=all --device=cuda --output_dir %%~sdp1 2>"%%~a.%model%.log" && IF /I "%deleteMp3%"=="y" del /q "%%~a"
)

goto :EOF


:post_process file
IF /I "%deleteMp3%"=="y" (
  echo deleting %1 1>&2
  del /f /q %1
) ELSE (
  echo move /y %1 "%%~sdp1\done\%%~nx1" 1>&2
  move /y %1 "%%~sdp1\done\%%~nx1" 1>&2
)
goto :EOF


:import process_folder
if /I NOT "%import%"=="y" (
  echo:
  echo IMPORT DISABLED!
  echo to import:                 python KJZZ-db.py --import --folder "%~1"
  echo to import + generate html: python KJZZ-db.py --import --folder "%~1" --html %year%/%week% --autoGenerate
  echo to       generate misInfo: python KJZZ-db.py --gettext year=%year%+week=%week% --misInformation --noMerge
  goto :EOF
)

IF EXIST "%~1\*.text" (
  REM :: everything went fine, we have transcripts of the mp3 and it's a folder
  REM so we move the mp3 back to their place
  REM any thing can go wrong with the python loader, so we don't want to let the user with stuff to move around manually
  
  IF NOT DEFINED textsToImport (
    echo moving done\*.mp3 back to ..\
    move /y "%~1\done\*.mp3" "%~1\" >NUL 2>&1 && rd /Q "%~1\done"
  )
  
  IF /I "%deleteLogs%"=="y" (
    echo deleting "%~1\*.log"
    del /f /q "%~1\*.log"
  )

  IF DEFINED textsToImport (
    for %%t in (%textsToImport%) DO (
      echo python KJZZ-db.py --import --text %%t %force%
      python KJZZ-db.py --import --text %%t %force%
    )
  ) ELSE (
    echo python KJZZ-db.py --import --folder %1 %force%
    python KJZZ-db.py --import --folder %1 %force%

    IF /I "%misInfo%"=="y" (
      echo python KJZZ-db.py %misInfoGen% %force%
      python KJZZ-db.py %misInfoGen% %force%
    )
    IF /I "%html%"=="y" (
      echo python KJZZ-db.py %htmlGen% %force%
      python KJZZ-db.py %htmlGen% %force%
    )
  )
)

goto :EOF


:::::::::::::::::::::::::::::::::::::::::::::: functions
:USAGE
nvidia-smi

echo   python KJZZ-db.py --import --folder kjzz\43
echo   python KJZZ-db.py --query title
echo   python KJZZ-db.py --query chunkLast10 -p
echo   python KJZZ-db.py --gettext chunk="KJZZ_2023-10-13_Fri_1700-1730_All Things Considered" -v --wordCloud
echo   python KJZZ-db.py --gettext title="All Things Considered" -v --wordCloud
echo   python KJZZ-db.py --gettext title="All Things Considered" -v --wordCloud
echo   python KJZZ-db.py --gettext title="BBC Newshour" -v --wordCloud
echo   python KJZZ-db.py --gettext title="BBC World Business Report" -v --wordCloud
echo   python KJZZ-db.py --gettext title="BBC World Service" -v --wordCloud
echo   python KJZZ-db.py --gettext title="Fresh Air" -v --wordCloud
echo   python KJZZ-db.py --gettext title="Here and Now" -v --wordCloud
echo   python KJZZ-db.py --gettext title="Marketplace" -v --wordCloud
echo   python KJZZ-db.py --gettext title="Morning Edition" -v --wordCloud
echo   python KJZZ-db.py --gettext title="The Show" -v --wordCloud
echo   python KJZZ-db.py --gettext year=2023+week=42+Day=Mon+title="The Show" -v --wordCloud --stopLevel 3
echo   python KJZZ-db.py --gettext year=2023+week=42+Day=Mon+title="All Things Considered" --wordCloud --stopLevel 3 --show
echo   python KJZZ-db.py --gettext year=2023+week=42 --wordCloud --stopLevel 3 --show --max_words=10000
echo   python KJZZ-db.py --gettext year=2023+week=44 --wordCloud --stopLevel 3 --show --max_words=1000 --inputStopWordsFiles data\stopWords.ranks.nl.uniq.txt --inputStopWordsFiles data\stopWords.Wordlist-Adjectives-All.txt
echo   python KJZZ-db.py --gettext year=2023+week=43+title="TED Radio Hour" --wordCloud --stopLevel 3 --show --max_words=1000 --inputStopWordsFiles data\stopWords.ranks.nl.uniq.txt --inputStopWordsFiles data\stopWords.Wordlist-Adjectives-All.txt
echo   python KJZZ-db.py --gettext year=2023+week=42+title="Freakonomics" --misInformation --show
echo   python KJZZ-db.py --gettext year=2023+week=42+title="Morning Edition"+Day=Mon --misInformation --graphs pie,bar --show
echo   python KJZZ-db.py --gettext year=2023+week=46+title="Morning Edition"+Day=Mon --misInformation --show
echo   python KJZZ-db.py --gettext year=2023+week=48+title="The Pulse" --wordCloud
echo   python KJZZ-db.py --html 42 --byChunk
echo   python KJZZ-db.py --rebuildThumbnails 41
REM    for /l %a in (42,1,48) DO @python KJZZ-db.py --rebuildThumbnails %a
echo   python KJZZ-db.py --gettext week=43+title="TED Radio Hour"+Day=Sun --wordCloud  --useJpeg --jpegQuality 50 --stopLevel 3 --show --max_words=1000 --inputStopWordsFiles data\stopWords.ranks.nl.uniq.txt --inputStopWordsFiles data\stopWords.Wordlist-Adjectives-All.txt

REM (re)generate all thumbnails for week 42 manually:
REM for /f "tokens=*" %t in ('python KJZZ-db.py -q title -p') DO (for %d in (Mon Tue Wed Thu Fri Sat Sun) DO @python KJZZ-db.py -g week=42+title=%t+Day=%d --wordCloud --stopLevel 3 --max_words=1000 --inputStopWordsFiles data\stopWords.ranks.nl.uniq.txt --inputStopWordsFiles data\stopWords.Wordlist-Adjectives-All.txt --output kjzz)
REM (re)generate all thumbnails for week 42 automatically along with an html page:
echo python KJZZ-db.py --html 42 --autoGenerate --inputStopWordsFiles data\stopWords.ranks.nl.uniq.txt --inputStopWordsFiles data\stopWords.Wordlist-Adjectives-All.txt
REM (re)generate all wordClouds and html for some weeks:
REM for /l %a in (40,1,48) DO @python KJZZ-db.py --html %a --autoGenerate --inputStopWordsFiles data\stopWords.ranks.nl.uniq.txt --inputStopWordsFiles data\stopWords.Wordlist-Adjectives-All.txt

REM REimport + REgenerate all misInfo values + regenerate html:
echo for /l %a in (40,1,48) DO @python KJZZ-db.py --import --folder kjzz\%a --force --gettext week=%a --misInformation --noMerge --noPics
echo for /l %a in (40,1,48) DO @python KJZZ-db.py --html %a

cmd /k
exit 99
goto :EOF


:loadCustomValues
IF EXIST %~n0_custom.cmd (
  call %~n0_custom.cmd
) ELSE (
  echo ::::::::::::::::::::::::::::::::::::::::::::::::::::::::>>%~n0_custom.cmd
  echo :: update the path where you installed Whisper-Faster ::>>%~n0_custom.cmd
  echo ::         DO NOT add double quotes anywhere          ::>>%~n0_custom.cmd
  echo ::::::::::::::::::::::::::::::::::::::::::::::::::::::::>>%~n0_custom.cmd
  echo set WhisperFasterPath=%WhisperFasterPath%>>%~n0_custom.cmd
  echo set WhisperBin=%WhisperBin%>>%~n0_custom.cmd
  echo :: Python path. I recommend using miniconda3 or similar>>%~n0_custom.cmd
  echo set PythonPath=%PythonPath%>>%~n0_custom.cmd
  echo :: model small gives the best results for radio broadcasts, but medium is recommended>>%~n0_custom.cmd
  echo :: latest distil-large-v3 seems the best as of early 2025>>%~n0_custom.cmd
  echo set model=%model%>>%~n0_custom.cmd
  echo :: delete mp3 processed>>%~n0_custom.cmd
  echo set deleteMp3=%deleteMp3%>>%~n0_custom.cmd
  echo :: delete logs>>%~n0_custom.cmd
  echo set deleteLogs=%deleteLogs%>>%~n0_custom.cmd
  echo :: do not reprocess same mp3>>%~n0_custom.cmd
  echo set reprocess=%reprocess%>>%~n0_custom.cmd
  echo :: import text files created>>%~n0_custom.cmd
  echo set import=%import%>>%~n0_custom.cmd
  echo :: build the html schedule page at the end, and calculate misInformation values>>%~n0_custom.cmd
  echo set html=%html%>>%~n0_custom.cmd
  echo set misInfo=%misInfo%>>%~n0_custom.cmd
  echo set language=%language%>>%~n0_custom.cmd
  echo ::::::::::::::::::::::::::::::::::::::::::::::::::::::::>>%~n0_custom.cmd
  
  echo Now edit this file: %~n0_custom.cmd
  echo And set the correct values for WhisperFasterPath and PythonPath
  echo:
  type %~n0_custom.cmd
  notepad %~n0_custom.cmd
  pause
  exit
)
goto :EOF


REM :::::::::::::::::::::::::::::::::::::::::::::::::::: THE END ::::::::::::::::::::::::::::::::::::::::::::::::::::
:end
timeout /t 10
exit /b 0
REM :::::::::::::::::::::::::::::::::::::::::::::::::::: THE END ::::::::::::::::::::::::::::::::::::::::::::::::::::
REM ::                                the below is just debug commands to play with









REM :compareSpeed
REM set compareFolder=E:\GPT\BiasBuster\assets\compare
REM set compareFile=KJZZ_2023-10-08_Sun_2300-2330_BBC World Service
REM pushd %compareFolder%

 REM :: 2024 - E:\GPT\Whisper-Faster\_models\
REM :: set existingModels=tiny tiny.en base base.en small small.en medium medium.en large-v1 large-v2
REM set WhisperFasterPath=E:\GPT\Whisper-Faster
REM set WhisperBin=whisper-faster.exe
REM REM 97 seconds  small
REM busybox time whisper-faster.exe     "%compareFile%.mp3" --language en --model small --output_format all --device cuda --output_dir small-wf-0.9.0
REM REM 86 seconds  small.en
REM busybox time whisper-faster.exe     "%compareFile%.mp3" --language en --model small.en --output_format all --device cuda --output_dir small.en-wf-0.9.0
REM REM 169 seconds medium
REM busybox time whisper-faster.exe     "%compareFile%.mp3" --language en --model medium --output_format all --device cuda --output_dir medium-wf-0.9.0
REM REM 145 seconds medium.en
REM busybox time whisper-faster.exe     "%compareFile%.mp3" --language en --model medium.en --output_format all --device cuda --output_dir medium.en-wf-0.9.0

REM :: 2025 - E:\GPT\Faster-Whisper-XXL\_models\
REM :: set existingModels=tiny tiny.en base base.en small small.en medium medium.en large-v1 large-v2 large-v3 large large-v3-turbo turbo distil-large-v2 distil-medium.en distil-small.en distil-large-v3
REM set WhisperFasterPath=E:\GPT\Faster-Whisper-XXL
REM set WhisperBin=faster-whisper-xxl.exe
REM REM 96 seconds small
REM busybox time faster-whisper-xxl.exe "%compareFile%.mp3" -pp --language en --model small --output_format all --device cuda --check_files --output_dir small-fw-xxl-1.1.0
REM REM 168 seconds medium
REM busybox time faster-whisper-xxl.exe "%compareFile%.mp3" -pp --language en --model medium --output_format all --device cuda --check_files --output_dir medium-fw-xxl-1.1.0
REM REM 65 seconds turbo = large-v3-turbo Note: 'large-v3' model may produce worse results than 'large-v2'!
REM busybox time faster-whisper-xxl.exe "%compareFile%.mp3" -pp --language en --model turbo --output_format all --device cuda --check_files --output_dir turbo-fw-xxl-1.1.0
REM REM 48 seconds 
REM busybox time faster-whisper-xxl.exe "%compareFile%.mp3" -pp --language en --model distil-large-v3 --output_format all --device cuda --check_files --output_dir distil-large-v3-fw-xxl-1.1.0


REM :: 1. join all lines and split by sentence
REM for %a in (small-wf-0.9.0 small-fw-xxl-1.1.0 medium-fw-xxl-1.1.0 turbo-fw-xxl-1.1.0 distil-large-v3-fw-xxl-1.1.0) DO (
  REM type "%a\%compareFile%.text" | busybox tr "\r\n" " " | busybox sed -r -e "s/\s+/ /g" -e "s/\. /\.\r\n/g" -e "s/(U\.N\.|U\.S\.A\.|U\.S\.|U\.K\.|Mr\.)\r\n/\1 /g" >%a.text
REM )

REM 1. small-wf-0.9.0 vs small-fw-xxl-1.1.0
REM xxl: much better punctuation with much more commas, and correct spelling of acronyms: UN vs U.N. etc
REM xxl: very few sentences missing
REM 0.9.0 miss many starting sentence words such as So, Do, etc
REM This is a no-brainer, switch to small-fw-xxl-1.1.0

REM 2. small-fw-xxl-1.1.0 vs medium-fw-xxl-1.1.0
REM missing acronyms improvements from small, I do not trust it. Plus it's 2x slower.
REM Can be discarded

REM 3. small-fw-xxl-1.1.0 vs turbo-fw-xxl-1.1.0
REM they are very similar, but:
REM - turbo hallucinates and added all these sentences at the end of the program, while only speechless music was playing:
  REM We'll be right back in the story.
  REM I'll see you.
  REM Thanks.
  REM And this is the first sentence.
REM - turbo misses long sentences replaced by ...

REM 4. small-fw-xxl-1.1.0 vs  distil-large-v3-fw-xxl-1.1.0
REM - distil also lost the acronyms correct spelling
REM - aside from being 2x faster then small, it makes similar mistakes
REM - especially with forgein speakers with thick accent
REM - distil looks better overall but I am biased by the 2x speed improvement.



faster-whisper-xxl.exe --help
usage: faster-whisper-xxl.exe [-h] [--model MODEL] [--model_dir MODEL_DIR] [--device DEVICE] [--output_dir OUTPUT_DIR] [--output_format [{json,lrc,txt,text,vtt,srt,tsv,all} ...]]
                              [--compute_type {default,auto,int8,int8_float16,int8_float32,int8_bfloat16,int16,float16,float32,bfloat16}] [--verbose VERBOSE] [--task {transcribe,translate}]
                              [--language {af,am,ar,as,az,ba,be,bg,bn,bo,br,bs,ca,cs,cy,da,de,el,en,es,et,eu,fa,fi,fo,fr,gl,gu,ha,haw,he,hi,hr,ht,hu,hy,id,is,it,ja,jw,ka,kk,km,kn,ko,la,lb,ln,lo,lt,lv,mg,mi,mk,ml,mn,mr,ms,mt,my,ne,nl,nn,no,oc,pa,pl,ps,pt,ro,ru,sa,sd,si,sk,sl,sn,so,sq,sr,su,sv,sw,ta,te,tg,th,tk,tl,tr,tt,uk,ur,uz,vi,yi,yo,yue,zh,Afrikaans,Albanian,Amharic,Arabic,Armenian,Assamese,Azerbaijani,Bashkir,Basque,Belarusian,Bengali,Bosnian,Breton,Bulgarian,Burmese,Cantonese,Castilian,Catalan,Chinese,Croatian,Czech,Danish,Dutch,English,Estonian,Faroese,Finnish,Flemish,French,Galician,Georgian,German,Greek,Gujarati,Haitian,Haitian Creole,Hausa,Hawaiian,Hebrew,Hindi,Hungarian,Icelandic,Indonesian,Italian,Japanese,Javanese,Kannada,Kazakh,Khmer,Korean,Lao,Latin,Latvian,Letzeburgesch,Lingala,Lithuanian,Luxembourgish,Macedonian,Malagasy,Malay,Malayalam,Maltese,Mandarin,Maori,Marathi,Moldavian,Moldovan,Mongolian,Myanmar,Nepali,Norwegian,Nynorsk,Occitan,Panjabi,Pashto,Persian,Polish,Portuguese,Punjabi,Pushto,Romanian,Russian,Sanskrit,Serbian,Shona,Sindhi,Sinhala,Sinhalese,Slovak,Slovenian,Somali,Spanish,Sundanese,Swahili,Swedish,Tagalog,Tajik,Tamil,Tatar,Telugu,Thai,Tibetan,Turkish,Turkmen,Ukrainian,Urdu,Uzbek,Valencian,Vietnamese,Welsh,Yiddish,Yoruba}]
                              [--language_detection_threshold LANGUAGE_DETECTION_THRESHOLD] [--language_detection_segments LANGUAGE_DETECTION_SEGMENTS] [--temperature TEMPERATURE] [--best_of BEST_OF] [--beam_size BEAM_SIZE]
                              [--patience PATIENCE] [--length_penalty LENGTH_PENALTY] [--repetition_penalty REPETITION_PENALTY] [--no_repeat_ngram_size NO_REPEAT_NGRAM_SIZE] [--suppress_blank SUPPRESS_BLANK]
                              [--suppress_tokens SUPPRESS_TOKENS] [--initial_prompt INITIAL_PROMPT] [--prefix PREFIX] [--condition_on_previous_text CONDITION_ON_PREVIOUS_TEXT] [--prompt_reset_on_temperature PROMPT_RESET_ON_TEMPERATURE]
                              [--without_timestamps WITHOUT_TIMESTAMPS] [--max_initial_timestamp MAX_INITIAL_TIMESTAMP] [--temperature_increment_on_fallback TEMPERATURE_INCREMENT_ON_FALLBACK]
                              [--compression_ratio_threshold COMPRESSION_RATIO_THRESHOLD] [--logprob_threshold LOGPROB_THRESHOLD] [--no_speech_threshold NO_SPEECH_THRESHOLD] [--word_timestamps WORD_TIMESTAMPS]
                              [--highlight_words HIGHLIGHT_WORDS] [--prepend_punctuations PREPEND_PUNCTUATIONS] [--append_punctuations APPEND_PUNCTUATIONS] [--threads THREADS] [--version] [--vad_filter VAD_FILTER]
                              [--vad_threshold VAD_THRESHOLD] [--vad_min_speech_duration_ms VAD_MIN_SPEECH_DURATION_MS] [--vad_max_speech_duration_s VAD_MAX_SPEECH_DURATION_S] [--vad_min_silence_duration_ms VAD_MIN_SILENCE_DURATION_MS]
                              [--vad_speech_pad_ms VAD_SPEECH_PAD_MS] [--vad_window_size_samples VAD_WINDOW_SIZE_SAMPLES]
                              [--vad_method {silero_v4_fw,silero_v5_fw,silero_v3,silero_v4,silero_v5,pyannote_v3,pyannote_onnx_v3,auditok,webrtc}] [--vad_dump] [--vad_dump_aud] [--vad_device VAD_DEVICE]
                              [--hallucination_silence_threshold HALLUCINATION_SILENCE_THRESHOLD] [--hallucination_silence_th_temp {0.0,0.2,0.5,0.8,1.0}] [--clip_timestamps CLIP_TIMESTAMPS] [--max_new_tokens MAX_NEW_TOKENS]
                              [--chunk_length CHUNK_LENGTH] [--hotwords HOTWORDS] [--batched] [--batch_size BATCH_SIZE] [--multilingual MULTILINGUAL] [--model_preload MODEL_PRELOAD] [--batch_recursive] [--beep_off] [--skip]
                              [--checkcuda] [--print_progress] [--postfix] [--check_files] [--alt_writer_off] [--ignore_dupe_prompt IGNORE_DUPE_PROMPT] [--hallucinations_list_off] [--v3_offsets_off] [--reprompt REPROMPT]
                              [--prompt_reset_on_no_end {0,1,2}] [--rehot] [--unmerged] [--japanese {blend,kanji,hiragana,katakana}] [--one_word {0,1,2}] [--sentence] [--standard] [--standard_asia] [--max_comma MAX_COMMA]
                              [--max_comma_cent {20,30,40,50,60,70,80,90,100}] [--max_gap MAX_GAP] [--max_line_width MAX_LINE_WIDTH] [--max_line_count MAX_LINE_COUNT] [--min_dist_to_end {0,4,5,6,7,8,9,10,11,12}] [--ff_dump]
                              [--ff_track {1,2,3,4,5,6}] [--ff_fc] [--ff_lc] [--ff_invert] [--ff_mp3] [--ff_sync] [--ff_rnndn_sh] [--ff_rnndn_xiph] [--ff_fftdn [0 - 97]] [--ff_tempo [0.5 - 2.0]] [--ff_gate] [--ff_speechnorm]
                              [--ff_loudnorm] [--ff_silence_suppress noise duration] [--ff_lowhighpass] [--ff_vocal_extract {mdx_kim2}] [--mdx_chunk MDX_CHUNK] [--voc_device VOC_DEVICE]
                              [--diarize {pyannote_v3.0,pyannote_v3.1,reverb_v1,reverb_v2}] [--diarize_device DIARIZE_DEVICE] [--diarize_threads DIARIZE_THREADS] [--diarize_dump] [--speaker SPEAKER] [--num_speakers NUM_SPEAKERS]
                              [--min_speakers MIN_SPEAKERS] [--max_speakers MAX_SPEAKERS] [--diarize_ff DIARIZE_FF] [--return_embeddings] [--diarize_only]
                              audio [audio ...]

positional arguments:
  audio                 audio file(s). You can enter a file wildcard, filelist (txt. m3u, m3u8, lst) or directory to do batch processing. Note: non-media files in list or directory are filtered out by extension.

options:
  -h, --help            show this help message and exit
  --model MODEL, -m MODEL
                        name of the Whisper model to use (default: medium)
  --model_dir MODEL_DIR
                        the path to save model files; uses E:\GPT\transcribe\Faster-Whisper-XXL\_models by default (default: None)
  --device DEVICE, -d DEVICE
                        Device to use. Default is 'cuda' if CUDA device is detected, else is 'cpu'. If CUDA GPU is a second device then set 'cuda:1'. (default: cuda)
  --output_dir OUTPUT_DIR, -o OUTPUT_DIR
                        directory to save the outputs. By default the same folder where the executable file is or where media file is if --batch_recursive=True. '.'- sets to the current folder. 'source' - sets to where media file is.
                        (default: default)
  --output_format [{json,lrc,txt,text,vtt,srt,tsv,all} ...], -f [{json,lrc,txt,text,vtt,srt,tsv,all} ...]
                        Format(s) of the output file; specify multiple formats separated by spaces. Note: dont add audio after this arg. (default: ['srt'])
  --compute_type {default,auto,int8,int8_float16,int8_float32,int8_bfloat16,int16,float16,float32,bfloat16}, -ct {default,auto,int8,int8_float16,int8_float32,int8_bfloat16,int16,float16,float32,bfloat16}
                        Type of quantization to use (see https://opennmt.net/CTranslate2/quantization.html). (default: auto)
  --verbose VERBOSE, -v VERBOSE
                        whether to print out debug messages (default: False)
  --task {transcribe,translate}
                        whether to perform X->X speech recognition ('transcribe') or X->English translation ('translate') (default: transcribe)
  --language {af,am,ar,as,az,ba,be,bg,bn,bo,br,bs,ca,cs,cy,da,de,el,en,es,et,eu,fa,fi,fo,fr,gl,gu,ha,haw,he,hi,hr,ht,hu,hy,id,is,it,ja,jw,ka,kk,km,kn,ko,la,lb,ln,lo,lt,lv,mg,mi,mk,ml,mn,mr,ms,mt,my,ne,nl,nn,no,oc,pa,pl,ps,pt,ro,ru,sa,sd,si,sk,sl,sn,so,sq,sr,su,sv,sw,ta,te,tg,th,tk,tl,tr,tt,uk,ur,uz,vi,yi,yo,yue,zh,Afrikaans,Albanian,Amharic,Arabic,Armenian,Assamese,Azerbaijani,Bashkir,Basque,Belarusian,Bengali,Bosnian,Breton,Bulgarian,Burmese,Cantonese,Castilian,Catalan,Chinese,Croatian,Czech,Danish,Dutch,English,Estonian,Faroese,Finnish,Flemish,French,Galician,Georgian,German,Greek,Gujarati,Haitian,Haitian Creole,Hausa,Hawaiian,Hebrew,Hindi,Hungarian,Icelandic,Indonesian,Italian,Japanese,Javanese,Kannada,Kazakh,Khmer,Korean,Lao,Latin,Latvian,Letzeburgesch,Lingala,Lithuanian,Luxembourgish,Macedonian,Malagasy,Malay,Malayalam,Maltese,Mandarin,Maori,Marathi,Moldavian,Moldovan,Mongolian,Myanmar,Nepali,Norwegian,Nynorsk,Occitan,Panjabi,Pashto,Persian,Polish,Portuguese,Punjabi,Pushto,Romanian,Russian,Sanskrit,Serbian,Shona,Sindhi,Sinhala,Sinhalese,Slovak,Slovenian,Somali,Spanish,Sundanese,Swahili,Swedish,Tagalog,Tajik,Tamil,Tatar,Telugu,Thai,Tibetan,Turkish,Turkmen,Ukrainian,Urdu,Uzbek,Valencian,Vietnamese,Welsh,Yiddish,Yoruba}, -l {af,am,ar,as,az,ba,be,bg,bn,bo,br,bs,ca,cs,cy,da,de,el,en,es,et,eu,fa,fi,fo,fr,gl,gu,ha,haw,he,hi,hr,ht,hu,hy,id,is,it,ja,jw,ka,kk,km,kn,ko,la,lb,ln,lo,lt,lv,mg,mi,mk,ml,mn,mr,ms,mt,my,ne,nl,nn,no,oc,pa,pl,ps,pt,ro,ru,sa,sd,si,sk,sl,sn,so,sq,sr,su,sv,sw,ta,te,tg,th,tk,tl,tr,tt,uk,ur,uz,vi,yi,yo,yue,zh,Afrikaans,Albanian,Amharic,Arabic,Armenian,Assamese,Azerbaijani,Bashkir,Basque,Belarusian,Bengali,Bosnian,Breton,Bulgarian,Burmese,Cantonese,Castilian,Catalan,Chinese,Croatian,Czech,Danish,Dutch,English,Estonian,Faroese,Finnish,Flemish,French,Galician,Georgian,German,Greek,Gujarati,Haitian,Haitian Creole,Hausa,Hawaiian,Hebrew,Hindi,Hungarian,Icelandic,Indonesian,Italian,Japanese,Javanese,Kannada,Kazakh,Khmer,Korean,Lao,Latin,Latvian,Letzeburgesch,Lingala,Lithuanian,Luxembourgish,Macedonian,Malagasy,Malay,Malayalam,Maltese,Mandarin,Maori,Marathi,Moldavian,Moldovan,Mongolian,Myanmar,Nepali,Norwegian,Nynorsk,Occitan,Panjabi,Pashto,Persian,Polish,Portuguese,Punjabi,Pushto,Romanian,Russian,Sanskrit,Serbian,Shona,Sindhi,Sinhala,Sinhalese,Slovak,Slovenian,Somali,Spanish,Sundanese,Swahili,Swedish,Tagalog,Tajik,Tamil,Tatar,Telugu,Thai,Tibetan,Turkish,Turkmen,Ukrainian,Urdu,Uzbek,Valencian,Vietnamese,Welsh,Yiddish,Yoruba}
                        language spoken in the audio, specify None to perform language detection (default: None)
  --language_detection_threshold LANGUAGE_DETECTION_THRESHOLD, -ldt LANGUAGE_DETECTION_THRESHOLD
                        If the maximum probability of the language tokens is higher than this value, the language is detected. (default: 0.5)
  --language_detection_segments LANGUAGE_DETECTION_SEGMENTS, -lds LANGUAGE_DETECTION_SEGMENTS
                        Number of segments/chunks to consider for the language detection. (default: 1)
  --temperature TEMPERATURE
                        temperature to use for sampling (default: 0)
  --best_of BEST_OF, -bo BEST_OF
                        number of candidates when sampling with non-zero temperature (default: 5)
  --beam_size BEAM_SIZE, -bs BEAM_SIZE
                        number of beams in beam search, only applicable when temperature is zero (default: 5)
  --patience PATIENCE, -p PATIENCE
                        optional patience value to use in beam decoding, as in https://arxiv.org/abs/2204.05424, the default (1.0) is equivalent to conventional beam search (default: 2.0)
  --length_penalty LENGTH_PENALTY
                        optional token length penalty coefficient (alpha) as in https://arxiv.org/abs/1609.08144, uses simple length normalization by default (default: 1.0)
  --repetition_penalty REPETITION_PENALTY
                        Penalty applied to the score of previously generated tokens (set > 1.0 to penalize). (default: 1.0)
  --no_repeat_ngram_size NO_REPEAT_NGRAM_SIZE
                        Prevent repetitions of ngrams with this size (set 0 to disable). (default: 0)
  --suppress_blank SUPPRESS_BLANK
                        Suppress blank outputs at the beginning of the sampling. (default: True)
  --suppress_tokens SUPPRESS_TOKENS
                        comma-separated list of token ids to suppress during sampling; '-1' will suppress most special characters except common punctuations. `None` - will pass empty list. (default: -1)
  --initial_prompt INITIAL_PROMPT, -prompt INITIAL_PROMPT
                        optional text to provide context as a prompt for the first window. Use 'None' to disable it. Note: 'auto' and 'default' are experimental ~universal prompt presets, if task=transcribe then they work only if
                        --language is set. (default: auto)
  --prefix PREFIX       Optional text to provide as a prefix for the first window. A partial transcription for the current audio input. (default: None)
  --condition_on_previous_text CONDITION_ON_PREVIOUS_TEXT, -condition CONDITION_ON_PREVIOUS_TEXT
                        if True, provide the previous output of the model as a prompt for the next window; disabling may make the text inconsistent across windows, but the model becomes less prone to getting stuck in a failure loop. If
                        disabled then you may want to disable --reprompt too. (default: True)
  --prompt_reset_on_temperature PROMPT_RESET_ON_TEMPERATURE
                        Resets prompt if temperature is above this value. Arg has effect only if condition_on_previous_text is True. (default: 0.5)
  --without_timestamps WITHOUT_TIMESTAMPS
                        Use <|notimestamps|> to sample text tokens only. For audios shorter than 30s. (default: None)
  --max_initial_timestamp MAX_INITIAL_TIMESTAMP
                        The initial timestamp cannot be later than this. (default: 1.0)
  --temperature_increment_on_fallback TEMPERATURE_INCREMENT_ON_FALLBACK, -fallback TEMPERATURE_INCREMENT_ON_FALLBACK
                        temperature to increase when falling back when the decoding fails to meet either of the thresholds below. To disable fallback set it to 'None'. (default: 0.2)
  --compression_ratio_threshold COMPRESSION_RATIO_THRESHOLD
                        if the gzip compression ratio is higher than this value, treat the decoding as failed (default: 2.4)
  --logprob_threshold LOGPROB_THRESHOLD
                        if the average log probability is lower than this value, treat the decoding as failed (default: -1.0)
  --no_speech_threshold NO_SPEECH_THRESHOLD
                        if the probability of the <|nospeech|> token is higher than this value AND the decoding has failed due to 'logprob_threshold', consider the segment as silence (default: 0.6)
  --word_timestamps WORD_TIMESTAMPS, -wt WORD_TIMESTAMPS
                        Extract word-level timestamps and refine the results based on them (default: True)
  --highlight_words HIGHLIGHT_WORDS, -hw HIGHLIGHT_WORDS
                        underline each word as it is spoken AKA karaoke in srt and vtt output formats. Note: it has no effect with --sentence (default: False)
  --prepend_punctuations PREPEND_PUNCTUATIONS
                        if word_timestamps is True, merge these punctuation symbols with the next word (default: "'“¿([{-)
  --append_punctuations APPEND_PUNCTUATIONS
                        if word_timestamps is True, merge these punctuation symbols with the previous word (default: "'.。,，!！?？:：”)]}、)
  --threads THREADS     Number of threads used for CPU inference; By default number of the real cores but no more that 4 (default: 0)
  --version             Show Faster-Whisper's version number
  --vad_filter VAD_FILTER, -vad VAD_FILTER
                        Enable the voice activity detection (VAD) to filter out parts of the audio without speech. (default: True)
  --vad_threshold VAD_THRESHOLD
                        Probabilities above this value are considered as speech. (default: 0.45)
  --vad_min_speech_duration_ms VAD_MIN_SPEECH_DURATION_MS
                        Final speech chunks shorter min_speech_duration_ms are thrown out. (default: 250)
  --vad_max_speech_duration_s VAD_MAX_SPEECH_DURATION_S
                        Maximum duration of speech chunks in seconds. Longer will be split at the timestamp of the last silence. (default: None)
  --vad_min_silence_duration_ms VAD_MIN_SILENCE_DURATION_MS
                        In the end of each speech chunk time to wait before separating it. (default: 3000)
  --vad_speech_pad_ms VAD_SPEECH_PAD_MS
                        Final speech chunks are padded by speech_pad_ms each side. (default: 900)
  --vad_window_size_samples VAD_WINDOW_SIZE_SAMPLES
                        Size of audio chunks fed to the silero VAD model. Values other than 512, 1024, 1536 may affect model perfomance!!! (default: 1536)
  --vad_method {silero_v4_fw,silero_v5_fw,silero_v3,silero_v4,silero_v5,pyannote_v3,pyannote_onnx_v3,auditok,webrtc}
                        Read there - 'https://github.com/Purfview/whisper-standalone-win/discussions/231'. (default: silero_v4_fw)
  --vad_dump            Dumps VAD timings to a subtitle file for inspection. Additionaly dumps various intermediate audio files for debug. (default: False)
  --vad_dump_aud        Additional arg for --vad_dump, collected chunks as audio. (default: False)
  --vad_device VAD_DEVICE
                        Device to use for pyannote_v3/pyannote_onnx_v3 VAD. Default is 'cuda' if CUDA device is detected, else is 'cpu'. If CUDA GPU is a second device then set 'cuda:1'. (default: cuda)
  --hallucination_silence_threshold HALLUCINATION_SILENCE_THRESHOLD, -hst HALLUCINATION_SILENCE_THRESHOLD
                        (Experimental) When word_timestamps is True, skip silent periods longer than this threshold (in seconds) when a possible hallucination is detected. Optimal value is somewhere between 2 - 8 seconds. Inactive if
                        None. (default: None)
  --hallucination_silence_th_temp {0.0,0.2,0.5,0.8,1.0}, -hst_temp {0.0,0.2,0.5,0.8,1.0}
                        (Experimental) Additional heuristic for '--hallucination_silence_threshold'. If temperature is higher that this threshold then consider segment as possible hallucination ignoring the hst score. Inactive if 1.0.
                        (default: 1.0)
  --clip_timestamps CLIP_TIMESTAMPS, -clip CLIP_TIMESTAMPS
                        Comma-separated list start,end,start,end,... timestamps (in seconds) of clips to process. The last end timestamp defaults to the end of the file. VAD is auto-disabled. (default: 0)
  --max_new_tokens MAX_NEW_TOKENS
                        Maximum number of new tokens to generate per-chunk. (default: None)
  --chunk_length CHUNK_LENGTH
                        The length of audio segments. If it is not None, it will overwrite the default chunk_length of the FeatureExtractor. (default: None)
  --hotwords HOTWORDS   Pass hint words/phrases to the model. Similar as --reprompt except that it unsafely cuts into the new tokens space when reprompt safely cuts into the context tokens space. Has no effect if --prefix is not None.
                        (default: None)
  --batched             Enables batched inference mode - transcribes audio in batched VAD's chunks. Can increase speed ~2x-8x but will decrease the long form transcription quality a bit. Many options don't work in this mode. (default:
                        False)
  --batch_size BATCH_SIZE
                        When using batched inference it sets the maximum number of parallel requests to model for decoding. (default: 8)
  --multilingual MULTILINGUAL
                        Perform language detection on every segment. (default: False)
  --model_preload MODEL_PRELOAD
                        True: faster-whisper model is preloaded before iteration on audio, but interferes with '--ff_vocal_extract' models. False: Runs inside iteration after '--ff...' filters. None: automatic, it's default, False if
                        'ff_vocal_extract' or 'diarize_only' is enabled. (default: None)
  --batch_recursive, -br
                        Enables recursive batch files processing. Note: If set then it changes defaults of --output_dir. (default: False)
  --beep_off            Disables the beep sound when operation is finished. (default: False)
  --skip                Skips media file if subtitle exists. Works if input is wildcard or directory. Note: Checks for the first format in the list of --output_format. (default: False)
  --checkcuda, -cc      Returns CUDA device count. (for Subtitle Edit's internal use)
  --print_progress, -pp
                        Prints progress bar instead of transcription. (default: False)
  --postfix             Adds language as a postfix to subtitle's filename. (default: False)
  --check_files         Checks input files for errors before passing all them for transcription. Works if input is wildcard or directory. (default: False)
  --alt_writer_off      (For dev experiments) Forcefully disables alternative subs writer func. (default: False)
  --ignore_dupe_prompt IGNORE_DUPE_PROMPT, -idp IGNORE_DUPE_PROMPT
                        PR163 aka don't add dupes to prompt. Reduces possibility of the hallucination loops. Sets how deep to look for dupes in the segments. 0 - Disabled. (default: 2)
  --hallucinations_list_off
                        Disables hallucinations_list, allows known hallucinations to be added to prompt. (default: False)
  --v3_offsets_off      Disables custom offsets to the defaults of pseudo-vad thresholds when 'large-v3' models are in use. Note: Offsets made to combat 'large-v3' hallucinations. (default: False)
  --reprompt REPROMPT, --carry_initial_prompt REPROMPT
                        Ensures that initial_prompt is present in prompt for all windows/chunks. Has no effect if initial_prompt is None. (default: True)
  --prompt_reset_on_no_end {0,1,2}
                        Resets prompt if there is no end of sentence in window/chunk. 0 - disabled, 1 - looks for period, 2 - looks for period or comma. Note: it's auto-disabled if reprompt is False and if hotwords is None. (default: 2)
  --rehot               For Dev experiments. Just to transfer the auto prompt preset to the hotwords routines. (default: False)
  --unmerged            Experimental arg for batched inference. Runs unmerged segments instead of merged, very slow. Possible cons: further decrease of batched transcription quality. Possible pros: more accurate timestamps, less
                        hallucinations, not missing sentences, positive effect with --multilingual. (default: False)
  --japanese {blend,kanji,hiragana,katakana}, -ja {blend,kanji,hiragana,katakana}
                        This option may steer Japanese output to have a more preferred writing style. (default: blend)
  --one_word {0,1,2}    0) Disabled. 1) Outputs srt and vtt subtitles with one word per line. 2) As '1', plus removes whitespace and ensures >= 50ms for sub lines. Note: VAD may slightly reduce the accuracy of timestamps on some lines.
                        (default: 0)
  --sentence            Enables splitting lines to sentences. Every sentence starts in the new segment. By default meant to output whole sentence per line for better translations, but not limited to, read about '--max_...' parameters.
                        Doesn't work well when --language is not specified. (default: False)
  --standard            Quick hardcoded preset to split lines in standard way: --max_line_width=42, --max_line_count=2, --max_comma_cent=70 and --sentence are activated automatically. (default: False)
  --standard_asia       Quick hardcoded preset to split lines in standard way for some Asian languages. --max_line_width=16, --max_line_count=2, --max_comma_cent=80 and --sentence are activated automatically. (default: False)
  --max_comma MAX_COMMA
                        (requires --sentence) After this line length a comma is treated as the end of sentence. Note: disabled if it's over or equal to --max_line_width. (default: 250)
  --max_comma_cent {20,30,40,50,60,70,80,90,100}
                        (requires --sentence) Percentage of --max_line_width when it starts breaking the line after comma. Note: 100 = disabled. (default: 100)
  --max_gap MAX_GAP     (requires --sentence) Threshold for a gap length in seconds, longer gaps are treated as dots. (default: 3.0)
  --max_line_width MAX_LINE_WIDTH
                        The maximum number of characters in a line before breaking the line. Note: It works with `--sentence` too. (default: 1000)
  --max_line_count MAX_LINE_COUNT
                        The maximum number of lines in one sub segment. Note: It works with `--sentence` too. (default: 1)
  --min_dist_to_end {0,4,5,6,7,8,9,10,11,12}
                        (requires --sentence) If from words like 'the', 'Mr.' and ect. to the end of line distance is less than set then it starts in a new line. Note: 0 = disabled. (default: 0)
  --ff_dump             Dumps pre-processed audio by the filters to the 16000Hz file and prevents deletion of some intermediate audio files. (default: False)
  --ff_track {1,2,3,4,5,6}
                        Audio track selector. 1 - selects the first audio track. (default: 1)
  --ff_fc               Selects only front-center channel (FC) to process. (default: False)
  --ff_lc               Selects only a left channel to process. Useful if audio contains inverted polarity content, for example a narration. (default: False)
  --ff_invert           Inverts polarity a left channel and mix audio to mono, to keep inverted polarity content and delete same signal in the channels. Useful if audio contains inverted polarity content. (default: False)
  --ff_mp3              Audio filter: Conversion to MP3 and back. (default: False)
  --ff_sync             Audio filter: Stretch/squeeze samples to the given timestamps, with a maximum of 3600 samples per second compensation. Input file must be container that support storing PTS like mp4, mkv... (default: False)
  --ff_rnndn_sh         Audio filter: Suppress non-speech with GregorR's SH model using Recurrent Neural Networks. Notes: It's more aggressive than Xiph, discards singing. (default: False)
  --ff_rnndn_xiph       Audio filter: Suppress non-speech with Xiph's original model using Recurrent Neural Networks. (default: False)
  --ff_fftdn [0 - 97]   Audio filter: General denoise with Fast Fourier Transform. Notes: 12 - normal strength, 0 - disabled. (default: 0)
  --ff_tempo [0.5 - 2.0]
                        Audio filter: Adjust audio tempo. Values below 1.0 slows down audio, above - speeds up. 1.0 = disabled. (default: 1.0)
  --ff_gate             Audio filter: Reduce lower parts of a signal. (default: False)
  --ff_speechnorm       Audio filter: Extreme and fast speech amplification. (default: False)
  --ff_loudnorm         Audio filter: EBU R128 loudness normalization. (default: False)
  --ff_silence_suppress noise duration
                        Audio filter: Suppress quiet parts of audio. Takes two values. First value - noise tolerance in decibels [-70 - 0] (0=disabled), second value - minimum silence duration in seconds [0.1 - 10]. (default: [0, 3.0])
  --ff_lowhighpass      Audio filter: Pass 50Hz - 7800 band. sinc + afir. (default: False)
  --ff_vocal_extract {mdx_kim2}, -ff_voc {mdx_kim2}
                        Audio filter: vocals extraction. MDX 'Kim_Vocal_2' model made by Kimberley Jensen. (default: None)
  --mdx_chunk MDX_CHUNK
                        Chunk size in seconds for mdx_kim2/mdx1_kim2 filter. Notes: Smaller is using less VRAM, but can be slower and produce a bit lower quality. (default: 15)
  --voc_device VOC_DEVICE
                        Device to use for vocals extractin filter. Default is 'cuda' if CUDA device is detected, else is 'cpu'. If CUDA GPU is a second device then set 'cuda:1'. (default: cuda)
  --diarize {pyannote_v3.0,pyannote_v3.1,reverb_v1,reverb_v2}
                        Enables diarization. Notes: It will activate --sentence and all output formats will be affected, exept json. Read more there - 'https://github.com/Purfview/whisper-standalone-win/discussions/322'. (default: None)
  --diarize_device DIARIZE_DEVICE
                        Device to use for '--diarize'. Default is 'cuda' if CUDA device is detected, else is 'cpu'. If CUDA GPU is a second device then set 'cuda:1'. (default: cuda)
  --diarize_threads DIARIZE_THREADS
                        Automatic by default. (default: 0)
  --diarize_dump        Dump diarization output to a file. Note: No need to set when'--diarize_only'. (default: False)
  --speaker SPEAKER     Diarization: To replace 'SPEAKER' string with your own word. (default: SPEAKER)
  --num_speakers NUM_SPEAKERS
                        Diarization: Number of speakers, when known. (default: None)
  --min_speakers MIN_SPEAKERS
                        Diarization: Minimum number of speakers. Has no effect when `num_speakers` is provided. (default: None)
  --max_speakers MAX_SPEAKERS
                        Diarization: Maximum number of speakers. Has no effect when `num_speakers` is provided. (default: None)
  --diarize_ff DIARIZE_FF
                        True: diarize after '--ff_...' audio filters, but runs inside iteration and interferes with FW model if '--model_preload' is True. False: diarize all files before anything else. None: automatic, it's default,
                        True if any 'ff' filter is enabled. (default: None)
  --return_embeddings, -embeddings
                        Dump diarization embeddings to the files. Get a one embedding per speaker. (default: False)
  --diarize_only        Use if you want to do diarizations without transcription. Note: No need to set '--diarize_dump'. (default: False)
