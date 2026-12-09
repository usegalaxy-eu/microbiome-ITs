"""Simulate a tiny paired-end read set from crAssphage (NC_024711.1, in UHGV).

Usage: python3 tests/make_fixtures.py crass.fa tests/fixtures/crass
Fetch the genome with:
  curl -sS "https://eutils.ncbi.nlm.nih.gov/entrez/eutils/efetch.fcgi?db=nuccore&id=NC_024711.1&rettype=fasta" > crass.fa
"""
import gzip
import random
import sys

ref = "".join(l.strip() for l in open(sys.argv[1]) if not l.startswith(">"))
out = sys.argv[2]
npairs, frac_phage = 6000, 0.8  # ~15x of the phage; the rest is random background
rnd = random.Random(1)
comp = str.maketrans("ACGT", "TGCA")
qual = "I" * 150
bg = "".join(rnd.choice("ACGT") for _ in range(200_000))
with gzip.open(out + "_R1.fq.gz", "wt") as f1, gzip.open(out + "_R2.fq.gz", "wt") as f2:
    for i in range(npairs):
        src = ref if rnd.random() < frac_phage else bg
        p = rnd.randrange(0, len(src) - 400)
        frag = src[p:p + 350]
        f1.write(f"@r{i}/1\n{frag[:150]}\n+\n{qual}\n")
        f2.write(f"@r{i}/2\n{frag[-150:].translate(comp)[::-1]}\n+\n{qual}\n")
