#!/usr/bin/env python3
"""
clean_gff_tRNA.py - Remove tRNA gene models from a GFF3 file.

Removes all features belonging to gene entries that only have tRNA 
children (no mRNA). Handles mixed genes (tRNA + mRNA) by removing
only the tRNA-related branch.

Usage:
    ./clean_gff_tRNA.py input.gff3 > output.gff3
"""

import sys
import re

def parse_attributes(attr_str):
    """Parse GFF3 column 9 into a dict."""
    attrs = {}
    for part in attr_str.rstrip(';').split(';'):
        part = part.strip()
        if '=' in part:
            k, v = part.split('=', 1)
            attrs[k] = v
    return attrs


def main():
    if len(sys.argv) < 2:
        print(f"Usage: {sys.argv[0]} input.gff3 > output.gff3", file=sys.stderr)
        sys.exit(1)

    gff_file = sys.argv[1]

    # ---------------------------------------------------------------
    # Pass 1: build data structures
    # ---------------------------------------------------------------
    tRNA_ids = set()            # IDs of tRNA features (e.g. Spachrpred_018240-T1)
    tRNA_parent_genes = set()   # gene IDs that have at least one tRNA child
    mRNA_parent_genes = set()   # gene IDs that have at least one mRNA child
    gene_feature_ids = set()    # all gene IDs in the file
    parent_map = {}             # feature_id -> parent_id for all parsed features

    with open(gff_file) as f:
        for line in f:
            line = line.rstrip('\n')
            if line.startswith('#') or not line.strip():
                continue
            fields = line.split('\t')
            if len(fields) < 9:
                continue
            feat_type = fields[2]
            attrs = parse_attributes(fields[8])

            if feat_type == 'gene':
                gid = attrs.get('ID')
                if gid:
                    gene_feature_ids.add(gid)
                continue

            # For non-gene features, record parent relationship
            pid = attrs.get('Parent')
            fid = attrs.get('ID')
            if pid and fid:
                parent_map[fid] = pid

            if feat_type == 'tRNA' and fid:
                tRNA_ids.add(fid)
                if pid:
                    tRNA_parent_genes.add(pid)

            if feat_type == 'mRNA' and fid:
                if pid:
                    mRNA_parent_genes.add(pid)

    # Genes that are ONLY tRNA parents (no mRNA children)
    tRNA_only_genes = tRNA_parent_genes - mRNA_parent_genes

    # Also find genes that appear as tRNA parents but also have
    # some features we should keep (mixed genes).
    mixed_genes = tRNA_parent_genes & mRNA_parent_genes

    # For mixed genes, we need to remove only the tRNA + its
    # descendant features. Build the set of feature IDs to remove.
    def get_descendants(fid, parent_map):
        """Return all descendant feature IDs of fid from parent_map."""
        descendants = set()
        stack = [fid]
        while stack:
            current = stack.pop()
            for child, parent in parent_map.items():
                if parent == current and child not in descendants:
                    descendants.add(child)
                    stack.append(child)
        return descendants

    features_to_remove = set()

    # tRNA-only genes: remove everything under these gene IDs
    for gid in tRNA_only_genes:
        # These genes themselves should be removed
        features_to_remove.add(gid)
        # Gather direct children of this gene
        children_of_gene = {fid for fid, pid in parent_map.items() if pid == gid}
        for child in children_of_gene:
            features_to_remove.add(child)
            features_to_remove.update(get_descendants(child, parent_map))

    # Mixed genes: remove only the tRNA feature and its descendants
    for gid in mixed_genes:
        # Find tRNA features that are direct children of this gene
        for fid, pid in list(parent_map.items()):
            if pid == gid and fid in tRNA_ids:
                features_to_remove.add(fid)
                features_to_remove.update(get_descendants(fid, parent_map))

    # ---------------------------------------------------------------
    # Pass 2: write filtered output
    # ---------------------------------------------------------------
    with open(gff_file) as f:
        for line in f:
            line = line.rstrip('\n')
            if line.startswith('#') or not line.strip():
                print(line)
                continue

            fields = line.split('\t')
            if len(fields) < 9:
                print(line)
                continue

            feat_type = fields[2]
            attrs = parse_attributes(fields[8])
            fid = attrs.get('ID')

            # Skip if this feature is marked for removal
            if fid and fid in features_to_remove:
                continue

            print(line)


if __name__ == '__main__':
    main()