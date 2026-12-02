#!/usr/bin/env python3
"""
add_gene_wrappers.py - Add missing gene features to a GFF3 file.

For each mRNA feature that lacks a gene parent, inserts a gene wrapper
line immediately before it, with coordinates matching the mRNA span.

Usage:
    ./add_gene_wrappers.py input.gff3 > output.gff3
"""

import sys
import re

def parse_attributes(attr_str):
    attrs = {}
    for part in attr_str.rstrip(';').split(';'):
        part = part.strip()
        if '=' in part:
            k, v = part.split('=', 1)
            attrs[k] = v
    return attrs


def build_attributes(attrs):
    return ';'.join(f'{k}={v}' for k, v in attrs.items()) + ';'


def main():
    if len(sys.argv) < 2:
        print(f"Usage: {sys.argv[0]} input.gff3 > output.gff3", file=sys.stderr)
        sys.exit(1)

    gff_file = sys.argv[1]
    gene_counter = 0
    fix_count = 0
    errors = []

    with open(gff_file) as f:
        for line in f:
            line = line.rstrip('\n')
            if not line or line.startswith('#'):
                print(line)
                continue

            fields = line.split('\t')
            if len(fields) < 9:
                print(line)
                continue

            feat_type = fields[2]
            attrs = parse_attributes(fields[8])
            fid = attrs.get('ID')

            if feat_type == 'mRNA':
                # Check if this mRNA already has a Parent
                if 'Parent' in attrs:
                    print(line)
                    continue

                # Need to add a gene wrapper
                gene_counter += 1
                # Derive gene ID from mRNA ID
                # e.g. g1.t1 -> g1,  g91853.t1 -> g91853
                if fid and '.t' in fid:
                    gene_id = fid.split('.t')[0]
                else:
                    # Fallback if ID doesn't match expected pattern
                    gene_id = f'g{gene_counter}'

                contig = fields[0]
                source = fields[1]
                start = fields[3]
                end = fields[4]
                score = fields[5]
                strand = fields[6]
                phase = fields[7]

                # Output gene line
                gene_attrs = f'ID={gene_id};Name={gene_id}'
                print(f'{contig}\t{source}\tgene\t{start}\t{end}\t{score}\t{strand}\t{phase}\t{gene_attrs}')

                # Update mRNA line with Parent
                attrs['Parent'] = gene_id
                fields[8] = build_attributes(attrs)
                print('\t'.join(fields))
                fix_count += 1

            elif feat_type == 'gene':
                # Gene already present, nothing to do
                print(line)

            else:
                # CDS, exon, etc. - output as-is
                print(line)

    print(f"\n# add_gene_wrappers: added {fix_count} gene wrappers for mRNA features without parents", file=sys.stderr)

if __name__ == '__main__':
    main()