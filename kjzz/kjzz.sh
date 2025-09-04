#!/usr/bin/env bash
# This is an automated mp3 stream downloaded based off a json schedule you need to build.
# This program shall be scheduled every second in cron, therefore make sure it runs under 1s
# Json schedules come from https://www.kjzz.org/schedule#weekly
# They shall be placed under $ROOT with name KJZZ-schedule-YYYYMMDD.json with DD as first day of a week
# Despite the word isoweek everywhere, we use normal week %W because first/last isoweeks have unfortunate effects on the year value %G

scheduler() {
  local allexport=true; set -a
  
  if (( $# > 0 )); then
    epoch=$1
    (( ${#jsonScheduleForced} > 0 )) && jsonSchedule=$jsonScheduleForced || unset jsonSchedule
    $Verbose && echo2 "epoch passed:  $epoch + unset jsonSchedule"
  else
    epoch=$(date +%s)
    $Verbose && echo2 "epoch current: $epoch"
  fi
  $Verbose && echo2 using $(date -d"@$epoch" "+%Y/%W/%Y-%m-%d_%a_%b %m %Y %H:%M")
  
  curHHMM=$(date -d"@$epoch" "+%H:%M")
  secSinceLastHour=$(( $epoch % 3600 ))
  secSinceLastHalf=$(( $epoch % 1800 ))
  # # add +1s to make sure we do not restart 1s before
  # secUntilNextHour=$(( 1 + 3600 - $epoch % 3600 ))
  # secUntilNextHalf=$(( 1 + 1800 - $epoch % 1800 ))
  # no, let's try and let cron handle it, minus 1s
  secUntilNextHour=$(( 3600 - 1 - $epoch % 3600 ))
  secUntilNextHalf=$(( 1800 - 1 - $epoch % 1800 ))
  epochPrevHalf=$(($epoch - ($epoch % (chunkLength * 60))))
  epochPrevHour=$(($epoch - ($epoch % (60 * 60))))
  epochPrevHalf2=$(($epoch - ($epoch % (60 * 60))))
  epochPrevHour2=$(($epoch - ($epoch % (90 * 60))))
  epochNextHalf=$(($epoch - ($epoch % (chunkLength * 60)) + 1800))
  epochNextHour=$(($epoch - ($epoch % (60 * 60)) + 3600))
  prevHalfHH_MM=$(date -d"@$epochPrevHalf" "+%H:%M")
  prevHourHH_MM=$(date -d"@$epochPrevHour" "+%H:%M")
  nextHalfHH_MM=$(date -d"@$epochNextHalf" "+%H:%M")
  nextHourHH_MM=$(date -d"@$epochNextHour" "+%H:%M")
  prevHalfHHMM=$(date -d"@$epochPrevHalf" "+%H%M")
  prevHourHHMM=$(date -d"@$epochPrevHour" "+%H%M")
  nextHalfHHMM=$(date -d"@$epochNextHalf" "+%H%M")
  nextHourHHMM=$(date -d"@$epochNextHour" "+%H%M")
  
  # https://unix.stackexchange.com/questions/282609/how-to-use-the-date-command-to-display-week-number-of-the-year
  # https://www.cyberciti.biz/faq/linux-unix-formatting-dates-for-display/
  # here we build the values for the current chunk to download, that started within the last 59 minutes
  # calendar ISO:    %V = week 01-01  ISO week number, with Monday as first day of week (01..53)      << LIARS!! 2023-01-01-Sun is week 52 year 2022
  #   %G = year of ISO week number (see %V); normally useful only with %V
  # calendar normal: %W = week 00-53  week number of year, with Monday as first day of week (00..53)  << the one we chose (week 00 only exist when Jan 1st is not Mon)
  # calendar normal: %U = week 00-53  week number of year, with Sunday as first day of week (00..53)
  
  # date -d "20230101" +"%F-%a is week %V year %G"   # 2023-01-01-Sun is week 52 year 2022   <<-!!
  # date -d "20231231" +"%F-%a is week %V year %G"   # 2023-01-01-Sun is week 52 year 2023
  # date -d "20240101" +"%F-%a is week %V year %G"   # 2024-01-01-Mon is week 01 year 2024
  # date -d "20241231" +"%F-%a is week %V year %G"   # 2024-12-31-Tue is week 01 year 2025   <<-!!
  
  # %W is the best choice as it does not loop, starts Mon, and uses %Y
  # drawback: Now we must decrement some folders in 2025
  # drawback: Can we get same values from strftime('%W','2025-01-01')? YES we tested 2023/4/5 and weekNumber values match %W
  # date -d "20230101" +"%F-%a is week %W year %Y"   # 2023-01-01-Sun is week 00 year 2023
  # date -d "20231231" +"%F-%a is week %W year %Y"   # 2023-01-01-Sun is week 52 year 2023
  # date -d "20240101" +"%F-%a is week %W year %Y"   # 2024-01-01-Mon is week 01 year 2024
  # date -d "20241231" +"%F-%a is week %W year %Y"   # 2024-12-31-Tue is week 53 year 2024
  
  # date -d "20230101" +"%F-%a is week %V/%G %W %U year %Y"   # 2023-01-01-Sun is week 52/2022 00 01 year 2023  no order change needed
  # date -d "20231106" +"%F-%a is week %V/%G %W %U year %Y"   # 2023-11-06-Mon is week 45/2023 45 45 year 2023
  # date -d "20231231" +"%F-%a is week %V/%G %W %U year %Y"   # 2023-12-31-Sun is week 52/2023 52 53 year 2023
  # date -d "20240101" +"%F-%a is week %V/%G %W %U year %Y"   # 2024-01-01-Mon is week 01/2024 01 00 year 2024  no order change needed
  # date -d "20240826" +"%F-%a is week %V/%G %W %U year %Y"   # 2024-08-26-Mon is week 35/2024 35 34 year 2024
  # date -d "20241231" +"%F-%a is week %V/%G %W %U year %Y"   # 2024-12-31-Tue is week 01/2025 53 52 year 2024
  # date -d "20250101" +"%F-%a is week %V/%G %W %U year %Y"   # 2025-01-01-Wed is week 01/2025 00 00 year 2025  -1 for each folder
  # date -d "20250224" +"%F-%a is week %V/%G %W %U year %Y"   # 2025-02-24-Mon is week 09/2025 08 08 year 2025
  # date -d "20251231" +"%F-%a is week %V/%G %W %U year %Y"   # 2025-12-31-Wed is week 01/2026 52 52 year 2025
      # Fri     07      10    Mar     03    2025
  # read curDay curday isoweekW curMon curmon curyear <<<$(date -d"@$epochPrevHalf" "+%a %d %V %b %m %Y")
  read curDay curday curdayNum isoweekW curMon curmon curyear curYearWeek <<<$(date -d"@$epochPrevHalf" "+%a %d %u %W %b %m %Y %Y/%W")
  
  # if we are not using a passed json schedule... detect it
  if [ ${#jsonSchedule} -eq 0 ]; then
    # jsonSchedule=$(command ls -v ${ROOT}/*json | tail -1)
    # check for the latest updated schedule in order: KJZZ-schedule.json, KJZZ-schedule-20240101.json, KJZZ-schedule-20240415.json
    jsonSchedule=${ROOT}/KJZZ-schedule.json
    
    # now check for updated schedule for this week
    
    while read schedule; do
      scheduleStart=$(echo ${schedule##*-} | cut -c1-8)
      scheduleWeek=$(date -d "${scheduleStart}" +"%W")
      $Debug && echo2 "scheduler: year ${curyear}: testing if isoweekW ${scheduleWeek} <= ${isoweekW} for $schedule"
      # this way we can create schedules ahead of time and they won't be loaded as the last read file
      [ "${scheduleWeek}" -le "${isoweekW}" ] && jsonSchedule=${schedule}
    done <<<$(ls -v ${ROOT}/KJZZ-schedule-${curyear}????.json 2>/dev/null)
  fi
  
  programFound=true
  program=$(jq -r '."\($ENV.prevHalfHH_MM)"."\($ENV.curDay)"' ${jsonSchedule})
  [ "$program" = "null" ] && program=$(jq -r '."\($ENV.prevHourHH_MM)"."\($ENV.curDay)"' ${jsonSchedule}) && currentStart=$prevHalfHH_MM || currentStart=$prevHourHH_MM
  [ "$program" = "null" ] && programFound=false && echo "${Y}program:  WARNING: program name not detected - check ${jsonSchedule}${END}"
  
  # KJZZ_2025-03-08_Sat_1630-1700_All Things Considered.mp3
  filename=KJZZ_$(date +%Y-%m-%d)_${curDay}_${prevHalfHHMM}-${nextHalfHHMM}_${program}.mp3
  
  # exclude musical programs
  [ "${filename%%Blues*}" != "${filename}" -o "${filename%%Jazz*}" != "${filename}" ] && _color=$r || _color=$g
  
}

curlDownloader() {
  if [ -f "${PIDFILE}" ]; then
    # do not over append the log every second
    tail -1 $LOG | grep "already running" || echo "$curyear-$curmon-$curday $curHHMM kjzzDownloader $G$(cat ${PIDFILE})$END already running." | tee -a $LOG
    return 1
  fi
  (($# == 0)) && echo "syntax: curlDownloader : <seconds> [filename] *$g\"$filename\"$END" | tee -a $LOG 1>&2 && return 99
  (($# > 0))  && seconds=$1
  (($# > 1))  && filename=$2
  [ ! -f "$FLAG" ] && echo "${FLAG} missing. touch ${FLAG}" | tee -a $LOG 1>&2 && return 1
  
  # command="'timeout ${seconds}s curl \"https://kjzz.streamguys1.com/kjzz_mp3_128\" -H \"User-Agent: Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:109.0) Gecko/20100101 Firefox/118.0\" -H \"Accept: audio/webm,audio/ogg,audio/wav,audio/*;q=0.9,application/ogg;q=0.7,video/*;q=0.6,*/*;q=0.5\" -H \"Accept-Language: en-US,en;q=0.5\" -H \"Range: bytes=261876-\" -H \"DNT: 1\" -H \"Connection: keep-alive\" -H \"Sec-Fetch-Dest: audio\" -H \"Sec-Fetch-Mode: no-cors\" -H \"Sec-Fetch-Site: cross-site\" -H \"Accept-Encoding: identity\" >>\"${ROOT}/${curyear}/${isoweekW}/${filename}\" 2>>\"${ROOT}/${curyear}/${isoweekW}/${filename}.log\"; rm ${PIDFILE}; nohup ${ROOT}/kjzz.sh start &'"
  # [ "${filename%%Blues*}" != "${filename}" -o "${filename%%Jazz*}" != "${filename}" ] && command="'sleep ${seconds}; rm ${PIDFILE}; nohup ${ROOT}/kjzz.sh start &'"
  # command="'timeout ${seconds}s curl \"https://kjzz.streamguys1.com/kjzz_mp3_128\" -H \"User-Agent: Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:109.0) Gecko/20100101 Firefox/118.0\" -H \"Accept: audio/webm,audio/ogg,audio/wav,audio/*;q=0.9,application/ogg;q=0.7,video/*;q=0.6,*/*;q=0.5\" -H \"Accept-Language: en-US,en;q=0.5\" -H \"Range: bytes=261876-\" -H \"DNT: 1\" -H \"Connection: keep-alive\" -H \"Sec-Fetch-Dest: audio\" -H \"Sec-Fetch-Mode: no-cors\" -H \"Sec-Fetch-Site: cross-site\" -H \"Accept-Encoding: identity\" >>\"${ROOT}/${curyear}/${isoweekW}/${filename}\" 2>>\"${ROOT}/${curyear}/${isoweekW}/${filename}.log\"; rm ${PIDFILE};'"
  command="'timeout ${seconds}s curl \"https://kjzz.streamguys1.com/kjzz_mp3_128\" -H \"User-Agent: Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:109.0) Gecko/20100101 Firefox/118.0\" -H \"Accept: audio/webm,audio/ogg,audio/wav,audio/*;q=0.9,application/ogg;q=0.7,video/*;q=0.6,*/*;q=0.5\" -H \"Accept-Language: en-US,en;q=0.5\" -H \"Range: bytes=261876-\" -H \"DNT: 1\" -H \"Connection: keep-alive\" -H \"Sec-Fetch-Dest: audio\" -H \"Sec-Fetch-Mode: no-cors\" -H \"Sec-Fetch-Site: cross-site\" -H \"Accept-Encoding: identity\" >>\"${ROOT}/${curyear}/${isoweekW}/${filename}\" 2>>/dev/null; rm ${PIDFILE};'"
  
  # exclude musical programs:
  [ "${filename%%Blues*}" != "${filename}" -o "${filename%%Jazz*}" != "${filename}" ] && command="'sleep ${seconds}; rm ${PIDFILE};'"
  [ ! -d "${ROOT}/${curyear}/${isoweekW}" ] && mkdir -p ${ROOT}/${curyear}/${isoweekW}
  
  # echo nohup sh -c ${command} \& echo \$! ">${PIDFILE}" | tee -a $LOG 1>&2
  echo2 eval nohup sh -c ${command} \& echo \$! ">${PIDFILE}" 1>&2
  eval nohup sh -c ${command} & echo $! >${PIDFILE}
  echo $curyear-$curmon-$curday $curHHMM kjzzDownloader $G$!$END now running: ${curyear}/${isoweekW}/${filename} | tee -a $LOG 1>&2
  sudo chown -R 1000:1000 ${ROOT} 2>/dev/null
}


kjzzPrintWeek() {
  local allexport=true; set -a
  readableDatePattern="+%a %m %d %H:%M %Z %Y"

  if [ ${#startWeekDate} -eq 0 ]; then
    # first, let's list all years and weeks available
    for year in ????; do
      echo $year ----------------------------------------------
      ls -dC $year/??
    done
    
    # then, let's get the starting date of today
    read startWeekDate startWeekdayNum startisoweekW startYearIsoweekW startWeekYear <<<$(date '+%Y-%m-%d %u %W %Y/%W %Y')
    read -p "startWeekDate? [${startWeekDate} or ${startYearIsoweekW}] " startWeekDate
  fi
  
  # YYYY-MM-DD format
  regex_startWeekDate="[0-9]{4}-[0-9]{2}-[0-9]{2}"
  if [[ ${startWeekDate} =~ $regex_startWeekDate ]]; then
    # re-adjust startWeekdayNum and startisoweekW based off user's choice:
    read startWeekDate startWeekdayNum startisoweekW startYearIsoweekW startWeekYear epoch <<<$(date -d "$startWeekDate" '+%Y-%m-%d %u %W %Y/%W %Y %s')
    # and RE-readjust startWeekDate to YYYY-01-01 if startisoweekW=0
    ((startisoweekW == 0)) && read startWeekDate startWeekdayNum startisoweekW startYearIsoweekW startWeekYear epoch <<<$(date -d "$startWeekYear-01-01" '+%Y-%m-%d %u %W %Y/%W %Y %s')
    $Verbose && echo2 "YYYY-MM-DD:    startWeekDate=$startWeekDate: week $startisoweekW, week day $startWeekdayNum"
  fi
  
  # YYYY/WW format
  regex_startYearIsoweekW="[0-9]{4}/[0-9]{2}"
  if [[ ${startWeekDate} =~ $regex_startYearIsoweekW ]]; then
    startWeekYear=${startWeekDate:0:4}
    startisoweekW=${startWeekDate: -2}
  
    # re-adjust startWeekdayNum and startisoweekW based off user's choice: thanks to using isoweekWs, we always get the first day of the week easily
    read startWeekDate startWeekdayNum startisoweekW startYearIsoweekW startWeekYear epoch <<<$(date -d "00:00 Jan 1 $startWeekYear +$startisoweekW weeks" '+%Y-%m-%d %u %W %Y/%W %Y %s')
    $Verbose && echo2 "YYYY/WW:       startWeekDate=$startWeekDate: week $startisoweekW, week day $startWeekdayNum"
  fi

  # reload scheduler since epoch changed
  scheduler ${epoch}
  echo2 "using jsonSchedule=${jsonSchedule} (week $curYearWeek)"
  [ ! -f "${jsonSchedule}" ] && echo "$curyear-$curmon-$curday $curHHMM ERROR: jsonSchedule NOT FOUND" | tee -a $LOG 1>&2
  # exit

  # jq -r 'keys[]' ${jsonSchedule}
  # 00:00
  # 01:00
  # ...

  # jq -nr '[inputs[] | keys[]] | unique | .[]' ${jsonSchedule}
  # jq -nr '[inputs[] | keys[]] | unique | .[]' ${jsonSchedule}
  # Fri
  # Mon
  # Sat
  # Sun
  # Thu
  # Tue
  # Wed

  # jq -rc '.[]' ${jsonSchedule}
  # {"Mon":"BBC World Service","Tue":"BBC World Service","Wed":"BBC World Service","Thu":"BBC World Service","Fri":"BBC World Service","Sat":"BBC World Service","Sun":"BBC World Service"}
  # {"Mon":"BBC World Service","Tue":"BBC World Service","Wed":"BBC World Service","Thu":"BBC World Service","Fri":"BBC World Service","Sat":"BBC World Service","Sun":"BBC World Service"}

  # jq -rc 'to_entries[]' ${jsonSchedule}
  # {"key":"00:00","value":{"Mon":"BBC World Service","Tue":"BBC World Service","Wed":"BBC World Service","Thu":"BBC World Service","Fri":"BBC World Service","Sat":"BBC World Service","Sun":"BBC World Service"}}
  # {"key":"01:00","value":{"Mon":"BBC World Service","Tue":"BBC World Service","Wed":"BBC World Service","Thu":"BBC World Service","Fri":"BBC World Service","Sat":"BBC World Service","Sun":"BBC World Service"}}

  # jq -rc 'paths' ${jsonSchedule}
  # ["00:00"]
  # ["00:00","Mon"]
  # ["00:00","Tue"]
  
  # https://unix.stackexchange.com/questions/561460/how-to-print-path-and-key-values-of-json-file
  # jq -rc 'paths(scalars | true) as $p  | [ ( [ $p[] | tostring ] | join(".") ), ( getpath($p) | tojson )] | join(": ")' ${jsonSchedule}
  # 00:00.Mon: "BBC World Service"
  # 00:00.Tue: "BBC World Service"
  # 00:00.Wed: "BBC World Service"

  # jq -rc 'paths(scalars | true) as $p  | [ (  $p[] | tostring   ), ( getpath($p) )] ' ${jsonSchedule}
  # ["00:00","Mon","BBC World Service"]
  # ["00:00","Tue","BBC World Service"]

  # jq -rc 'paths(scalars | true) as $p  | [ (  $p[] | tostring   ), ( getpath($p)  )] ' ${jsonSchedule}
  # "00:00","Mon","BBC World Service"
  # "00:00","Tue","BBC World Service"

  # %u 	day of week (1..7); 1 is Monday 
  # read curDay curday isoweekW curMon curmon curyear<<<$(date -d"@$epochPrevHalf" "+%a %d %W %b %m %Y")

  # date -d "$(date '+%Y-%m-%d') - 5 days + ${chunkLength} minutes" "+%Y/%W/%Y-%m-%d_%a_%b %m %Y %H:%M %u" --debug
  # date: parsed date part: (Y-M-D) 2025-07-05
  # date: parsed relative part: -5 day(s)
  # date: parsed relative part: -5 day(s) +30 minutes
  # date: input timezone: TZ="America/Phoenix" environment value
  # date: warning: using midnight as starting time: 00:00:00
  # date: starting date/time: '(Y-M-D) 2025-07-05 00:00:00'
  # date: warning: when adding relative days, it is recommended to specify noon
  # date: after date adjustment (+0 years, +0 months, -5 days),
  # date:     new date/time = '(Y-M-D) 2025-06-30 00:00:00'
  # date: '(Y-M-D) 2025-06-30 00:00:00' = 1751266800 epoch-seconds
  # date: after time adjustment (+0 hours, +30 minutes, +0 seconds, +0 ns),
  # date:     new time = 1751268600 epoch-seconds
  # date: timezone: TZ="America/Phoenix" environment value
  # date: final: 1751268600.000000000 (epoch-seconds)
  # date: final: (Y-M-D) 2025-06-30 07:30:00 (UTC)
  # date: final: (Y-M-D) 2025-06-30 00:30:00 (UTC-07)
  # 2025/26/2025-06-30_Mon_Jun 06 2025 00:30 1

  # Then, for any week of the year other then the first, let's get the starting date for the Monday of that startWeekDate selected,
  # by substracting startWeekdayNum by one, we ensure that if startWeekDate starts a Mon,
  # 1 - 1 = 0 and substracting 0 will leave the startWeekDate unchanged.
  # special case for iso week is 00: we must start on Jan 1st and therefore, startWeekDate has already been updated to YYYY-01-01
  [ "$startisoweekW" = "00" ] && minusDays=0 || minusDays=$((startWeekdayNum - 1))
  
  # doing this the 1st of the year gives the following result: a date before current year:
  # 1735542000 Mon 30 1 53 Dec 12 2024 MST
  # read startDay startday startdayNum startisoweekW startMon startmon startyear timezone<<<$(date -d "Wed Jan 01 00:00 MST 2025 - 2 days" "+%a %d %u %W %b %m %Y %Z")
  read startDay startday startdayNum startisoweekW startMon startmon startyear timezone<<<$(date -d "${startWeekDate} - ${minusDays} days" "+%a %d %u %W %b %m %Y %Z")
  $Verbose && echo2 startDay="$startDay $startyear-$startmon-$startday (that was $startWeekDate -$minusDays days)"

  
  startReadableDate="${startDay} ${startMon} ${startday} 00:00 ${timezone} ${startyear}"
  $Verbose && echo2 startReadableDate="${startDay} ${startMon} ${startday} 00:00 ${timezone} ${startyear}"
    # # startReadableDate=Wed Jan 01 00:00 MST 2025
  
  
  TMP=$(mktemp /tmp/$(basename $0).XXX)
  ## we do not add extra double quotes here anymore
  # jq -c 'paths(scalars | true) as $p  | [(  $p[1],$p[0] ), ( getpath($p)  )] | join(";")' ${jsonSchedule} | sed 's/;/"&"/g' >$TMP
  ## however, we now sort by time so we can add extra lines for missing segments as fast as we can
  jq -rc 'paths(scalars | true) as $p  | [(  $p[1],$p[0] ), ( getpath($p)  )] | join(";")' ${jsonSchedule} | sort -k 1.5 >$TMP
  $Verbose && echo2 -------------------- Build $TMP
  $Verbose && head -14 $TMP
    # # Fri;00:00;BBC World Service
    # # Mon;00:00;BBC World Service
    # # Sat;00:00;BBC World Service
    # # Sun;00:00;BBC World Service
    # # Thu;00:00;BBC World Service
    # # Tue;00:00;BBC World Service
    # # Wed;00:00;BBC World Service
    # # Fri;01:00;BBC World Service
    # # Mon;01:00;BBC World Service
    # # Sat;01:00;BBC World Service
    # # Sun;01:00;BBC World Service
    # # Thu;01:00;BBC World Service
    # # Tue;01:00;BBC World Service
    # # Wed;01:00;BBC World Service
  # exit
  
  ## load arrays from TMP
  Day=( $(cut -d ';' -f1 $TMP) )
  HHMM=( $(cut -d ';' -f2 $TMP) )
  ## with spaces in items, it's impossible to assign an array directly
  i=0
  while read -r line; do
    # eval will remove the extra double quotes
    # eval program[$i]=$line
    program[$i]="$line"
    let i++
  done <<<$(cut -d ';' -f3 $TMP)
  # echo program[181]=${program[181]}
    # # program[181]=BBC World Service
  # exit
  
  # now we loop over HHMM to add missing segments
  # Since we will add items to the arrays, we only process the existing items by looping over the total
  firstTotal=$((${#Day[@]} - 1))
  addedSegments=0
  for i in $( seq 0 1 $firstTotal ); do
    
    # first line is                         Fri;00:00;BBC World Service
    # later down the search, there will be  Fri;01:00;BBC World Service
    # the goal is to add                    Fri;00:30;BBC World Service
    
    _Day=${Day[$i]}
    _HHMM=${HHMM[$i]}
    _program="${program[$i]}"
    $Debug && echo2 "line $i: Checking segment ${_Day};${_HHMM};${_program}"
    
    _startReadableDate="${startDay} ${startMon} ${startday} ${_HHMM} ${timezone} ${startyear}"
    _next_HHMM=$(date -d "$_startReadableDate + 30 minutes" "+%H:%M")
    _notFound=true
    # we start from $i since we read all values sorted by time
    for j in $( seq $i 1 $firstTotal ); do
      # if we find a matching line for next segment, regardless of program name, exit:
      [ "${Day[$j]};${HHMM[$j]}" = "${_Day};${_next_HHMM}" ] && _notFound=false && break
    done
    
    if $_notFound; then
      # if not found, then add this extra segment to each column
      $Debug && echo2 "line $j: Adding   segment ${_Day};${_next_HHMM};${_program}"
      ## no need to update the arrays, as we need them in order, we instead append the TMP file and reload it
      # Day+=( ${_Day} )
      # HHMM+=( ${_next_HHMM} )
      # program+=( "${_program}" )
      echo "${_Day};${_next_HHMM};${_program}">>$TMP
      let addedSegments++
    fi
  
  done
  $Verbose && echo2 Added $addedSegments missing segments

  ## reload arrays from TMP, now in order
  Day=( $(sort -k1.5 $TMP | cut -d ';' -f1) )
  HHMM=( $(sort -k1.5 $TMP | cut -d ';' -f2) )
  ## with spaces in items, it's impossible to assign an array directly
  i=0
  while read -r line; do
    # eval will remove the extra double quotes
    # eval program[$i]=$line
    program[$i]="$line"
    let i++
  done <<<$(sort -k1.5 $TMP | cut -d ';' -f3)

  
  # echo ----------------------
  # declare -p Day
  # echo ----------------------
  # declare -p HHMM
  # echo ----------------------
  # declare -p program
  # exit
  
  # process by Day of the week in order:
  totalChunks=0
  toBeRenamed=0
  renamed=0
  for DayOfTheWeek in Mon Tue Wed Thu Fri Sat Sun; do
  for i in $( seq 0 1 $((${#Day[@]} - 1)) ); do
    # process by Day of the week in order:
    [ "$DayOfTheWeek" != "${Day[$i]}" ] && continue
    
    # echo2 $Day $HHMM $program
    # echo2 $i ${Day[$i]} ${HHMM[$i]} ${program[$i]}
      # # 0 Mon 00:00 BBC World Service
      # # 1 Tue 00:00 BBC World Service
      # # 2 Wed 00:00 BBC World Service
    # sleep 1
    
    # starting from startReadableDate,
    # travel each day in order from jsonSchedule, 
    # through HHMM time each day, 
    # to get the actual Y/m/d and nextHHMM time in HH:MM format
    # example:
      # for 2025-01-01: starts a Wed, therefore is week 00, and startReadableDate="Wed Jan 01 00:00 MST 2025"
      # however, we already established that array Day will always start at Mon since we build those arrays off the json schedule:
        # # 0 Mon 00:00 BBC World Service
        # # 1 Tue 00:00 BBC World Service
        # # 2 Wed 00:00 BBC World Service
      
    # Therefore, we simply pass the current loop if the current Day is lower than the startdayNum!
    if (( (weekDays[${Day[$i]}]+1) < startdayNum )); then
      $Verbose && echo2 "${weekDays[${Day[$i]}]}+1 < $startdayNum: continue"
      continue
    else
    
      # special case for 23:30: date -d +30 minutes will output the next day number, outputing a filename that cannot exist. So we need to do -1
      [ "${HHMM[$i]}" = "23:30" ] && _nextDay=1 || _nextDay=0
      # special case for week 00: must go backward minusDays days
      [ "${startisoweekW}" = "00" ] && _firstWeekShift=$((startWeekdayNum - 1)) || _firstWeekShift=0
      
      # Now we build the curently processed date for the chunkFile to look for
      read -r thatDay thatmon thatday nextHHMM timezone thatyear thatisoweekW <<<$(date -d "${startReadableDate/00:00/${HHMM[$i]}} + ${weekDays[${Day[$i]}]} days - ${_firstWeekShift} days - ${_nextDay} days + ${chunkLength} minutes" "${readableDatePattern} %W")
      
      # 2025/26/KJZZ_2025-06-23_Mon_0000-0030_BBC World Service.mp3
      # echo chunkFile="$thatyear/$thatisoweekW/KJZZ_${thatyear}-${thatmon}-${thatday}_${Day[$i]}_${HHMM[$i]/:/}-${nextHHMM/:/}_${program[$i]}.mp3"
      chunkFile="$thatyear/$thatisoweekW/KJZZ_${thatyear}-${thatmon}-${thatday}_${Day[$i]}_${HHMM[$i]/:/}-${nextHHMM/:/}_${program[$i]}.mp3"
      $Verbose && echo2 chunkFile=$chunkFile
      
      # chunkFile exist (and is is currently appended):
      [ -f "${chunkFile}" -a "${chunkFile}" = "${curyear}/${isoweekW}/${filename}" ] && color=$G || color=$g
      # chunkFile missing:
      [ ! -f "${chunkFile}" ] && color=$g12
      # special case where chunkFile exist but with wrong name, the sole reason we created this function:
      chunkFileReal=$(realpath -q --relative-to=${ROOT} $thatyear/$thatisoweekW/KJZZ_${thatyear}-${thatmon}-${thatday}_${Day[$i]}_${HHMM[$i]/:/}-${nextHHMM/:/}_*.mp3)
      
      let totalChunks++
      if [ -f "${chunkFileReal}" -a "${chunkFileReal}" != "${chunkFile}" ]; then
        let toBeRenamed++
        echo $R"mv '${chunkFileReal}' '${chunkFile}'"$END
        $EXECUTE && mv "${chunkFileReal}" "${chunkFile}" && let renamed++
      else
        $Quiet || echo $color"${chunkFile}"$END
      fi
      # sleep 1
    
    fi
    
  # colored text is normally activated with a five-character sequence. E.g., blue is ^[[34m. So, tell sort to start sorting with the sixth character:
  # done <<<$(jq -rc 'paths(scalars | true) as $p  | [(  $p[1],$p[0] ), ( getpath($p)  )] | join(";")' ${jsonSchedule}) | sort -k 1.6
  # done <<<$(jq -rc 'paths(scalars | true) as $p  | [(  $p[1],$p[0] ), ( getpath($p)  )] | join(";")' ${jsonSchedule})
  done
  done
  
  echo2 "Total chunks: $totalChunks ($renamed renamed / $toBeRenamed toBeRenamed)"

}

kjzzDownloader() {

  [ ! -f "${jsonSchedule}" ] && echo "$curyear-$curmon-$curday $curHHMM ERROR: jsonSchedule NOT FOUND" | tee -a $LOG 1>&2 && return 1
  
  [ "${COMMAND}" = "disable" ] && rm -f ${FLAG} && echo "rm -f ${FLAG}: download is now disabled." | tee -a $LOG 1>&2 && return 0
  [ "${COMMAND}" = "enable" ]  && touch ${FLAG} && echo "touch ${FLAG}: download is now enabled." | tee -a $LOG 1>&2 && return 0

  [ ! -f "$FLAG" ] && echo "$curyear-$curmon-$curday $curHHMM ${FLAG} missing. touch ${FLAG}" | tee -a $LOG 1>&2 && return 1

  [ "${COMMAND}" = "print" ] && kjzzPrintWeek && return 0
  
  [ -f "${ROOT}/${curyear}/${isoweekW}/${filename}" ]  && KJZZ_FILE=true && lsof "${ROOT}/${curyear}/${isoweekW}/${filename}" >/dev/null 2>&1 && KJZZ_FILE_LOCK=true
  [ -f "${PIDFILE}" ] && KJZZ_PID=true && PID=$(cat ${PIDFILE})
  [ -n "$PID" ] && ps -q $PID >/dev/null 2>&1 && KJZZ_PID_RUNNING=true
  
  [ $KJZZ_PID_RUNNING = true -a $KJZZ_FILE_LOCK = true ]  && echo "$curyear-$curmon-$curday $curHHMM kjzzDownloader $G$PID$END is appending \"${g}${curyear}/${isoweekW}/${filename}${END}\" for the next $HIGH$((secUntilNextHalf / 60))$END mm = $secUntilNextHalf s" 1>&2 && RETURN=1
  [ $KJZZ_PID_RUNNING = true -a $KJZZ_FILE_LOCK = false ] && {
    [ "${filename%%Blues*}" != "${filename}" -o "${filename%%Jazz*}" != "${filename}" ] && {
      echo "$curyear-$curmon-$curday $curHHMM Will NOT download music. Sleeping for the next $HIGH$((secUntilNextHalf / 60))$END mn = $secUntilNextHalf s. stop it?" | tee -a $LOG 1>&2 && RETURN=0
    } || {
      echo "$curyear-$curmon-$curday $curHHMM ERROR: kjzzDownloader $G$PID$END is running but NOT appending \"${curyear}/${isoweekW}/${filename}\". stop it?" | tee -a $LOG 1>&2
      RETURN=2
    }
  }
  [ $KJZZ_PID = true -a $KJZZ_PID_RUNNING = false ]       && {
    echo "$curyear-$curmon-$curday $curHHMM WARNING: kjzzDownloader $G$PID$END detected but not running. Deleted kjzz.pid" | tee -a $LOG 1>&2
    KJZZ_PID=false
    rm ${PIDFILE}
    RETURN=4
  }
  [ $KJZZ_PID = false -a $KJZZ_FILE_LOCK = true ] && {
    # It is implied that there can be only one downloader per server. 
    # Also we proved that {filename} is locked by a process with lsof. PID cannot be null
    PID=$(pgrep -f "${filename}" | head -1)
    echo "$curyear-$curmon-$curday $curHHMM kjzz.pid $G$PID$END was missing, is appending \"${curyear}/${isoweekW}/${filename}\" for the next $HIGH$((secUntilNextHalf / 60))$END mm = $secUntilNextHalf s. stop it?" | tee -a $LOG 1>&2
    echo $PID >${PIDFILE}
    RETURN=5
  }
  [ $KJZZ_PID = false -a $KJZZ_FILE_LOCK = false ] && {
    [ "${filename%%Blues*}" != "${filename}" -o "${filename%%Jazz*}" != "${filename}" ] && echo "$curyear-$curmon-$curday $curHHMM Will NOT download music." | tee -a $LOG 1>&2
    echo "$curyear-$curmon-$curday $curHHMM kjzzDownloader NOPID + NOT RUNNING. start ${program}?" | tee -a $LOG 1>&2
    # [ -f "$LOG" ] && rm $LOG
    RETURN=0
  }
  
  [ "${COMMAND}" = "stop" -a $KJZZ_PID_RUNNING = true ] && pkill -TERM -P "$PID" && rm ${PIDFILE} && echo "$curyear-$curmon-$curday $curHHMM kjzz.pid $G$PID$END killed." | tee -a $LOG 1>&2 && RETURN=0
  [ "${COMMAND}" = "start" -a -f "$FLAG" ] && curlDownloader $secUntilNextHalf && RETURN=0
  
  [ "$1" = "" -o "${COMMAND}" = "usage" -o "${COMMANDS}" = "${COMMANDS#*$1}" ] && usage

  return $RETURN
}

usage() {
  # imperfect close to 12AM but who cares:
  prevHalfHH_MM2=$(date -d"@$epochPrevHalf2" "+%H:%M")
  prevHourHH_MM2=$(date -d"@$epochPrevHour2" "+%H:%M")
  
  programPrev="$(jq -r '."\($ENV.prevHalfHH_MM2)"."\($ENV.curDay)"' ${jsonSchedule})" && prevStart=$prevHalfHH_MM2
  [ "$programPrev" = "null" -o "$programPrev" = "$program" ] && programPrev="$(jq -r '."\($ENV.prevHourHH_MM2)"."\($ENV.curDay)"' ${jsonSchedule})" && prevStart=$prevHourHH_MM2
  programNext="$(jq -r '."\($ENV.nextHalfHH_MM)"."\($ENV.curDay)"' ${jsonSchedule})" && nextStart=$nextHalfHH_MM
  [ "$programNext" = "null" ] && programNext="$(jq -r '."\($ENV.nextHourHH_MM)"."\($ENV.curDay)"' ${jsonSchedule})" && nextStart=$nextHourHH_MM

  echo2 "                             $HIGH$curHHMM$END"
  echo2 "filename=$_color$filename$END"
  echo2
  echo2 "schedule: using jsonSchedule=${jsonSchedule} (week $curYearWeek)"
  [ -f "/etc/cron.d/kjzzDownloader" ] && echo2 "cron:     ${g}cron enabled: ${g12}/etc/cron.d/kjzzDownloader = $(grep start /etc/cron.d/kjzzDownloader)${END}" || echo2 "cron:     ${y}cron missing: add this in /etc/cron.d/kjzzDownloader: ${K}* * * * *   root   /docker/BiasBuster/kjzz/kjzz.sh start${END}"
  echo2 "program:  previous was $prevStart '${programPrev}'"
  ${programFound} && echo2 "${g}program:  current is   $currentStart '${program}'${END}" || echo2 "${Y}program:  WARNING: program name not detected${END}"
  echo2 "program:  next is      $nextStart '${programNext}'"
  echo2
  echo2 "$0  COMMAND"
  echo2 "    disable          disable download entirely: rm    ${c}${FLAG}${END}"
  echo2 "    enable           enable download:           touch ${c}${FLAG}${END}"
  echo2 "    stop             stop current download temporarily  (will restart by itself if enabled in cron)"
  echo2 "    start            start download as per schedule     (should start by itself if enabled in cron)"
  echo2 "    print            prints all filenames for the isoweekW, useful for debug or mass renaming"
  echo2 "          -e|--exec  rename all files to be renamed in a print output"
  echo2 "          [date]     prints for isoweekW date in format YYYY-MM-DD or YYYY/WW"
  echo2 "                     Example for week 2025/26:"
  echo2 "${g12}                   2025/26/KJZZ_2025-06-23_Mon_0000-0030_BBC World Service.mp3"${END}
  echo2 "${g12}                   ..."${END}
  echo2 "${g12}                   2025/26/KJZZ_2025-06-29_Sun_2330-0000_BBC World Service.mp3"${END}
  echo2 "    -j jsonSchedule.json"
  echo2 "    -v|--verbose"
  echo2 "    -d|--debug"
  exit 99
}

# we will use the values below to increment to day based off the json; Mon is day 1 of the week so we add 0, etc
declare -A weekDays
weekDays[Mon]=0
weekDays[Tue]=1
weekDays[Wed]=2
weekDays[Thu]=3
weekDays[Fri]=4
weekDays[Sat]=5
weekDays[Sun]=6

export Verbose=${Verbose-false}
export Debug=${Debug-false}
export Quiet=false
export TZ=America/Phoenix
export ROOT=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )
export PIDFILE=${ROOT}/kjzz.pid
export LOG=${ROOT}/kjzz.log
export FLAG=${ROOT}/kjzz.start
export chunkLength=30
export startWeekDate=

export COMMANDS="disable,enable,stop,start,print"
export COMMAND=
export EXECUTE=false
export jsonScheduleForced=
export epoch=
export RETURN=99
export PID=
export KJZZ_PID=false
export KJZZ_PID_RUNNING=false
export KJZZ_FILE=false
export KJZZ_FILE_LOCK=false

# $@ is all command line parameters passed to the script.
# -o is for short options like -v
# -l is for long options with double dash like --version
# the comma separates different long options
# -a is for long options with single dash like -version
options=$(getopt -l "help,verbose,debug,json:,print,exec,quiet" -o "hvdj:eq" -a -- "$@")

# set --:
# If no arguments follow this option, then the positional parameters are unset. Otherwise, the positional parameters 
# are set to the arguments, even if some of them begin with a ‘-’.
eval set -- "$options"

while true
do
case "$1" in
-h|--help) 
    COMMAND=usage
    # exit 0
    ;;
-v|--verbose) 
    Verbose=true
    ;;
-q|--quiet) 
    Quiet=true
    ;;
-d|--debug) 
    Debug=true
    Verbose=true
    ;;
-j|--json)
    shift
    export jsonScheduleForced=$1
    [ ! -f "${jsonScheduleForced}" -o "${jsonScheduleForced}" = "${jsonScheduleForced%.json}" ] && echo error: ${jsonScheduleForced} not found && unset jsonScheduleForced
    ;;
-e|--exec) 
    EXECUTE=true
    ;;
--)
    shift
    break;;
esac
shift
done

scheduler
COMMAND=${COMMAND-$1}
startWeekDate=$2
kjzzDownloader $*

# timeout 1h curl "https://kjzz.streamguys1.com/kjzz_mp3_128" -H "User-Agent: Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:109.0) Gecko/20100101 Firefox/118.0" -H "Accept: audio/webm,audio/ogg,audio/wav,audio/*;q=0.9,application/ogg;q=0.7,video/*;q=0.6,*/*;q=0.5" -H "Accept-Language: en-US,en;q=0.5" -H "Range: bytes=261876-" -H "DNT: 1" -H "Connection: keep-alive" -H "Sec-Fetch-Dest: audio" -H "Sec-Fetch-Mode: no-cors" -H "Sec-Fetch-Site: cross-site" -H "Accept-Encoding: identity" >bbb.mp3
# vi /etc/cron.d/kjzzDownloader
# SHELL=/usr/bin/bash
# PATH=/exploit/bin:/exploit/PATH/was:/exploit/PATH/profile:/exploit/PATH/PLI:/exploit/PATH/Linux:/exploit/PATH/common:/exploit/PATH/aws:/exploit/PATH/apache:/usr/sbin:/usr/bin:/sbin:/bin:/usr/local/sbin:/usr/local/bin:/snap/bin
# 0,1,30,31 * * * *   root /docker/BiasBuster/kjzz/kjzz.sh start


# LOG looks like so:
# 2025-07-07 18:30 kjzzDownloader NOT RUNNING. start it?
# 2025-07-07 18:30 kjzzDownloader 2364494 now running.
# 2025-07-07 18:31 kjzzDownloader 2364494 already running.
# 2025-07-07 19:00 kjzzDownloader NOT RUNNING. start it?
# 2025-07-07 19:00 kjzzDownloader 2376887 now running.
# 2025-07-07 19:01 kjzzDownloader 2376887 already running.
# 2025-07-07 19:30 kjzzDownloader NOT RUNNING. start it?
# 2025-07-07 19:30 kjzzDownloader 2389361 now running.
# 2025-07-07 19:31 kjzzDownloader 2389361 already running.


