import sqlite3,unittest
from archive import Archive
class Lifecycle(unittest.TestCase):
    def test_revision(self):
        a=Archive(':memory:')
        self.addCleanup(a.db.close)
        k=('invoice',*a.store('invoice',b'one','author'),'reviewer')
        other=('invoice',*a.store('invoice',b'two','author'),'reviewer')
        a.record(*k,'approve')
        with self.assertRaises(ValueError): a.record(*other,'issue')
        with self.assertRaises(ValueError): a.read('invoice',1,other[2])
        for i in range(2): self.assertEqual(a.record(*k,'issue'),b'one')
        a.record(*k,'cancel')
        with self.assertRaises(ValueError): a.record(*k,'issue')
        with self.assertRaises(sqlite3.IntegrityError): a.record(*k,'purge')
        self.assertEqual(len(a.history('invoice',1)),5)
    def test_failed_export_leaves_no_file(self):
        import os,tempfile
        a=Archive(':memory:')
        self.addCleanup(a.db.close)
        rev,sha=a.store('invoice',b'one','author')
        with tempfile.TemporaryDirectory() as root:
            path=os.path.join(root,'evidence.zip')
            with self.assertRaises(ValueError): a.export('invoice',rev,'0'*64,path)
            self.assertFalse(os.path.exists(path))
            a.export('invoice',rev,sha,path)
            self.assertTrue(os.path.exists(path))
