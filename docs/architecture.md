# FitMon — How the data flows

From a set logged on my phone to an insight I can act on.

```mermaid
flowchart LR
    subgraph SRC["1 · Sources"]
        A["Workouts I log<br/>Hevy &amp; Strong apps"]
        B["Body &amp; activity data<br/>Apple Health export"]
    end

    subgraph ING["2 · Ingestion"]
        C["Daily automatic sync<br/>Hevy API + scheduler"]
        D["One-off history import<br/>CSV export files"]
    end

    subgraph STO["3 · Storage (raw)"]
        E["Untouched copy of my data<br/>Supabase Postgres"]
        F["Record of every run<br/>Run log + health check"]
    end

    subgraph TRF["4 · Transformation"]
        G["Clean up &amp; summarise<br/>dbt"]
    end

    subgraph OUT["5 · Insights"]
        H["Run reports in my inbox<br/>Email alerts"]
        I["Charts &amp; coaching advice<br/>Grafana / Claude API"]
    end

    A --> C
    A --> D
    B -. "parser not built yet" .-> E
    C --> E
    D --> E
    C --> F
    F --> H
    E --> G
    G -.-> I

    classDef done fill:#d5f5dd,stroke:#1e8f4e,stroke-width:2px,color:#0d3b22;
    classDef wip fill:#fdf0d0,stroke:#c98a12,stroke-width:2px,color:#4a3305;
    classDef planned fill:#f4f4f5,stroke:#9aa0a6,stroke-width:2px,stroke-dasharray:5 4,color:#4b5057;

    class A,C,D,E,F,H done;
    class B wip;
    class G,I planned;

    subgraph LEG["Legend"]
        L1["Built &amp; running"]:::done
        L2["Started / placeholder"]:::wip
        L3["Planned"]:::planned
    end
```

---

## Speaker notes

### 1 · Sources
Everything starts with the workouts I actually log on my phone. I use Hevy day to day, and I have older history from Strong, another training app. Both can hand over their data — Hevy through its official API, and both through a plain export file. A second source, Apple Health, would add body and activity context like steps, heart rate and sleep; the slot for it exists in the project but the parser has not been written yet.

### 2 · Ingestion
There are two ways data gets in. The everyday path is fully automatic: once a day my Mac wakes up and asks the Hevy API "what changed since last time?", then pulls only the new or edited workouts. The second path is a one-off bulk import of an export file, which is how years of past training got loaded in the first place. Both paths are safe to re-run — re-importing the same workout updates the existing record instead of creating a duplicate.

### 3 · Storage (raw)
Everything lands in a Postgres database hosted on Supabase, stored exactly as the source gave it to me — nothing is cleaned or edited on the way in. That rule matters: if I later discover I interpreted a field wrongly, the original is still there to re-derive from. Alongside the data, the system keeps a log of every single run: when it started, whether it succeeded, how many rows moved, and whether it was triggered by me or by the scheduler. A separate hourly check reads that log and notices if the pipeline has gone quiet for more than a day.

### 4 · Transformation
This is the step that turns raw records into something worth looking at — standardising exercise names, fixing units, and rolling sets up into weekly volume, personal bests and training frequency. The plan is to do this with dbt, a tool that expresses each transformation as a versioned, testable step. **This stage is not built yet** — it is the next major piece of work, and today the pipeline stops at raw storage.

### 5 · Insights
One output already works: every sync sends me an email summary, and I get warned if the pipeline silently stops. The bigger payoff is still ahead — dashboards showing strength progress, training volume and a consistency heatmap, and eventually coaching suggestions about when to push and when to back off. Those depend entirely on the transformation stage, which is why it is the priority.

**The 30-second version:** my phone logs the workout, the system fetches it automatically every day, stores an untouched copy, and — once the middle step is built — turns it into progress charts and training advice.

---

## Where the code contradicts CLAUDE.md, and where I guessed

Findings from reading the repo on 2026-09-29. Nothing was modified.

### Contradictions

1. **The entire dbt layer does not exist.** `CLAUDE.md` lists `dbt/models/staging/stg_workouts.sql`, `stg_sets.sql`, `fct_strength_prs.sql`, `fct_workout_volume.sql`, `fct_workout_frequency.sql` and `dbt/seeds/dim_exercises.csv` as "Stub", implying files are present. [dbt/](dbt/) is an **empty directory** — no models, no seeds, no `dbt_project.yml`, and `dbt-core` is not in [pyproject.toml](pyproject.toml). I therefore drew the whole transformation stage as *planned*, not *stub*. The `staging` and `marts` schemas described in CLAUDE.md likewise do not exist in the database setup scripts.
2. **The `meta` schema is undocumented.** [utils/create_meta_tables.sql](utils/create_meta_tables.sql) creates `meta.ingestion_log`, which the health check and incremental-sync cursor both depend on, but CLAUDE.md's "Schemas in Supabase" section lists only `raw`, `staging` and `marts`.
3. **`raw.cardio_sets` is undocumented.** CLAUDE.md's raw-tables table lists three tables; the SQL creates four.
4. **Strong is a first-class source, but CLAUDE.md never mentions it.** CLAUDE.md describes ingestion as "CSV / Hevy API" only, yet [src/ingestion/sources/strong.py](src/ingestion/sources/strong.py) is a full 360-line ingestor with German and English column maps, and `ingest-csv` requires a `--source` flag. I showed Strong in the diagram.
5. **`raw.workout_sessions` key column.** CLAUDE.md names `hevy_workout_id` as the key; the actual primary key is `workout_session_id` (a generated UUID), with `hevy_workout_id` as a `UNIQUE` upsert conflict key. Not visible in the diagram, but worth fixing in the doc.
6. **Python version.** CLAUDE.md says "Python 3.11+"; [pyproject.toml](pyproject.toml) requires `>=3.14`.
7. **`duckdb` is a declared dependency** despite the "Supabase (Postgres) only — no SQLite, no other databases" constraint. It is not imported anywhere in [src/](src/) — most likely it is for notebook EDA, but the constraint as written doesn't allow for it.
8. **CLI command names.** CLAUDE.md documents `parse-health` and `make install-cron`/`make test-cron`; `parse-health` is **not registered** in [src/cli.py](src/cli.py) (consistent with the parser being unwritten). The cron targets do exist.

### Places I guessed

- **Apple Health shown as amber, not grey.** [src/ingestion/ingest_apple_health_data.py](src/ingestion/ingest_apple_health_data.py) exists but is a **0-byte file** — zero implementation. I read "file created, work not started" as *started/placeholder* rather than *planned*. If you'd rather it read as purely planned, move node `B` from the `wip` class to `planned`.
- **Grafana and the Claude API appear nowhere in the code** — no config, no dependency, no client. They come only from [README.md](README.md)'s tech-stack table and roadmap. I drew them as planned, merged into one node to stay inside the node budget.
- **I merged dbt staging and marts into a single "Clean up & summarise" node.** Splitting them adds a distinction a non-technical audience won't use, and neither layer exists yet.
- **I showed the email alerting as an Insights-stage output.** Architecturally it is operational monitoring rather than fitness analytics, but it is the only thing the pipeline currently delivers to a human, so leaving it out would make the diagram look like it produces nothing.
- **"Daily automatic sync" is a simplification.** launchd cannot fire while the Mac is asleep, so the 14:00 run is really "at 14:00, or as soon as the machine next wakes" — documented as a known, accepted limitation in `.claude/state.md`. I judged that too fine a detail for a 30-second slide.
