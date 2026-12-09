# GrapeTree (https://github.com/achtman-lab/GrapeTree, GPL-3.0) is installed
# unchanged from the release that upstream publishes on PyPI. There is no fork:
# the Galaxy adaptations (serving the staged datasets and opening them on
# start-up) live in the tool XML, see gxit/interactivetool_grapetree.xml.
#
# Upstream ships a Dockerfile but publishes no image, and its CMD starts the
# server directly. Galaxy instead appends a job script to the container
# command, so this image has no ENTRYPOINT and the tool's <command> starts
# GrapeTree itself.
FROM python:3.12-slim

ARG APP_VERSION=3.0.0

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

# procps: `ps`, which Galaxy's job scripts expect to find.
# six: needed by ete3 at import time, but not declared by grapetree 3.0.0 on
# PyPI; without it `grapetree` fails right after a clean install.
RUN apt-get update \
    && apt-get install -y --no-install-recommends procps \
    && rm -rf /var/lib/apt/lists/* \
    && python -m pip install --no-cache-dir "grapetree==${APP_VERSION}" six gunicorn \
    && python -c "import grapetree.module, os; \
assert os.path.isfile(os.path.join(grapetree.module.asset_root, 'MSTree_holder.html'))" \
    && grapetree --help > /dev/null

ENTRYPOINT []
CMD []
