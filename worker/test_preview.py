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
    def test_refused_number_leaves_no_folder(self):
        # a number the outbox would refuse as a file name is refused before anything is written
        with tempfile.TemporaryDirectory() as work:
            folder=Path(work)
            for number in ['-42','.42',42]:
                data={'number':number,'currency':'EUR','kind':'INVOICE'}
                z=folder/'test.zip'
                with zipfile.ZipFile(z,'w') as f:
                    for key in ['checks','order']:f.writestr(key+'.json',json.dumps(data))
                    f.writestr(str(number)+'.pdf',b'%PDF-test')
                target=folder/'out'
                with self.assertRaises(ValueError):prepare(z,target)
                self.assertFalse(target.exists())
    def test_too_large_leaves_no_folder(self):
        # what the outbox would refuse is refused before anything is written
        with tempfile.TemporaryDirectory() as work:
            folder=Path(work)
            data={'number':'42','currency':'EUR','kind':'INVOICE'}
            z=folder/'test.zip'
            with zipfile.ZipFile(z,'w',zipfile.ZIP_DEFLATED) as f:
                for key in ['checks','order']:f.writestr(key+'.json',json.dumps(data))
                f.writestr('42.pdf',b'%PDF-'+bytes(10485760))
            target=folder/'out'
            with self.assertRaises(ValueError):prepare(z,target)
            self.assertFalse(target.exists())
