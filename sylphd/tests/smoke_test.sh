#!/bin/sh
# Profiles tests/fixtures/crass_R{1,2}.fq.gz through the GxIT image:
# the image's server behind Caddy, upstream's native client as the user.
# Usage: tests/smoke_test.sh IMAGE DB_DIR SYLPHD_VERSION
set -eu
image=$1 db_dir=$2 version=$3
here=$(cd "$(dirname "$0")" && pwd)
name=sylphd-smoke

docker rm -f "$name" > /dev/null 2>&1 || true
docker run -d --name "$name" -p 127.0.0.1:8080:8080 -v "$db_dir":/db:ro "$image" \
    sylphd-gxit --db uhgv=/db/uhgv_c200_dbv1.syldb > /dev/null
trap 'docker rm -f "$name" > /dev/null' EXIT

for i in $(seq 1 40); do
    curl -sf -o /dev/null http://127.0.0.1:8080/api/health && break
    sleep 1
done

start=$(date +%s)
docker run --rm --network host -u "$(id -u):$(id -g)" -v "$here/fixtures":/reads:ro \
    "abrincagenomics/sylphd:$version" \
    sylphd profile --url http://127.0.0.1:8080/api \
        -1 /reads/crass_R1.fq.gz -2 /reads/crass_R2.fq.gz > /tmp/sylphd-smoke.tsv
echo "profile took $(( $(date +%s) - start )) s"

hits=$(awk -F'\t' 'NR > 1 && $5 + 0 >= 95' /tmp/sylphd-smoke.tsv | wc -l)
cut -f1,3,4,5,6 /tmp/sylphd-smoke.tsv | head -5
if [ "$hits" -ge 1 ]; then
    echo "OK: $hits genome(s) detected at >= 95% ANI"
else
    echo "FAILED: no genome detected"; exit 1
fi
