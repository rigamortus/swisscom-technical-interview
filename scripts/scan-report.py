#!/usr/bin/env python3
"""Normalize scanner evidence. Never copy secret matches, code, or image ENV/history."""
import argparse
import hashlib
import json
from pathlib import Path


def normalize(kind, raw):
    if kind == 'cyclonedx':
        if not isinstance(raw, dict) or raw.get('bomFormat') != 'CycloneDX':
            raise ValueError('Invalid CycloneDX SBOM')
        # Preserve standard component/PURL/hash/dependency data, omitting custom
        # properties that can carry Docker ENV/history and other build metadata.
        def standard(node):
            if isinstance(node, dict): return {k:standard(v) for k,v in node.items() if k != 'properties'}
            if isinstance(node, list): return [standard(v) for v in node]
            return node
        return standard(raw)
    if kind == 'gitleaks':
        if not isinstance(raw, list):
            raise ValueError('Gitleaks report must be a list')
        keys = ['RuleID', 'Description', 'File', 'StartLine', 'EndLine', 'Fingerprint', 'Commit']
        return {'scanner': kind, 'findings': [{k: row[k] for k in keys if k in row} for row in raw]}
    if not isinstance(raw, dict) or raw.get('SchemaVersion') != 2 or not isinstance(raw.get('Results'), list):
        raise ValueError('Invalid or incomplete Trivy JSON report')
    results = []
    for row in raw['Results']:
        item = {k: row[k] for k in ['Target', 'Class', 'Type'] if k in row}
        for field, keys in {
            'Vulnerabilities': ['VulnerabilityID','PkgName','InstalledVersion','FixedVersion','Severity','Status','PrimaryURL','Title'],
            'Secrets': ['RuleID','Category','Severity','Title','StartLine','EndLine'],
            'Misconfigurations': ['ID','AVDID','Severity','Title','Status','PrimaryURL'],
        }.items():
            item[field] = []
            for finding in row.get(field) or []:
                clean = {k:finding[k] for k in keys if k in finding}
                if field in ['Secrets','Misconfigurations']:
                    detail = finding.get('Match') if field == 'Secrets' else finding.get('CauseMetadata',finding)
                    clean['ContentHash'] = hashlib.sha256(json.dumps(detail,sort_keys=True).encode()).hexdigest()
                item[field].append(clean)
        results.append(item)
    metadata = raw.get('Metadata', {})
    return {'scanner': 'trivy', 'artifact': raw.get('ArtifactName'),
            'artifactType': raw.get('ArtifactType'), 'imageID': metadata.get('ImageID'),
            'repoDigests': metadata.get('RepoDigests', []), 'os': metadata.get('OS'), 'results': results}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('kind', choices=['gitleaks', 'trivy', 'cyclonedx'])
    parser.add_argument('input', type=Path)
    parser.add_argument('output', type=Path)
    args = parser.parse_args()
    result = normalize(args.kind, json.loads(args.input.read_text()))
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2)+'\n')


if __name__ == '__main__':
    main()
