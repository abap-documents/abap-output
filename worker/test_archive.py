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
