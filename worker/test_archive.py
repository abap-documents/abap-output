import sqlite3,unittest
from unittest import mock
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
    def test_purge_after_retention(self):
        a=Archive(':memory:')
        self.addCleanup(a.db.close)
        with mock.patch('archive.time.time',return_value=0): # stored in 1970, so the retention is over
            k=('invoice',*a.store('invoice',b'one','author'),'reviewer')
        a.record(*k,'approve')
        with self.assertRaises(ValueError): a.record(*k,'purge')
        a.record(*k,'cancel')
        a.record(*k,'purge')
        with self.assertRaises(ValueError): a.read(*k[:3])
        self.assertEqual([e[2] for e in a.history('invoice',1)],['store','approve','cancel','purge'])
        # the number of a purged revision is not used again
        self.assertEqual(a.store('invoice',b'two','author')[0],2)
    def test_refused_store(self):
        a=Archive(':memory:')
        self.addCleanup(a.db.close)
        for args in [('',b'one','author'),('invoice',b'','author'),('invoice',b'one',''),('invoice',b'one','author',0)]:
            with self.assertRaises(ValueError): a.store(*args)
        self.assertEqual(a.history('invoice',1),[])
