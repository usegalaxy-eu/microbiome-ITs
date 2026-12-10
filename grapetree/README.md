# GrapeTree

[GrapeTree](https://github.com/achtman-lab/GrapeTree) is an interactive viewer
for minimum spanning trees and phylogenies of bacterial isolates, built by the
Achtman lab for [EnteroBase](https://enterobase.warwick.ac.uk). It builds trees
from cgMLST/MLST/SNP allele profiles (MSTreeV2, MSTree, NJ, RapidNJ) and lets
you colour, collapse and annotate them with metadata.

License: **GPL-3.0** (upstream `LICENSE`).
Paper: Zhou et al. 2018, *Genome Research*,
[doi:10.1101/gr.232397.117](https://doi.org/10.1101/gr.232397.117).

In Galaxy it complements the existing command-line tools: chewBBACA produces
allele profiles and the `grapetree` tool (bgruening) builds Newick trees, but
neither lets you explore the result with metadata.

## Installed from PyPI: no fork, no app changes

The image installs the release that upstream publishes on PyPI
(`grapetree==3.0.0`) into `python:3.12-slim`. Upstream ships a Dockerfile but
publishes no image, and its `CMD` starts the server directly; this image has no
`ENTRYPOINT` or `CMD`, so Galaxy's job script runs and the tool's `<command>`
starts GrapeTree under gunicorn.

`six` is installed explicitly: `ete3` imports it, but grapetree 3.0.0 does not
declare it, so `grapetree` fails right after a clean `pip install grapetree`.

## How the datasets get into the app

GrapeTree's page already reads `?tree=<url>&metadata=<url>` and loads both on
start-up. The tool uses that loader instead of patching the application:

1. The `<command>` links the selected datasets into `./galaxy/` (`tree`,
   `metadata`). For allele profiles it first runs
   `grapetree --profile ... --method ...` and writes the tree to the `tree_out`
   output, which is linked as `galaxy/tree`.
2. A generated `galaxy_grapetree.py` imports upstream's Flask app and adds one
   route, `/galaxy/<name>`, that serves those two files (nothing else).
3. The same file redirects a plain request for `/` to `/?tree=galaxy/tree`
   (plus `&metadata=galaxy/metadata` when metadata was staged). In the
   "start empty" mode nothing is staged, so `/` serves the empty page. The
   entry point therefore has no `<url>`: it is the same for every run.

The page posts to the root-absolute `/maketree` (tree building from profiles
dropped into the browser), so the entry point uses `requires_domain="True"`.

Flask sends no `X-Frame-Options` or CSP headers, so the page renders inside
Galaxy's cross-origin iframe without any changes.

## Inputs and outputs

| Start from | Inputs | Output |
| --- | --- | --- |
| A tree | Newick / NHX / Nexus, or a GrapeTree JSON saved earlier (restores layout, colours, metadata) | none |
| Allele profiles | tab-separated profiles (or aligned FASTA) and a tree-building method | the built tree (`newick`), written when the session ends |
| Nothing | - | none |

An optional metadata table (TSV/CSV; `ID` column or first column = leaf names)
colours the nodes.

Everything else stays in the browser: *Save GrapeTree* (JSON), *Save as Newick
Tree* and *Download SVG* download to the user's computer. Writing those back to
the history would need a send-to-Galaxy handler in a fork, like the other tools
here use.

Geocoding (OpenStreetMap Nominatim) and *Send to MicroReact* call external
services; they fail on compute nodes without outbound internet access.

## Build and run

```bash
make docker    # builds grapetree-gxit and tags quay.io/galaxy/grapetree-gxit:{3.0.0,latest}
make check     # starts the container, checks GET / and builds a tree via POST /maketree
make it        # interactive run on http://127.0.0.1:8000
```

## Local end-to-end test

```bash
planemo serve --galaxy_root ~/git/galaxy --port 8080 --docker --biocontainers \
    grapetree/gxit/
```

Upload `simulated_data.profile` and `simulated_data.metadata.txt` from upstream's
[`examples/`](https://github.com/achtman-lab/GrapeTree/tree/master/examples)
(the metadata file has old Mac `\r` line endings; GrapeTree reads them, but
convert to `\n` if Galaxy should show it as tabular), run **GrapeTree** with
*Allele profiles*, then open it from **Interactive Tools**.

Tested on 2026-12-09 with `planemo serve` and the local Galaxy:

- *Allele profiles* + metadata: tree built with MSTreeV2, opened in the Galaxy
  iframe coloured by `Country`; after stopping, `tree_out` is in the history as
  `newick`.
- *A tree* (Newick): entry point `.../?tree=galaxy/tree`, tree shown.
- *Nothing*: entry point without query string, empty GrapeTree.
- 2026-12-10, after moving the start-up logic into `galaxy_grapetree.py`: in
  the image, `/` redirects (relative `Location`) to `?tree=galaxy/tree`, or to
  `?tree=galaxy/tree&metadata=galaxy/metadata`, depending on what was staged,
  and serves the empty page when nothing was staged.
- In the image: all four methods build trees from the example profiles;
  a GrapeTree JSON (`examples/ParaC_Ragna.json`) restores layout and colours.
