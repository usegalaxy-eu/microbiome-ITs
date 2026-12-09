# sylphd is not vendored: the Dockerfile clones the release tag of
# https://github.com/Abrinca/sylphd to build the web app's WebAssembly
# sketcher, and the runtime stage starts from upstream's own image
# abrincagenomics/sylphd. There is no fork: the only Galaxy adaptation is the
# web app's config.js (docker/config.js), which is replaced at build time.

# Must match ARG SYLPHD_VERSION in the Dockerfile.
SYLPHD_VERSION=0.10.0

# These must produce the image the tool XML asks for
# (<container type="docker">quay.io/galaxy/sylphd-gxit:1.0.0</container>),
# otherwise Galaxy pulls the published image instead of the local build.
docker_name=sylphd-gxit
docker_repo=quay.io/galaxy
# Must match <port> in gxit/interactivetool_sylphd.xml, ARG PORT in the
# Dockerfile and the listen address in docker/Caddyfile.
internal_port=8080
port=-p 127.0.0.1:$(internal_port):$(internal_port)
WEB_TAG=1.0.0
WEB_TARGET=${docker_repo}/${docker_name}:${WEB_TAG}
WEB_LATEST=${docker_repo}/${docker_name}:latest

# Test database: the smallest sylph database (UHGV gut vOTUs, c200, 217 MB).
# Kept in tests/data/ (gitignored, excluded from the build context).
TEST_DATA=tests/data
TEST_DB=uhgv_c200_dbv1.syldb
DB_ARGS?=--db uhgv=/db/$(TEST_DB)

re: clean docker

docker:
	@echo "== building $(docker_name):latest (sylphd $(SYLPHD_VERSION))"
	@docker build --build-arg SYLPHD_VERSION=$(SYLPHD_VERSION) -t $(docker_name):latest .
	@docker tag $(docker_name):latest ${WEB_TARGET}
	@docker tag $(docker_name):latest ${WEB_LATEST}

# Downloads the test database with upstream's own downloader (resumable).
# The sylph-tax file goes to taxonomy/, mirroring the folder that
# data_manager_sylph_tax_database creates (see gxit/test-data/*.loc).
test-db: $(TEST_DATA)/$(TEST_DB) $(TEST_DATA)/taxonomy/uhgv_default_metadata.tsv.gz
$(TEST_DATA)/$(TEST_DB):
	@mkdir -p $(TEST_DATA)
	docker run --rm -u $$(id -u):$$(id -g) -v $(CURDIR)/$(TEST_DATA):/data \
	    abrincagenomics/sylphd:$(SYLPHD_VERSION) \
	    sylphd download --database $(TEST_DB) --outdir /data
$(TEST_DATA)/taxonomy/uhgv_default_metadata.tsv.gz:
	@mkdir -p $(TEST_DATA)/taxonomy
	docker run --rm -u $$(id -u):$$(id -g) -v $(CURDIR)/$(TEST_DATA)/taxonomy:/data \
	    abrincagenomics/sylphd:$(SYLPHD_VERSION) \
	    sylphd download --taxonomy UHGV_default --outdir /data

# standalone run, without Galaxy: http://127.0.0.1:8080
# Use another database with: make it DB_DIR=/path DB_ARGS="--db gtdb=/db/x.syl2db --meta /db/x.sqlite"
DB_DIR?=$(CURDIR)/$(TEST_DATA)
it: test-db
	docker run -it --rm $(port) -v $(DB_DIR):/db:ro $(docker_name):latest sylphd-gxit $(DB_ARGS)

d: test-db
	docker run -d $(port) -v $(DB_DIR):/db:ro --name sylphd-dev $(docker_name):latest sylphd-gxit $(DB_ARGS)

sh:
	docker exec -it `docker ps --filter ancestor=$(docker_name):latest -q | head -1` bash

log:
	docker logs -f `docker ps --filter ancestor=$(docker_name):latest -q | head -1`

stop:
	docker stop `docker ps --filter ancestor=$(docker_name):latest -q | head -1`

# Is the web app and the proxied API answering on the published port?
check: test-db
	docker run --rm -d --name sylphd-check $(port) -v $(DB_DIR):/db:ro $(docker_name):latest sylphd-gxit $(DB_ARGS)
	@for i in $$(seq 1 40); do \
	    if curl -sSf -o /dev/null http://127.0.0.1:$(internal_port)/api/info 2>/dev/null; then \
	        echo "GET /api/info -> HTTP 200 after $$((i * 3))s"; ok=1; break; \
	    fi; \
	    if ! docker ps --format '{{.Names}}' | grep -qx sylphd-check; then \
	        echo "the container exited before answering"; break; \
	    fi; \
	    sleep 3; \
	done; \
	if [ -n "$$ok" ]; then \
	    for p in / /config.js /wasm/sylph_sketch_bg.wasm; do \
	        code=$$(curl -s -o /dev/null -w '%{http_code}' http://127.0.0.1:$(internal_port)$$p); \
	        echo "GET $$p -> HTTP $$code"; [ "$$code" = 200 ] || ok=; \
	    done; \
	fi; \
	if [ -z "$$ok" ]; then echo "FAILED"; fi; \
	docker logs sylphd-check 2>&1 | tail -10; \
	docker rm -f sylphd-check > /dev/null; \
	test -n "$$ok"

# End-to-end profile through the proxy: simulated crAssphage reads (in UHGV)
# are sketched by the native client and profiled by the containerised server.
smoke: test-db
	@sh tests/smoke_test.sh $(docker_name):latest $(DB_DIR) $(SYLPHD_VERSION)

# Dev Galaxy with this tool (planemo serve). planemo mounts extra volumes at
# the same path inside the job container, so the test .loc files (which use
# /db/...) are rewritten to the absolute tests/data path in a temporary copy
# of gxit/. Open http://localhost:$(GALAXY_PORT) afterwards.
GALAXY_ROOT?=$(HOME)/git/galaxy
GALAXY_PORT?=9090
PLANEMO?=planemo
PLANEMO_DIR?=/tmp/microbiome-ITs/sylphd/planemo
planemo: test-db
	rm -rf $(PLANEMO_DIR) && mkdir -p $(PLANEMO_DIR) && cp -r gxit $(PLANEMO_DIR)/
	sed -i 's#/db#$(CURDIR)/$(TEST_DATA)#' $(PLANEMO_DIR)/gxit/test-data/*.loc
	docker tag $(docker_name):latest ${WEB_TARGET}
	cd $(PLANEMO_DIR) && $(PLANEMO) serve --galaxy_root $(GALAXY_ROOT) --port $(GALAXY_PORT) \
	    --docker --biocontainers --docker_extra_volume $(CURDIR)/$(TEST_DATA) gxit/

clean:
	docker kill `docker ps --filter ancestor=$(docker_name):latest -q` || true
	docker rmi $(docker_name):latest || true

clean-test-data:
	rm -rf $(TEST_DATA)

.PHONY: re docker test-db it d sh log stop check smoke planemo clean clean-test-data
