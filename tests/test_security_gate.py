import datetime as dt
import importlib.util
from pathlib import Path
import unittest

ROOT=Path(__file__).resolve().parents[1]

def module(name, filename):
    spec=importlib.util.spec_from_file_location(name,ROOT/'scripts'/filename)
    obj=importlib.util.module_from_spec(spec); spec.loader.exec_module(obj); return obj

gate=module('gate','security-gate.py')
reports=module('reports','scan-report.py')

class ReleaseSecurityTests(unittest.TestCase):
    today=dt.date(2026,12,15)
    def row(self, severity='HIGH', kind='vulnerability', version='1.0', scope='image:shortener'):
        return {'scope':scope,'kind':kind,'target':'app.jar','id':'CVE-example','severity':severity,
                'fingerprint':gate.fingerprint(scope,kind,'app.jar','CVE-example','library',version)}
    def exception(self,row):
        return {'fingerprint':row['fingerprint'],'owner':'application-owner','reason':'Reviewed local demonstration only',
                'compensatingControls':'No external access','expires':'2026-12-22',
                'approvedBy':'reviewer','approvalReference':'review-record'}
    def test_high_and_critical_block(self):
        for severity in ['HIGH','CRITICAL']:
            self.assertFalse(gate.evaluate([self.row(severity)],[],self.today)['allowed'])
    def test_secret_blocks_even_when_low(self):
        self.assertFalse(gate.evaluate([self.row('LOW','secret')],[],self.today)['allowed'])
    def test_medium_is_visible_warning(self):
        result=gate.evaluate([self.row('MEDIUM')],[],self.today)
        self.assertTrue(result['allowed']); self.assertEqual(len(result['warnings']),1)
    def test_exact_exception_allows_only_matching_finding(self):
        row=self.row(); policy=[self.exception(row)]
        self.assertTrue(gate.evaluate([row],policy,self.today)['allowed'])
        self.assertFalse(gate.evaluate([self.row(version='2.0')],policy,self.today)['allowed'])
        self.assertFalse(gate.evaluate([self.row(scope='image:statistics')],policy,self.today)['allowed'])
    def test_expired_exception_fails_closed(self):
        item=self.exception(self.row()); item['expires']='2026-12-14'
        with self.assertRaises(ValueError): gate.evaluate([], [item], self.today)
    def test_long_exception_fails_closed(self):
        item=self.exception(self.row()); item['expires']='2027-02-01'
        with self.assertRaises(ValueError): gate.evaluate([], [item], self.today)
    def test_missing_approval_fails_closed(self):
        item=self.exception(self.row()); del item['approvedBy']
        with self.assertRaises(ValueError): gate.evaluate([], [item], self.today)
    def test_duplicate_exceptions_fail_closed(self):
        item=self.exception(self.row())
        with self.assertRaises(ValueError): gate.evaluate([], [item,item], self.today)
    def test_unknown_report_is_not_clean(self):
        with self.assertRaises(ValueError): gate.findings('source',{})
        with self.assertRaises(ValueError): reports.normalize('trivy',{})
    def test_redaction_drops_secret_matches_code_and_image_environment(self):
        raw={'SchemaVersion':2,'ArtifactName':'image','Metadata':{'ImageConfig':{'config':{'Env':['PASSWORD=do-not-publish']}}},
             'Results':[{'Target':'app','Secrets':[{'RuleID':'secret','Severity':'HIGH','StartLine':1,
                'Match':'do-not-publish','Code':{'Lines':[{'Content':'do-not-publish'}]}}]}]}
        clean=reports.normalize('trivy',raw)
        self.assertNotIn('do-not-publish',str(clean))
        self.assertEqual(clean['results'][0]['Secrets'][0]['StartLine'],1)
        self.assertEqual(len(gate.findings('image:shortener',clean)),1)
    def test_redaction_drops_gitleaks_match_and_secret(self):
        clean=reports.normalize('gitleaks',[{'RuleID':'key','File':'test','StartLine':1,'Secret':'do-not-publish','Match':'do-not-publish'}])
        self.assertNotIn('do-not-publish',str(clean))
    def test_secret_change_invalidates_exception(self):
        def report(match):
            return reports.normalize('trivy',{'SchemaVersion':2,'Results':[{'Target':'app','Secrets':[
                {'RuleID':'secret','StartLine':1,'Severity':'HIGH','Match':match}]}]})
        first=gate.findings('image:shortener',report('first-secret'))[0]
        second=gate.findings('image:shortener',report('changed-secret'))[0]
        self.assertNotEqual(first['fingerprint'],second['fingerprint'])
        self.assertFalse(gate.evaluate([second],[self.exception(first)],self.today)['allowed'])
    def test_sbom_keeps_inventory_but_omits_custom_image_metadata(self):
        result=reports.normalize('cyclonedx',{'bomFormat':'CycloneDX','specVersion':'1.6',
            'metadata':{'properties':[{'name':'Env','value':'do-not-publish'}]},
            'components':[{'name':'library','version':'1.0','purl':'pkg:maven/example/library@1.0'}]})
        self.assertNotIn('do-not-publish',str(result))
        self.assertEqual(len(result['components']),1)
    def test_no_os_metadata_is_valid_for_language_reports(self):
        self.assertEqual(gate.findings('source',{'scanner':'trivy','os':None,'results':[]}),[])

if __name__=='__main__': unittest.main()
