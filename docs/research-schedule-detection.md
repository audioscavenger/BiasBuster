# Research: detecting KJZZ schedule changes automatically

Question (BUG-25): can kjzz.org schedule changes be detected automatically instead of clicking Next repeatedly and hand-building JSON?

## Options compared

| Option | Approach | Cost | Reliability | ToS/Risks |
|---|---|---|---|---|
| Scrape print-schedule pages + diff | Fetch pages, checksum, trigger on change | Low | Moderate | Check robots.txt; caching expected |
| NPR Cadence API | POST https://cadence.nprstations.org/api/cadence/widget/ with channelId, startDate, endDate, from, size; structured JSON episodes/airtimes | Low (free, first-party) | High -production site, tested 200 JSON | Public endpoint, reasonable use |
| RSS polling | https://kjzz.org/schedule.rss lastBuildDate checksum | Low | Moderate - may lag | Standard RSS consumption |
| Webhook/subscribe | Notification mechanism | Unknown/likely enterprise | N/A | Not available |

## Recommendation

Primary: Cadence API. POST with channelId b414d536-4b9a-41a1-ba99-906353408f03, startDate YYYY-MM-DDT00:00:00, endDate YYYY-MM-DDT23:59:59, from 0, size 500. Response: total + episodes[] with episodeId, programName, start.local, end.local. Hash normalized schedule; on change write new dated KJZZ-schedule-YYYYMMDD.json and trigger kjzz.sh chunk renaming.

Fallback: poll schedule.rss lastBuildDate; on change confirm via Cadence API.

This eliminates the manual Next-clicking workflow (BUG-25).
