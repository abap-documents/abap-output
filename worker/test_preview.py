import json,tempfile,unittest,zipfile
from pathlib import Path
from preview import prepare
class Tests(unittest.TestCase):
    def test_preview(self):
        with tempfile.TemporaryDirectory() as work:
            folder=Path(work)
            data={'number':'42','currency':'EUR','kind':'INVOICE'}
            z=folder/'test.zip'
            with zipfile.ZipFile(z,'w') as f:
                for key in ['checks','order']:f.writestr(key+'.json',json.dumps(data))
                f.writestr('42.pdf',b'%PDF-test')
                f.writestr('42.xml',b'<sample/>')
            target=folder/'out'
            log=prepare(z,target)
            self.assertIn(('archive','delivered'),log)
            self.assertEqual(log[-1],('message','accepted'))
            self.assertIn('42.xml',(target/'preview.eml').read_text())
            with self.assertRaises(FileExistsError):prepare(z,target)
