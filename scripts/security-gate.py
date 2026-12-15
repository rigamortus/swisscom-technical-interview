#!/usr/bin/env python3
"""Block every secret and HIGH/CRITICAL finding unless an exact, unexpired exception exists."""
import argparse
import datetime as dt
import hashlib
import json
from pathlib import Path

BLOCK = {'HIGH', 'CRITICAL'}


def fingerprint(scope, kind, target, identity, package='', version=''):
    return hashlib.sha256(json.dumps([scope,kind,target,identity,package,version],separators=(',',':')).encode()).hexdigest()


def findings(scope, report):
    rows = []
    def add(kind, target, identity, severity, package='', version=''):
        if not all(isinstance(v, str) and v for v in [kind,target,identity,severity]):
            raise ValueError('Incomplete finding; refusing to pass the gate')
        rows.append({'scope':scope,'kind':kind,'target':target,'id':identity,'severity':severity,
                     'package':package,'installedVersion':version,
                     'fingerprint':fingerprint(scope,kind,target,identity,package,version)})
    if report.get('scanner') == 'gitleaks':
        for row in report['findings']:
            # Include the commit/line fingerprint: an exception cannot bless new secret locations.
            add('secret',row['File'],row.get('Fingerprint') or f"{row['RuleID']}:{row['StartLine']}",'HIGH')
    elif report.get('scanner') == 'trivy':
        for row in report['results']:
            target = row['Target']
            for item in row['Vulnerabilities']:
                add('vulnerability',target,item['VulnerabilityID'],item['Severity'],item['PkgName'],item['InstalledVersion'])
            for item in row['Secrets']:
                add('secret',target,f"{item['RuleID']}:{item['StartLine']}:{item['ContentHash']}",item['Severity'])
            for item in row['Misconfigurations']:
                if item.get('Status') != 'PASS':
                    add('misconfiguration',target,item['ID']+':'+item['ContentHash'],item['Severity'])
        if (report.get('os') or {}).get('EOSL'):
            add('end-of-life-os',report['artifact'],'unsupported-os','HIGH')
    else:
        raise ValueError('Unknown normalized scanner report')
    return rows


def evaluate(rows, exceptions, today):
    approved = {}
    for item in exceptions:
        for key in ['fingerprint','owner','reason','compensatingControls','expires','approvedBy','approvalReference']:
            if not isinstance(item.get(key), str) or not item[key].strip():
                raise ValueError(f'Exception missing {key}')
        expiry = dt.date.fromisoformat(item['expires'])
        if expiry < today:
            raise ValueError('Expired exception; renew through review, do not silently ignore')
        if expiry > today + dt.timedelta(days=30):
            raise ValueError('Exception exceeds the 30-day local-demo limit')
        if item['fingerprint'] in approved:
            raise ValueError('Duplicate exception fingerprint')
        approved[item['fingerprint']] = item
    blocked, accepted, warnings = [], [], []
    for row in rows:
        if row['fingerprint'] in approved:
            accepted.append({**row,'exception':approved[row['fingerprint']]})
        elif row['kind'] == 'secret' or row['severity'] in BLOCK:
            blocked.append(row)
        else:
            warnings.append(row)
    return {'allowed':not blocked, 'blocked':blocked, 'exceptions':accepted, 'warnings':warnings}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--scope', required=True)
    parser.add_argument('--exceptions',type=Path,default=Path('security/exceptions.json'))
    parser.add_argument('--output',type=Path,required=True)
    parser.add_argument('reports',nargs='+',type=Path)
    args=parser.parse_args()
    rows=[]
    for p in args.reports:
        rows.extend(findings(args.scope,json.loads(p.read_text())))
    policy=json.loads(args.exceptions.read_text())
    if set(policy) != {'exceptions'} or not isinstance(policy['exceptions'],list):
        raise ValueError('Invalid exception policy')
    result=evaluate(rows,policy['exceptions'],dt.datetime.now(dt.timezone.utc).date())
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(result,indent=2)+'\n')
    print(f"Gate {args.scope}: allowed={result['allowed']}; blocked={len(result['blocked'])}; exceptions={len(result['exceptions'])}; warnings={len(result['warnings'])}")
    raise SystemExit(0 if result['allowed'] else 1)


if __name__=='__main__':
    main()
