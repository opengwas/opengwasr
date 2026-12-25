"""Writes mini.fa, the example Byte Genome's sequence as a FASTA.

Run from the package root, with any Python 3:

    python3 inst/genome/make-mini-fa.py

It reads grch38.bytes and grch38.bytes.json (copied byte for byte from opengwasdb's Store Reader
contract bundle, see SOURCE) and writes one record per contig, in the sidecar's order, named by
its label, with the bases in lines of 60 and upper case, exactly as the Byte Genome holds them.
Nothing else is added, so ogquery's write_byte_genome_from_fasta(..., check_assembly=False) gives
back a Byte Genome with the same sequence digest. The genome is synthetic, so its contigs are not
GRCh38's lengths: the default assembly check refuses it.
"""
import json
from pathlib import Path

here = Path(__file__).resolve().parent
sidecar = json.loads((here / "grch38.bytes.json").read_text())
data = (here / "grch38.bytes").read_bytes()
with (here / "mini.fa").open("wb") as out:
    for contig in sidecar["contigs"]:
        bases = data[contig["offset"]:contig["offset"] + contig["length"]]
        out.write(b">" + contig["label"].encode() + b"\n")
        for start in range(0, len(bases), 60):
            out.write(bases[start:start + 60] + b"\n")
