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
 def test_mail_headers(self):
    """A message without a date is no valid mail (RFC 5322), and a second attempt must be recognizable."""
    data=dict(subject='Order',html='<p>x</p>',files=[])
    first=mail('Sales <sales@example.invalid>','a@example.invalid',data,'SO..4711')
    self.assertIsNotNone(first['Date'].datetime.tzinfo)
    self.assertRegex(first['Message-ID'],r'^<[a-z0-9]+@example\.invalid>$')
    self.assertEqual(first['Message-ID'],mail('sales@example.invalid','a@example.invalid',data,'SO..4711')['Message-ID'])
    self.assertNotEqual(first['Message-ID'],mail('sales@example.invalid','a@example.invalid',data,'SO..4712')['Message-ID'])
    self.assertIsNone(mail('sales@example.invalid','a@example.invalid',data)['Message-ID'])
 def test_refused_submit(self):
    q=Outbox(':memory:',[('staff','MAIL','a@example.invalid'),('staff','PRINT','lp1')])
    self.addCleanup(q.db.close)
    to=[('1','a@example.invalid')]
    f=dict(name='invoice.pdf',mime='application/pdf',content=b'demo')
    # the mail library takes no line boundary in a header, so such a job could never be sent
    for char in '\n\r\v\f\x85\u2028':
        with self.assertRaises(ValueError):q.submit('staff','MAIL',to,'Order'+char+'42','Hi',[f])
    for bad in [dict(name='../invoice.pdf'),dict(mime='application/pdf\r\nBcc: x'),dict(mime='text/pl\xe4in'),dict(content=b'x'*10485761)]:
        with self.assertRaises(ValueError):q.submit('staff','MAIL',to,'Test','Hi',[{**f,**bad}])
    with self.assertRaises(ValueError):q.submit('staff','FAX',to,'Test','Hi',[f])
    with self.assertRaises(ValueError):q.submit('staff','MAIL',[],'Test','Hi',[f])
    with self.assertRaises(ValueError):q.submit('staff','PRINT',[('1','lp1')],'Test','Hi',[])
    self.assertEqual(q.db.execute('SELECT COUNT(*) FROM job').fetchone()[0],0)
 def test_recipient(self):
    # an address the mail header cannot hold as it is: encoded, no provider can deliver it
    bad=['j\xfcrgen@example.invalid','a@m\xfcller.invalid','a@b..invalid','.@.','a.@example.invalid','a@example.invalid\n','a@']
    good=['a@example.invalid','first.last+tag@sub.example.invalid','a@xn--mller-kva.invalid','a_b@host']
    q=Outbox(':memory:',[('staff','MAIL',dest) for dest in bad+good])
    self.addCleanup(q.db.close)
    for i,dest in enumerate(bad):
        with self.assertRaises(ValueError,msg=dest):q.submit('staff','MAIL',[(str(i),dest)],'Test','Hi',[])
    for i,dest in enumerate(good):q.submit('staff','MAIL',[(str(i),dest)],'Test','Hi',[])
    self.assertEqual(q.db.execute('SELECT COUNT(*) FROM job').fetchone()[0],len(good))
 def test_three_attempts(self):
    q=Outbox(':memory:',[('staff','PRINT','lp1')])
    self.addCleanup(q.db.close)
    q.submit('staff','PRINT',[('1','lp1')],'Test','',[dict(name='a.pdf',mime='application/pdf',content=b'demo')])
    # no adapter: the attempt is not counted
    with self.assertRaises(ValueError):q.dispatch('1')
    with self.assertRaises(ValueError):q.reconcile('1','too early',True)
    calls=[]
    for i in range(4):self.assertFalse(q.dispatch('1',lambda *args:bool(calls.append(args))))
    self.assertEqual(len(calls),3)
    self.assertEqual(q.db.execute('SELECT state,tries FROM job').fetchone(),('failed',3))
 def test_indefinite_answer(self):
    # an adapter that forgets to return anything may have sent the message: the job is not
    # tried again on its own, and the log says why it waits
    q=Outbox(':memory:',[('staff','PRINT','lp1')])
    self.addCleanup(q.db.close)
    q.submit('staff','PRINT',[('1','lp1')],'Test','',[dict(name='a.pdf',mime='application/pdf',content=b'demo')])
    with self.assertRaises(ValueError):q.dispatch('1',lambda *args:None)
    self.assertEqual(q.db.execute('SELECT state FROM job').fetchone(),('uncertain',))
    self.assertEqual(q.db.execute('SELECT state,detail FROM event ORDER BY seq DESC').fetchone(),('uncertain','NoneType instead of bool'))
    self.assertFalse(q.dispatch('1',lambda *args:True))
    q.reconcile('1','printed',True)
