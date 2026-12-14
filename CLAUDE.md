# CLAUDE.md: FlightWall project context

Handoff notes from the claude.ai chat where this project was designed and built (Sep 20–28, 2026). Read this before changing anything.

## What this is

A 64×64 HUB75 LED matrix display for Maxwell's kids that shows where Dada is. It's inspired by TheFlightWall (theflightwall.com) but is a standalone DIY build: Raspberry Pi 4 + Home Assistant data. It must be **fully automatic** (no manual steps) and **fun for kids** (big text, colors, "DADA" branding).

It is **not** part of Maxwell's separate ADS-B receiver project (Pi 5 with two displays). Don't mix them.

## Hardware (bought, assembled, working)

- **Raspberry Pi 4**, hostname `rpi-flightwall`, user `mk`, Raspberry Pi OS Lite 64-bit (Debian, kernel 6.18). The Pi 5 isn't supported by the LED library.
- **Waveshare RGB-Matrix-P3-64x64**: 3 mm pitch, 192×192 mm, 1/32 scan, 5V 4A, board marking `P3(2121)64X64-32S-M5.1`. The ribbon goes to the **left HUB75 header on the upper PCB** (input). The lower PCB's gold pads are unused footprints.
- **WatangTech / SEENGREAT RGB Matrix Adapter Board** (Pi/Pico HUB75 adapter). Its pinout matches hzeller's **default `regular` mapping**: E on GPIO 15, OE on GPIO 18 (hardware PWM, so no jumper mod needed), LAT GPIO 4, CLK GPIO 17. So `hardware_mapping = "regular"` and no `--led-gpio-mapping` flag. **No level shifters** (3.3V passes straight through); if there's sparkle or ghosting, raise `gpio_slowdown` (currently 4). There's probably no reverse-polarity protection. The RPI PWR jumper is ON, so the board powers the Pi.
- **Power:** a single 5V 4A supply, 5.5×2.1 mm barrel, center-positive, ETL-listed, into the adapter's DC jack. **Never plug USB-C into the Pi as well.** (A 2.5 mm-plug supply was rejected as a loose fit.)
- No soldering anywhere.

## Status as of Sep 28

- Hardware assembled; the panel powers on (showed the normal idle "two blue lines"); SSH works.
- `wall.py` was delivered and previewed (all screens render correctly via `--png`), but **it has not yet run against the real Home Assistant or real Flighty data.**
- **Blocker:** the Pi can't reach HA. HA is at `192.168.1.3:8123` on the home LAN. The Pi is temporarily behind a **UniFi Travel Router (UTR)** while Maxwell is away, on `192.168.129.57` (192.168.129.x subnet), backhauling home. `curl` to HA **times out**. A home firewall rule allowing the Pi's IP to reach 8123 didn't help, most likely because home sees the UTR's Teleport/VPN address, not the Pi's. The unverified next checks were `ping 192.168.1.1`, `traceroute -n 192.168.1.3`, and whether the UTR's upstream is also 192.168.1.x (a subnet clash). **Expected resolution:** it'll work once the display is installed at home on the home LAN.
- `homeassistant.local` probably won't resolve on the Pi. Use `"ha_url": "http://192.168.1.3:8123"`.
- Not yet confirmed: whether the system setup block (audio off, snd_bcm2835 blacklist, `isolcpus=3`, library build and pip install) and the systemd service were completed. Verify on the Pi before debugging anything else.
- Not yet confirmed: the real `person_entity`, the `flight_calendar` entity ID, and that Flighty Calendar Export → Google/iCloud calendar → HA integration is set up. `--check` lists the actual person and calendar entities if the configured ones are wrong.

## Verified on Oct 15 (first `--check` against real HA)

- The Pi (now `192.168.2.134`) reaches HA at `192.168.1.3:8123`; the token works. The old UTR blocker is gone.
- Real entities: `person.maxwell` (has GPS) and **`calendar.maxwell_flights`** (not `calendar.flighty`).
- Real Flighty event summary format: `✈ MDW→DEN • WN 383`. `parse_flight` handles it: route, flight number, `home` flag and city names all came out right.
- Seen: person state `not_home` while GPS was within 40 km of Denver, so the display (radius rule) said HOME. That's expected (HA's home zone is smaller).

## Repo layout

```
wall.py               the whole app (single file, ~1100 lines)
config.example.json   template; real config.json holds the HA token and is git-ignored
flightwall.service    systemd unit: runs /home/mk/flightwall/wall.py as root, Restart=always
docs/screens.png      preview of all screens
enclosure/            3D-printable wall enclosure (OpenSCAD source, STLs, README)
README.md             user-facing docs (install, config, troubleshooting)
.cache/               runtime cache (fonts, flags, geocode, airports) - git-ignored
```

On the Pi, the app lives in `~/flightwall/` and the LED library in `~/rpi-rgb-led-matrix/` (fonts at `/home/mk/rpi-rgb-led-matrix/fonts`).

## How wall.py works

- **Rendering:** every frame is drawn into a 64×64 PIL image, then `canvas.SetImage()` + `SwapOnVSync()` at about 10 fps. hzeller BDF fonts are converted once to PIL bitmap fonts (cached in `.cache/fonts`). Helpers: `text()` draws by **baseline** and returns the x after the text; `ctext`, `rainbow`, `fit_font`; `fit_text()` tries 5x7, then 4x6, then a scrolling marquee; `sprite()` draws pixel art from string rows (PLANE, PLANE_SMALL, HEART, HOUSE, WIFI); `weather_icon()` draws procedural 12×12 icons (sun, moon, partly, cloudy, fog, rain, snow, storm) from Open-Meteo WMO codes plus `is_day`.
- **`render(snap, now, t)` is pure:** a snapshot dict plus a UTC datetime plus an animation time goes in, an image comes out. That makes `--png` and `--demo` work with fake data.
- **Data thread (`data_loop`):**
  - network check every 30 s (`check_network`: UDP route trick, then TCP to 1.1.1.1:443 / 8.8.8.8:53)
  - HA person location every 60 s
  - HA calendar every 5 min
  - weather for the current location every 10 min, or immediately if he moved more than 10 km
  - Denver weather every 15 min (for the offline screen)
  - OurAirports download once
- **Shared `STATE`** is guarded by `LOCK`. HA status tracking uses `_set_status` with `fail_since` timestamps; errors are classified as `ha_down` / `ha_auth` (401/403) / `ha_entity` (404).
- **Location:** `/api/states/<person>` lat/lon go through Nominatim reverse geocoding (zoom 10, `accept-language=en`, cached per 0.01°). City names go through `place_name()` on the way out of the cache: `place_names` overrides (case-insensitive), else a leading "Greater " is stripped (OSM returns "Greater London" for London). The flag code is `us-xx` for US states (from `ISO3166-2-lvl4`), otherwise the country code. Flags come from `https://flagcdn.com/w80/<code>.png` and are resized to 16×11. "Home" means within 40 km of the Denver coordinates, or the HA person state is `home`.
- **Flights:** `/api/calendars/<entity>?start&end` (2 days back to 90 days ahead). `parse_flight` strips U+200B, U+2060 and U+00A0 (Flighty inserts these) and matches `XXX→YYY` / `->` / `to`, plus a flight number like `UA 2211`. A flight is "home" if the destination is in `home.airports` (`["DEN"]`), or the text says "to Denver". Event start = departure, end = arrival.
- **Airport → city:** OurAirports `airports.csv` becomes a cached `{IATA: municipality}` table (keeping the last comma part, e.g. "Ota, Tokyo" → "Tokyo"). `AIRPORT_FIXES` overrides odd municipalities (NRT→Tokyo, EGE→Vail…), and the `airport_names` config key overrides those. Unknown codes fall back to showing the code.

### Screen priority (`pick_mode`)

1. **flying**: a calendar flight in progress. Shows "DADA IS FLYING", route, progress bar, time left. Flights home show "COMING HOME!" plus landing time (Denver time); others show "TO <CITY>" plus the flight number.
2. **landed**: a home flight ended less than `landed_minutes` (90) ago: "DADA LANDED! N MIN AGO".
3. **leaving**: any booked flight (any origin) departs within `leaving_soon_hours` (4): "DADA FLIES SOON", "TO <CITY>" or "COMING HOME!" for home flights, countdown, takeoff time (Denver time). Maxwell wants booked flights to beat GPS; on Oct 15 he rejected inferring location from the calendar (stale-GPS overrides were reverted), so GPS alone decides home/away.
3b. **friend flights** (Nov 1; fixed Nov 29): Flighty titles friends' flights with **the friend's name** first, e.g. `Lyle: ✈ SFO→DEN • UA 1230` ("Friend:" was a wrong guess). `parse_flight` treats any `Name: <rest>` title whose rest has ✈ or a route as a friend flight, sets `friend_tag` (upper-case ASCII name) and `name` = `friend_name` ("VISITOR"), or the tag itself if `friend_real_names` (default **true** since Nov 29; tag "FRIEND" always uses `friend_name`). Real calendar (Nov 29): friends' events like `Lyle: ✈ MDW→DEN • WN 3718`, Dada's `✈ DEN→LAS • UA 2316`, plus Google's own duplicates like `Flight to Las Vegas (UA 2316)` with no route and wrong end times; `drop_duplicates()` in `fetch_flights` removes route-less events sharing a flight number with, or departing within 3 h of, a routed one. Dada's own titles start with ✈. Per-person levels (Nov 29): `friend_level(f)` = `friend_levels[TAG]` (settings kind `levels`, `Name=full|light|ignore` lines) else `friend_default_level` ("Everyone else"); old `friend_ignore` names count as ignore; tag FRIEND always uses the default. Per-person scope (Dec 4): `friend_scope(f)` = `friend_scopes[TAG]` else `friend_default_scope`, `home` (only flights touching a home airport) or `all`. `keep_flight()` drops ignored friends before FlightAware sees them and keeps the rest only if `friend_flights` is on and (scope `all` or `touches_home`). Scope-`all` friends also get **landed** wherever they land. The settings page edits all four keys in one **Friends table** (kind `friends`, `friends_table`/`parse_friends`/`friend_rows`; form fields `fr_name_N`/`fr_level_N`/`fr_scope_N` plus `fr_level_default`/`fr_scope_default`; "" = Default, stored only when set); rows = configured names + `SEEN_FRIENDS` (tags seen by `fetch_flights`/the Calendar tab) + 2 blank rows; saving migrates `friend_ignore` into `friend_levels`. In `flight_mode`, light friends only produce **flying_light** while in the air (no leaving/landed): `screen_flying_light` = name (cyan), route, progress bar, divider at 34, then Denver's clock/weather (`snap["home_wx"]`) and HI/LO. `pick_mode` runs `flight_mode()` (flying / landed-into-home / leaving) on Dada's flights first, then friends', so Dada always wins. Friend flights never trigger the "IS HOME!" banner or the away countdown, and say "ON THE WAY!" instead of "COMING HOME!". Long names shorten the title ("VISITOR FLYING", then just the name, `draw_title`). FlightAware live times apply to them too.
3c. **multi** (Dec 14, `multi_flights`, default on): `travelers(snap, now)` runs `flight_mode()` per person (Dada's flights, the visitor's flying/landed, each friend tag's group; tag FRIEND = untitled "Friend: ..." events, so each of those flights is its own traveler (Dec 14 fix, seen live: DEN→TPA + SFO→DEN both "Friend:")) and returns `[(mode, f)]`, Dada first, then the visitor, then friends by flying → landed → leaving. With 2+ of them `pick_mode` returns `("multi", first MULTI_MAX=4)` before the single screens. `screen_multi` splits the panel into bands of 32/21/16 rows: name (Dada YELLOW, others from `MULTI_COLORS`) left, status right (`hm_left` time left, "LANDING", rainbow "LANDED", yellow "IN 2H30", red "CANCELLED"; small bands alternate with "+25M" delays), then origin / dotted progress bar / destination; with 2 bands a third line gives LANDS / TAKEOFF / N MIN AGO, alternating with DELAYED/LATE. Long names drop to 4x6/tom-thumb, then get truncated. Demos `multi_2`, `multi_2_leaving_landed`, `multi_3`, `multi_4`, `multi_4_with_visitor` (replaced `dada_beats_friend`).
3a. **visitor** (temporary override, `visitor` config / settings page): `visitor_plan()` turns the settings (name, location, flight, from/to, depart/arrive as naive ISO strings in **local airport time**, plus `depart_tz`/`arrive_tz` looked up on save by `airport_tz()`: OurAirports coordinates (`.cache/airport_coords.json`) → Open-Meteo `timezone=auto`, cached in `.cache/airport_tz.json`; home airports use `home.tz`; a visitor saved without zones gets them filled in by the data thread) into a flight dict with `name` and `visitor: True`. After Dada's own flying/landed/leaving: during it → **flying**, then **landed** for `landed_minutes` (any destination), and before departure → **visitor** (`screen_visitor` = the away screen with just their city in the header (Maxwell dropped "NAME IS IN": it scrolled too long) and a countdown to their landing: "N DAYS TIL NAME!", "HERE TODAY/TOMORROW" if they're flying to a home airport, else "LANDS ..."). It ends by itself after the landed window. The place is forward-geocoded with Nominatim `/search` (`forward_geocode`, cached as `q:<text>` in geocode.json) in the data thread (`update_visitor`, every `weather_every_s`), defaulting to the departure airport's city. Flight screens use `f.get("name")` instead of `dad_name`; visitor flights home say "ON THE WAY!" instead of "COMING HOME!".
4. **offline**: after `offline_after_s` (90 s) of failure. Shows Denver time and weather plus a message: NO NETWORK / NO INTERNET / NO HA CONNECTIVITY / HA TOKEN REJECTED / HA PERSON NOT FOUND, with a hint line (CHECK WIFI or the Pi's IP). Weather more than 1 hour old is hidden.
5. **home**: "DADA IS HOME!" with pulsing hearts and a rainbow, plus Denver time and weather, only for `home_banner_hours` (6) after his last home flight landed. Otherwise at home → **home_weather** (`screen_home_weather`): clock + current weather (`draw_clock_weather`) and HI/LO on top, divider at 27, then the next 3 days (day name, icon, average of max/min) from `wx["days"]` (Open-Meteo daily, `forecast_days=4`, index 0 = today); nothing below row 55. Falls back to the date if there's no forecast.
6. **away**: flag + city (scrolls if long), big local time, weather icon + temperature, and a countdown to the next flight home. Days are counted as calendar days in Denver time: "N DAYS TIL DADA!" for 2 or more days, then "HOME TOMORROW" / "HOME TODAY!" plus the arrival time. If nothing is booked, the date is shown instead.

Screens 1–3 use the **cached calendar**, so they keep working through an HA outage. A **blinking orange 2×2 dot** in the top-right corner means a partial problem (internet down while HA is OK, a calendar error, or HA failing but still within the grace period).

Other behavior: three brightness periods (`light_period`): day `brightness` 60 from quiet-hours end to sunset, `evening_brightness` 35 from sunset (`sunset()`: NOAA approximation from `home` lat/lon, local, no network) to quiet hours, `night_brightness` 15 during quiet hours `night_start`–`night_end` (20:30–06:30 Denver); `0` blanks the panel; 12-hour clock (`clock_24h` switches it); `rotate` turns the whole image for sideways/upside-down mounting; poll intervals are `location_every_s` / `calendar_every_s` / `weather_every_s`; all text is uppercase ASCII (`ascii_only`).

**Home screen** also shows today's high/low (`hi` / `lo` from Open-Meteo `daily`) on the bottom row (`draw_hilo`); the clock row moves up to baseline 46 when they're there. The whole home screen sits high (DADA baseline 15, IS HOME! 29, divider 33, HI/LO baseline 56) so rows 56–63 stay empty for the frame edge.

**Live flight times** (`fa_*`, `live()`): with `flightaware_key` + `flightaware_enabled`, the data thread's `fa_poll()` looks up one due flight per pass (calendar flights + the visitor's) via `GET https://aeroapi.flightaware.com/aeroapi/flights/{IATA ident}` with header `x-apikey` and `start`/`end` = booked departure ±12 h; it matches origin/destination `code_iata` and the `scheduled_out` closest to the booked time. Schedule (`fa_interval`): none until 24 h before departure, every 3 h until 6 h out, then every 15 min until 30 min after landing; 401/403 back off 1 h, 429 10 min. Results live in `LIVE` keyed by `fa_flight_key()` (ident/origin/**booked** departure, so the key doesn't move when times do). `live(f)` returns a copy with start = actual/estimated **off** (else out/scheduled) and end = actual/estimated **on** (else in), plus `dep_delay`/`arr_delay` (seconds), `cancelled`, `status`. The main loop applies `live()` to every calendar flight; `visitor_plan()` applies it too. **Landing is confirmation-based** (Nov 2, after the wall said "landed" with 7 min of flight left on a stale `estimated_on`): `fa_lookup` stores `landed` = `actual_on`/`actual_in`; `live()` sets `confirmed`; `landed_at(f)` is the real end when confirmed, or estimated end + `LANDING_GRACE_MIN` (45) when FlightAware tracks the flight but hasn't confirmed; `in_air()`/`just_landed()` use it (Dada's, friends' and the visitor's flights). The flying screen shows "LANDING NOW" once the estimate has passed. `fa_interval` polls every `FINAL_EVERY_S` (180 s) from `FINAL_CHECK_MIN` (20) before the expected landing until confirmed, stops once `landed` is set, and gives up 60 min after the estimate. Cancelled flights never become flying/landed and show "CANCELLED" on the leaving screen; delays ≥ `DELAY_SHOW_MIN` (15) alternate "DELAYED …"/"LATE …" with the takeoff/landing line every 2 s. Calls are counted per month in `.cache/fa_usage.json` (shown on the settings page; counts every attempt, including failures and tests). Pricing: $0.005 per call (one result set; we never pass `max_pages`); Maxwell has $10/month free credit and anything over goes to his card, so `flightaware_max_calls` (1600 ≈ $8) stops `fa_poll` (status `limit`) and the test button for the rest of the month. Status `idle` = key set, nothing looked up yet. The settings page's **Test FlightAware** button (`fa_check`, POST `/fa-test`) does one lookup of the next booked flight with a number, else UA1. The AeroAPI field names come from memory plus FlightAware's sample app (their spec was unreachable from the dev sandbox), so `python3 wall.py --fa UA616` prints the real fields for checking.

**Calendar tab** (Dec 4, `/calendar`, `calendar_page` + `explain_events`): live HA calendar read on each load; per event the raw title (`show_hidden` marks Cf/Cc/odd-space chars as `U+XXXX`), parsed flight, and SHOWN (screens + times) or SKIPPED with the reason, in the same order as the real filters (not a flight → duplicate → ignore level → friends off → not touching a home airport → finished). Added after Maxwell thought Lyle's DCA→MDW leg was a bug; it was the Denver-only friend rule. `page_head(tab)` draws the Settings/Calendar tabs. **Settings page** (`start_web`, `SettingsHandler`): Field kinds include `iata` and `datetime` (datetime-local inputs); a rejected save re-renders with the submitted values (`settings_page(form=...)`), secrets excepted. stdlib `ThreadingHTTPServer` in a daemon thread, only when `web_password` is set; port `web_port` (8080). Basic auth (any username) plus a per-process CSRF token on POSTs. `SETTINGS` lists every editable key (dotted keys go inside `home`) with a kind used for both the form and validation in `parse_settings`. `save_settings` merges into `config.json` (keeping other keys, owner, mode 600), updates `CFG` live and sets `REFRESH` so the data thread re-fetches; keys in `RESTART_KEYS` trigger `os.execv` of itself. Secrets are never rendered into the page. `LAST` holds the latest frame + snapshot for the live preview (`/panel.png`) and status table. New config keys should be added to `SETTINGS` too.

### 64×64 layout budget

- **Away:** header rows 0–11 (flag at 1,1; city at x=20, baseline 9); time 9x18B at baseline 27; weather at y=31; divider at y=45; countdown in rows 47–63.
- Everything must fit in 64 px. Check width with `font(name).width(s)`, and preview with `--png` after any layout change.

## Commands

- `sudo python3 wall.py`: normal mode (what the service runs).
- `python3 wall.py --check`: step-by-step diagnostic: network, internet, HA DNS/port/token, person entity + GPS, calendar entity, parsed flights with destination cities, geocoding, weather, which screen it would show now.
- `sudo python3 wall.py --demo`: cycles all demo scenarios, 8 s each. Stop the service first (`sudo systemctl stop flightwall`).
- `python3 wall.py --png DIR`: renders every demo scenario as a dotted-LED PNG at 8× scale, at t=0 and t=1.3. **This is the development loop** and needs no panel: set `font_dir` to a clone of hzeller's `fonts/`. Flags and airports need network access; for offline previews, drop stand-in PNGs in `.cache/flags/<code>.png` and a small `.cache/airports.json`.
- Service: `sudo systemctl restart flightwall`; logs: `journalctl -u flightwall -f`.
- Deploy from the laptop: `scp wall.py mk@<pi-ip>:~/flightwall/ && ssh mk@<pi-ip> "sudo systemctl restart flightwall"`.

### One-time Pi setup (from the chat)

```bash
sudo apt install -y git build-essential python3-dev python-dev-is-python3 python3-pil python3-requests cython3
sudo sed -i 's/^dtparam=audio=on/dtparam=audio=off/' /boot/firmware/config.txt
echo "blacklist snd_bcm2835" | sudo tee /etc/modprobe.d/blacklist-rgb-matrix.conf
sudo sed -i '1 s/$/ isolcpus=3/' /boot/firmware/cmdline.txt   # run once only
git clone https://github.com/hzeller/rpi-rgb-led-matrix
make -C rpi-rgb-led-matrix/examples-api-use
cd rpi-rgb-led-matrix && sudo pip3 install . --break-system-packages
# panel test:
sudo ~/rpi-rgb-led-matrix/examples-api-use/demo -D0 --led-rows=64 --led-cols=64 --led-slowdown-gpio=4
```

## Conventions and preferences

- Keep it a **single file** with no dependencies beyond `requests`, Pillow and the `rgbmatrix` binding.
- Never let the display die: `render()` errors are caught and logged, and data-fetch failures keep the last good values.
- Downloads (flags, airports, geocode) happen only in the data thread, never while drawing.
- Test every visual change with `--png` and actually look at the output before shipping. Add a demo scenario for any new screen.
- Keep `config.json` (the token) out of git. New config keys need a default in `DEFAULTS` plus an entry in `config.example.json`, the README's config table, and `SETTINGS` (the web page).
- Maxwell is technically strong (HA, ESPHome, UniFi, Docker/Unraid, published a HACS integration), so skip the basics. He uses Flighty to track flights and runs UniFi networking.

## Open ideas, not yet requested

- **Flight data API: built Nov 1 (FlightAware AeroAPI).** See "Live flight times" under How wall.py works. Remaining: visitor entry with only date + flight number (times auto-filled) needs AeroAPI `/schedules` (unverified) because `/flights/{ident}` only reaches a couple of days ahead.

- Verify the parser against real Flighty events once HA is reachable, and adjust `ROUTE` if needed.
- Tune `gpio_slowdown` down (2–3) if the panel is clean.
- A "landed in <city>" screen for non-Denver arrivals.
- Enclosure: designed Dec 2 in `enclosure/` (parametric OpenSCAD + STLs, not test-printed). Frame prints face-down; panel held 1.2 mm behind the front by 3 mm corner stops (a full lip would hide edge pixels) and pushed forward by 4 posts on the back brace; Pi 4 on the brace; 2 keyholes. `panel_d` (15) is a guess until measured.
