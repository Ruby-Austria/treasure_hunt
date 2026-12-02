# Treasure Hunt

A location-based treasure hunt platform for conferences, built with Rails 8.1. Originally created for [RubyConf Austria 2026](https://rubyconf.at), where attendees explored Vienna solving GPS-verified clues, and now open source so **any conference organizer can run their own hunt**.

**Live instance:** [hunt.rubyconf.at](https://hunt.rubyconf.at) — the original RubyConf Austria deployment, kept online as a reference.

Players walk the city with their phones: each clue unlocks when they get close to the real location. Teams, hints on cooldowns, live leaderboards, a real-world treasure endgame — all as an installable progressive web app that keeps working on shaky venue WiFi.

## For conference organizers

You don't need to be a Rails developer to run this. The short version:

1. **Clone and configure.** Edit [`config/conference.yml`](config/conference.yml) — event name, city, dates, theme color, logo. That's the whole rebrand.
2. **Create your hunts.** Deploy, log in as admin, and build hunts and clues in the admin UI — or write them as seed files.
3. **Learn from a real example.** [`examples/rubyconf-austria/`](examples/rubyconf-austria/) contains the two actual hunts that ran in Vienna (35 stops across the city, hand-validated coordinates and radii, hints tuned over weeks of playtesting). Read it to see what a good hunt looks like, or load it to try the app:
   ```bash
   bin/rails runner examples/rubyconf-austria/seeds.rb
   ```
4. **Deploy.** Pick your platform:
   - **Railway** — `railway.toml` included; create a project from this repo, add a PostgreSQL plugin, done.
   - **Kamal** — `config/deploy.yml` included for any VPS with Docker.

   Player traffic at a conference is a few hundred phones — a small box is plenty.

### Design guidance

Writing good clues is the hard part, and it's not a code problem. See [`db/data/hunts_draft.md`](db/data/hunts_draft.md) and [`db/data/vienna_locations.md`](db/data/vienna_locations.md) for the working notes behind the Vienna hunts, including the hint policy (never name the place in a hint) and how radii were tuned per landmark.

## Features

- **GPS treasure hunts** — sequential clue solving with proximity-based verification
- **Team play** — form teams, share progress, claim treasure together
- **Hint system** — reveal hints with cooldown timers
- **Temperature feedback** — cold / closer / warm / hot proximity indicators
- **Live leaderboard** — per-hunt rankings
- **Treasure endgame** — solve all clues to reveal a real-world treasure location
- **Admin UI** — manage hunts, clues, locations, and attendees without touching code
- **Installable PWA** — home-screen app with offline support via service worker

## Tech stack

- **Backend:** Ruby 4.0 / Rails 8.1 / PostgreSQL
- **Frontend:** Hotwire (Turbo + Stimulus) / Tailwind CSS
- **Infra:** Docker + Kamal or Railway, Solid Queue/Cache/Cable
- **CI:** GitHub Actions

## Development

```bash
bin/setup                 # install deps, create db, seed
bin/rails runner examples/rubyconf-austria/seeds.rb   # load the example hunts
bin/dev                   # run the app (Procfile.dev)
bin/rails test            # test suite
```

Default admin login after seeding: `admin@treasurehunt.io` / `admin123456` (override with `ADMIN_PASSWORD`, change immediately in production).

Credentials: a placeholder `config/credentials.yml.enc` ships with a local `config/master.key` (gitignored). Regenerate before production with `EDITOR="nano" bin/rails credentials:edit`.

## Benchmarks: three implementations compared

The same treasure hunt exists three times: the original [Rails app](https://github.com/Ruby-Austria/treasure_hunt) and its ports to [Laravel for Rust](https://github.com/misabegovic/treasure_hunt_laravel_rust) and to [Carlos / Rastrillo in Go](https://github.com/misabegovic/treasure_hunt_carlosframework). This section is the same in all three READMEs. It was measured on 2 December 2026, at Rails `37d632e`, Laravel for Rust `592b1f9` and Carlos `fad118e`.

### How it was measured

- **One machine:** 4 vCPUs, 16 GB RAM, Linux. The load generator ([hey](https://github.com/rakyll/hey)) shared those cores. Absolute numbers would be higher on dedicated hardware; compare the ratios.
- **Each app ran as its production setup ships it,** on its own database, seeded with the Vienna example hunts and the admin user:
  - **Rails:** Ruby 4.0.10 with YJIT and jemalloc, Thruster in front of Puma (one process, three threads, the shipped defaults), Solid Queue inside Puma, PostgreSQL 16.
  - **Laravel for Rust:** the release binary with the Inertia SSR server (Node) beside it, plus the queue worker and Reverb, PostgreSQL 16.
  - **Carlos:** the release binary, with SQLite inside the process.
- **The same screens in each app,** signed in as the admin with one adventure in progress. Each run lasted 10 s after a 2 s warm-up. Every request in every run answered 200.

### Server performance

Median latency with one client (ms) / throughput with 50 concurrent clients (requests/s):

| Screen | Rails | Laravel for Rust | Carlos |
|---|---|---|---|
| Landing | 3.4 / 325 | 2.2 / 1,733 | 0.5 / 5,957 |
| Sign-in | 2.4 / 541 | 1.8 / 2,602 | 0.3 / 18,584 |
| Dashboard | 8.1 / 136 | 2.8 / 1,281 | 1.1 / 2,538 |
| Hunt brief | 5.3 / 177 | 2.8 / 1,301 | 1.0 / 2,412 |
| Adventure | 7.7 / 168 | 3.7 / 1,003 | 0.9 / 3,019 |
| Leaderboard | 5.4 / 191 | 3.1 / 1,199 | 1.2 / 1,520 |
| Admin dashboard | 5.5 / 197 | 3.7 / 1,033 | 0.9 / 2,621 |

| With 50 concurrent clients | Rails | Laravel for Rust | Carlos |
|---|---|---|---|
| p99 latency across the screens | 120–560 ms | 52–111 ms | 15–70 ms |
| Server CPU time per request | 2.5–8.1 ms | 0.8–2.3 ms | 0.1–1.7 ms |

A successful location check is the game's main action. It took a median of 11.8 ms in Rails (a JSON answer), 5.6 ms in Laravel for Rust and 2.0 ms in Carlos (12 checks each, spaced past the 3 s anti-cheat window). Both ports redirect back afterwards, so the browser then loads the page.

### Resources and operations

| | Rails | Laravel for Rust | Carlos |
|---|---|---|---|
| Memory after load, all app processes (PSS) | 427 MB: web 178, Solid Queue 249 | 205 MB: web 53, SSR 87, queue 34, Reverb 32 | 131 MB in one process (76 MB idle) |
| Separate database server | PostgreSQL | PostgreSQL | none (a SQLite file) |
| Cold boot to the first 200 | 1.5 s | 35 ms, plus 0.2 s for the SSR server and 29 ms to migrate | 140 ms, migrations included |
| Docker image, on disk / compressed | 919 MB / 246 MB | 912 MB / 220 MB | 41 MB / 10.7 MB |
| Docker build from scratch | 70 s | 254 s | 33 s |
| Production dependencies | 101 gems, 5 importmap pins | 415 crates, 66 npm packages (257 with dev tools) | 30 Go modules |

### Frontend

Weight of a first visit with an empty cache, in kB over the network:

| | Rails | Laravel for Rust | Carlos |
|---|---|---|---|
| Landing / adventure / admin dashboard | 212 / 200 / 75 | 718 / 693 / 585 | 261 / 266 / 132 |
| JavaScript on a player screen | 57 | about 460 | 7–12 (37 on the live leaderboard) |
| CSS / fonts | 17 / 114 | 68 / 121 | 72 / 159 |
| Compressed responses | yes (Thruster) | no | the framework's files only |

Lighthouse 12, median of three runs. Each cell shows the performance score, then the Largest Contentful Paint time:

| | Rails | Laravel for Rust | Carlos |
|---|---|---|---|
| Desktop: landing / adventure | 99 / 99 · 0.74–0.77 s | 97 / 97 · 1.0 s | 100 / 100 · 0.60–0.68 s |
| Mobile, throttled: landing / adventure | 93 / 91 · 2.8 s | 69 / 69 · 4.9–5.2 s | 94 / 91 · 2.9–3.0 s |
| Accessibility · best practices | 96 · 100 | 96–100 · 100 | 96–100 · 100 |

### Codebase and tests

Lines of code counted with [scc](https://github.com/boyter/scc), without docs, generated files or vendored files:

| | Rails | Laravel for Rust | Carlos |
|---|---|---|---|
| Server code | 1.3k Ruby (app, config, lib) | 3.1k Rust | 4.6k Go |
| Views and frontend | 2.5k ERB, 0.5k JS | 4.1k TypeScript (React) | 0.9k templates, 1.2k CSS, 0.1k JS |
| Migrations | 3.7k Ruby (83 migration and schema files) | 0.2k | 0.1k |
| Tests | 4.2k lines: 419 tests + 9 system tests | 2.1k lines: 116 tests | 2.2k lines: 81 tests + perf and browser tests |
| Test suite run | 10.6 s, plus 8.9 s for the system tests | 3 s | 2.5 s |
| Full CI gate, cold / warm cache | 28 s (lint, audits, tests; no compiling), plus 15 s for the system tests | 115 s / 8 s | 156 s / 20 s (`make ci`) |
| Rebuild after a one-line change | not needed | 3.7 s debug, 40 s release | 0.4–1.5 s |

### Feature parity

The game rules are the same in all three: a 150 m GPS accuracy limit, 3 s between checks, 2-minute claim tokens, a 30-minute hint cooldown, a 50 m default unlock radius, shared team progress, and the treasure photo watermarked with the player's email. The main differences:

| | Rails | Laravel for Rust | Carlos |
|---|---|---|---|
| Frontend | Hotwire (Turbo + Stimulus), Tailwind | Inertia + React + TypeScript with SSR, Tailwind | Server-rendered templates that work without JavaScript (except sign-in's proof of work) |
| Gameplay requests | JSON endpoints | Inertia form posts, no JSON API | HTML form posts |
| Live leaderboard | No, the page refreshes | Yes, over WebSockets (Reverb) | Yes, pushed from the app process |
| Background processes | Solid Queue | Queue worker and Reverb | None |
| Destructive actions | Confirmation modals | Confirmation modals | A confirmation page each |

Both ports dropped the unused hunt price and made the estimated duration and each clue's title and riddle editable. Each port's `docs/decisions.md` lists every deliberate difference from Rails.

### Caveats and known gaps

- **Rails** runs one Puma process, the shipped default, so it uses about one core. Setting `WEB_CONCURRENCY` to the core count would raise its throughput, at the cost of memory.
- **Laravel for Rust** serves its HTML, JavaScript and CSS uncompressed: its JavaScript is 536 kB raw and 155 kB gzipped. This is most of its gap on mobile. Its image also carries all of `node_modules` (349 MB, dev tools included) and an unstripped 58 MB binary.
- **Carlos** compresses only the framework's own files. Its `app.css` (69 kB, 13 kB gzipped) and its HTML go out uncompressed, and its self-hosted fonts are served with `Cache-Control: no-cache`. On CARLOS the platform's edge may compress responses; these numbers come from the binary directly. The repository has no CI workflow yet, so `make ci` runs only locally.
- Rails' system tests broke on current Chrome: Capybara 3.40 resets the browser with a `*` origin that Chrome now rejects. `test/application_system_test_case.rb` works around it, and the timings above were taken with that fix.
- Docker build times include pulling the base images. The Rust and Go timings start from an empty build cache.

## Contributing

Issues and pull requests welcome. If you ran a hunt at your conference, tell us about it — and consider contributing your hunt as another example under `examples/`.

## License

[MIT](LICENSE). Originally built by [Muhamed Isabegovic](https://muhamed.at) for RubyConf Austria 2026.
