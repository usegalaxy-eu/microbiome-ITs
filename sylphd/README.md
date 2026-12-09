# sylphd

[`sylphd`](https://github.com/Abrinca/sylphd) is a server and web app around
[sylph](https://github.com/bluenote-1577/sylph): it profiles sequencing reads
(taxonomic and sequence abundances, unknown fraction) and identifies the
closest genomes of an assembly or MAG at 95 % ANI. Reads and assemblies are
**sketched in the browser** (WebAssembly); only the sketch - a few MB even for
tens of GB of reads - is uploaded to the server.

License: **AGPL-3.0-or-later** (upstream `LICENSE`). sylph and pysylph are MIT;
the GTDB-derived metadata has its own terms, GlobDB is CC BY-SA 4.0.

## No fork: upstream image + upstream web app

Like `libreqda` and `gephi-lite`, sylphd needs no `galaxy-it-adaptations`
fork:

- the **runtime stage** starts from upstream's image
  `abrincagenomics/sylphd:<version>` (server + native client);
- the **web app** (`web/` of the release tag) is copied in unchanged, except
  for `config.js`, which upstream points at its public server. Our
  [`docker/config.js`](docker/config.js) points it at `./api` on its own
  origin instead;
- the **WebAssembly sketcher** is not committed upstream (`web/wasm/` is
  gitignored), so the first build stage clones the release tag and builds it
  with upstream's `rust/sylphd-wasm/build.sh` (`wasm32-unknown-unknown`,
  `wasm-bindgen-cli` at the version pinned in `rust/Cargo.toml`, `wasm-opt`).

Bumping the version is `SYLPHD_VERSION` in the `Dockerfile` and the
`Makefile` (and `WASM_BINDGEN_VERSION` if upstream changes the pin).

## Layout inside the container

```
browser ──► :8080 Caddy ─┬─ /         upstream web app (static files)
                         └─ /api/*    127.0.0.1:8765 sylphd serve (prefix stripped)
```

`sylphd serve` holds the database and answers `/info`, `/profile`,
`/assembly`, `/contigs`. Page and API share one origin, so no CORS setup is
needed, and the API is not reachable from outside the container except through
Caddy. sylphd has no authentication by design; the interactive-tool URL is the
access boundary, as for the other tools here.

[`docker/entrypoint.sh`](docker/entrypoint.sh) (`sylphd-gxit`) passes its
arguments to `sylphd serve`, waits until the API answers `/health` (large
databases take a while to load) and only then starts Caddy, so the session
never opens on a "server unreachable" page.

## Databases: the existing sylph data managers

The wrapper reuses the data tables of the two sylph data managers in
[bgruening/galaxytools](https://github.com/bgruening/galaxytools/tree/master/data_managers),
so a server that already runs the regular sylph tools needs nothing new:

| data manager | data table | used for |
| --- | --- | --- |
| `data_manager_sylph_database` | `sylph_databases` (`value, name, path, clade, sylph_tax_identifier, version`) | `--db value=path` (a `.syldb`) |
| `data_manager_sylph_tax_database` | `sylph_tax_database` (`value, name, path, version`) | folder of sylph-tax metadata files |

sylphd wants its own metadata SQLite (`--meta`) rather than sylph-tax files,
so when the optional *sylph-tax taxonomy files* input is set, the job first
builds one in the working directory:

```bash
sylphd setup -q --taxonomy <sylph_tax_identifier> --cache-dir <sylph_tax_database path> -o sylphd_meta.sqlite
```

`--cache-dir` is only read: the data manager has already downloaded the files,
so this works offline and from a read-only mount (tested with `--network none`;
~2 s for UHGV). If the identifier is unknown to sylphd, the session starts
without taxonomy (genome hits only) and the log says so. Without the taxonomy
input the profile lists the detected genomes but no lineages.

**Deployment note:** the data manager directories (database files and the
sylph-tax folder) must be mounted read-only into the job container (Docker
`volumes` of the interactive-tool destination).

**Limitation:** the data manager installs plain `.syldb` databases only (GTDB
r214/r220, OceanDNA, SMAG, fungi, TARA, IMG/VR). sylphd holds a plain database
entirely in RAM and scans it for every sample, so GTDB r220 c200 (13.1 GiB)
needs about that much memory; the c1000 variant (2.6 GiB) is the light option.
The two-stage `.syl2db` databases that keep sylphd at 6 GiB for GTDB r232
would need a new option in `data_manager_sylph_database` (the regular
`sylph profile` tool cannot read them).

### Resources

| database | size | RAM (upstream measurement) |
| --- | --- | --- |
| UHGV c200 (test) | 217 MiB | ~0.3 GiB |
| GTDB r220 c1000 (data manager) | 2.6 GiB | ~3 GiB (plain: held in RAM) |
| GTDB r220 c200 (data manager) | 13.1 GiB | ~14 GiB (plain: held in RAM) |
| GTDB r232 two-stage (not in the data manager) | 18.7 GiB | 6 GiB |

Two-stage databases keep only a screening index in RAM. `GALAXY_SLOTS` sets
`--max-jobs` (concurrent profiles); 2 cores are enough.

## Build, run, test

```bash
make docker      # builds sylphd-gxit:latest and tags quay.io/galaxy/sylphd-gxit:{1.0.0,latest}
make test-db     # downloads the 217 MiB UHGV test database + its sylph-tax file into tests/data/ (gitignored)
make check       # web app, config.js, wasm and proxied /api/info answer HTTP 200
make smoke       # profiles tests/fixtures/crass_R{1,2}.fq.gz through the proxy
make it          # interactive run on http://127.0.0.1:8080 with the test database
```

`tests/fixtures/` holds 6,000 simulated read pairs (~280 kB per file) from
crAssphage (NC_024711.1, present in UHGV), made with
[`tests/make_fixtures.py`](tests/make_fixtures.py).

### Measured locally (UHGV, sylphd 0.10.0)

| step | time |
| --- | --- |
| container start incl. database load | 1.8 s, 290 MiB RAM |
| browser sketching (Chrome, 80k read pairs) | 0.31 s (~26 MB/s) |
| server-side profile | 23-90 ms |
| native client, 1M read pairs (plain or gz) | ~2 s |

Projected browser time: 2-5 M read pairs ~10-20 s, 20-50 M read pairs
~1.5-4 min. GTDB is not measured yet; the database load (cold read from
shared storage) is expected to dominate the session start.

## Local end-to-end test in Galaxy

```bash
make docker
make planemo PLANEMO=~/miniforge3/envs/planemo/bin/planemo   # dev Galaxy on http://localhost:9090
```

`make planemo` runs `planemo serve --docker --biocontainers` on a temporary
copy of `gxit/` whose test `.loc` files point at the absolute `tests/data/`
path (planemo mounts `--docker_extra_volume` paths at the same location inside
the job container).

Run **sylphd** with the *UHGV gut vOTUs (c200, test)* database and the
*sylph-tax files (test: UHGV only)* taxonomy, then open
**Interactive Tools → sylphd** (enter through
`/interactivetool_entry_points/list`, not a pasted `/display` URL). In the
app, choose *Reads* and drop `tests/fixtures/crass_R1.fq.gz` and
`crass_R2.fq.gz`.

Tested with Galaxy 26.0 (planemo serve): the job builds the taxonomy SQLite and
starts the server within seconds, the entry point opens in Galaxy's iframe via
`<token>.ep.interactivetool.localhost`, and the test reads give 4 crAssphage
vOTUs (95-97 % ANI) with the UHGV lineage chart (vOTU → vFAM) and sylphmpa
downloads.

## Galaxy integration status

- inputs: the database and optional taxonomy (data tables); no history datasets - files are picked
  in the browser, which is what keeps the reads local;
- outputs: the server log only. Results are downloaded from the app (TSV,
  JSON, `.sylphmpa`, `.sylsp`) and uploaded to the history by hand.

Possible next steps: stage history reads and profile them at startup with the
bundled native client (`sylphd profile --url http://127.0.0.1:8765`), writing
TSV/JSON outputs; a send-to-Galaxy button would need a fork of the web app.
