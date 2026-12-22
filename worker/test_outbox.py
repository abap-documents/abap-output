import os,tempfile,unittest,sqlite3
from outbox import Outbox,mail
class Test(unittest.TestCase):
 def test_recovery(self):
    with tempfile.TemporaryDirectory() as root:
        path=os.path.join(root,'jobs.db')
        acl=[('staff','MAIL','a@example.invalid'),('staff','STORE','archive')]
        q=Outbox(path,acl)
        f=[dict(name='invoice.pdf',mime='application/pdf',content=b'demo')]
        with self.assertRaises(PermissionError):
            q.submit('staff','MAIL',[('1','a@example.invalid'),('2','denied')],'Test','Hi',f)
        q.submit('staff','MAIL',[('1','a@example.invalid')],'Test','Hi',f)
        with self.assertRaises(sqlite3.IntegrityError):
            q.submit('staff','MAIL',[('1','a@example.invalid')],'Test','Hi',f)
        q.submit('staff','STORE',[('3','archive')],'Test','Hi',f)
        self.assertTrue(q.dispatch('3'))
        q.db.close()
        q=Outbox(path,acl)
        def provider(key,channel,dest,data):
            self.assertTrue(mail('source@example.invalid',dest,data).is_multipart())
            raise TimeoutError()
        with self.assertRaises(TimeoutError):q.dispatch('1',provider)
        self.assertFalse(q.dispatch('1',provider))
        q.reconcile('1','provider confirms rejection',False)
        self.assertTrue(q.dispatch('1',lambda *args:True))
        q.reconcile('1','ACK',True)
        self.assertFalse(q.dispatch('1',provider))
        self.assertEqual(q.db.execute('SELECT COUNT(*) FROM archive').fetchone()[0],1)
        q.db.close()
