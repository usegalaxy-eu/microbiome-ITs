# GrapeTree is installed unchanged from PyPI (grapetree==$(upstream_version));
# there is no fork and no app code in this build tree. The Galaxy adaptation
# (serving the staged datasets) is in gxit/interactivetool_grapetree.xml.
# Must match ARG APP_VERSION in the Dockerfile and the version in
# gxit/interactivetool_grapetree.xml.
upstream_version=3.0.0

# These must produce the image the tool XML asks for
# (<container type="docker">quay.io/galaxy/grapetree-gxit:3.0.0</container>).
docker_name=grapetree-gxit
docker_repo=quay.io/galaxy
# Must match <port> in gxit/interactivetool_grapetree.xml.
internal_port=8000
port=-p 127.0.0.1:$(internal_port):$(internal_port)
WEB_TAG=$(upstream_version)
WEB_TARGET=${docker_repo}/${docker_name}:${WEB_TAG}
WEB_LATEST=${docker_repo}/${docker_name}:latest

SERVE=gunicorn --bind 0.0.0.0:$(internal_port) --workers 1 --threads 4 --timeout 300 grapetree.module:app

re:clean docker

docker:
	@echo "== building $(docker_name):latest with grapetree $(upstream_version)"
	@docker build --build-arg APP_VERSION=$(upstream_version) -t $(docker_name):latest .
	@docker tag $(docker_name):latest ${WEB_TARGET}
	@docker tag $(docker_name):latest ${WEB_LATEST}

# standalone run, without Galaxy: the app is served on http://127.0.0.1:8000
it:
	docker run -it --rm $(port) $(docker_name):latest $(SERVE)

d:
	docker run -d $(port) --name grapetree-dev $(docker_name):latest $(SERVE)

sh:
	docker exec -it `docker ps --filter ancestor=$(docker_name):latest -q | head -1` bash

log:
	docker logs -f `docker ps --filter ancestor=$(docker_name):latest -q | head -1`

stop:
	docker stop `docker ps --filter ancestor=$(docker_name):latest -q | head -1`

# is the app answering, and can it build a tree?
check:
	docker run --rm -d --name grapetree-check $(port) $(docker_name):latest $(SERVE)
	@for i in $$(seq 1 20); do \
	    if curl -sSf -o /dev/null http://127.0.0.1:$(internal_port)/ 2>/dev/null; then \
	        echo "GET / -> HTTP 200 after $$((i * 3))s"; \
	        ok=1; break; \
	    fi; \
	    if ! docker ps --format '{{.Names}}' | grep -qx grapetree-check; then \
	        echo "the container exited before answering"; break; \
	    fi; \
	    sleep 3; \
	done; \
	if [ -n "$$ok" ]; then \
	    profile=$$(printf '#ID\tL1\tL2\tL3\nA\t1\t1\t1\nB\t1\t2\t1\nC\t2\t2\t2\n'); \
	    tree=$$(curl -sSf -X POST http://127.0.0.1:$(internal_port)/maketree \
	        --data-urlencode "profile=$$profile" \
	        -d method=MSTreeV2 -d checkEnv=0) || ok=; \
	    echo "POST /maketree -> $$tree"; \
	fi; \
	if [ -z "$$ok" ]; then echo "FAILED"; fi; \
	docker logs grapetree-check 2>&1 | tail -10; \
	docker rm -f grapetree-check > /dev/null; \
	test -n "$$ok"

clean:
	docker kill `docker ps --filter ancestor=$(docker_name):latest -q` || true
	docker container prune
	docker rmi $(docker_name):latest || true

.PHONY: re docker it d sh log stop check clean
