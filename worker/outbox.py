"""Optional durable outbox. Call from an authenticated application, never from public input."""
import json,re,sqlite3,base64,hashlib
from datetime import datetime,timezone
from email.message import EmailMessage
from email.utils import parseaddr

MAX_BYTES=10485760 # all files of one message

class Outbox:
    def __init__(self,path,allowed):
        self.db=sqlite3.connect(path)
        self.allowed=frozenset(allowed) # (actor, channel, destination) from application policy
        self.db.executescript("""
        CREATE TABLE IF NOT EXISTS job(id TEXT PRIMARY KEY, actor TEXT, channel TEXT, dest TEXT,
            payload TEXT, state TEXT DEFAULT 'queued', tries INTEGER DEFAULT 0);
        CREATE TABLE IF NOT EXISTS event(seq INTEGER PRIMARY KEY, id TEXT, state TEXT, detail TEXT,
            created TEXT DEFAULT CURRENT_TIMESTAMP);
        CREATE TABLE IF NOT EXISTS archive(id TEXT PRIMARY KEY, destination TEXT, payload TEXT);
        """)

    def record(self,key,state,detail=''):
        self.db.execute('UPDATE job SET state=? WHERE id=?',(state,key))
        self.db.execute('INSERT INTO event(id,state,detail) VALUES (?,?,?)',(key,state,detail))

    def submit(self,actor,channel,targets,subject,html,files):
        if channel not in ('MAIL','STORE','PRINT','DOWNLOAD') or not 1<=len(targets)<=1000:
            raise ValueError('batch')
        # the mail library refuses every line boundary of Unicode in a header, not only CR and LF
        if any(c in subject for c in '\r\n') or len(subject.splitlines())>1 or len(html.encode())>1000000:
            raise ValueError('message')
        if not files and (channel!='MAIL' or not html):raise ValueError('empty')
        if sum(len(f['content']) for f in files)>MAX_BYTES:raise ValueError('size')
        encoded=[]
        for f in files:
            if not re.fullmatch(r'[A-Za-z0-9][A-Za-z0-9_.-]{0,127}',f['name']):raise ValueError('name')
            if not re.fullmatch(r'[\w.+-]+/[\w.+-]+',f['mime'],re.ASCII):raise ValueError('mime')
            encoded.append(dict(name=f['name'],mime=f['mime'],data=base64.b64encode(f['content']).decode()))
        payload=json.dumps(dict(subject=subject,html=html,files=encoded))
        with self.db:
            for key,dest in targets:
                if not re.fullmatch(r'[A-Za-z0-9_.-]{1,120}',key):raise ValueError('id')
                if (actor,channel,dest) not in self.allowed:raise PermissionError(dest)
                # ASCII only: the mail library would encode the rest, which no address may be
                if channel=='MAIL' and not re.fullmatch(r'[\w+-]+(\.[\w+-]+)*@[\w-]+(\.[\w-]+)*',dest,re.ASCII):raise ValueError('recipient')
                self.db.execute('INSERT INTO job(id,actor,channel,dest,payload) VALUES(?,?,?,?,?)',
                                (key,actor,channel,dest,payload))
                self.record(key,'queued')

    def dispatch(self,key,adapter=None):
        with self.db:
            n=self.db.execute("""UPDATE job SET tries=tries+1 WHERE id=?
              AND state IN ('queued','failed') AND tries<3""",(key,)).rowcount
            if not n:return False
            actor,channel,dest,payload=self.db.execute('SELECT actor,channel,dest,payload FROM job WHERE id=?',(key,)).fetchone()
            if (actor,channel,dest) not in self.allowed:raise PermissionError(dest)
            if channel=='STORE':
                self.db.execute('INSERT INTO archive VALUES (?,?,?)',(key,dest,payload))
                self.record(key,'delivered','local archive')
                return True
            if adapter is None:raise ValueError('adapter required')
            self.record(key,'sending')
        # A crash or uncertain provider response leaves the claim for reconciliation.
        try:
            accepted=adapter(key,channel,dest,json.loads(payload))
        except Exception as exc:
            with self.db:self.record(key,'uncertain',type(exc).__name__)
            raise
        if not isinstance(accepted,bool):
            with self.db:self.record(key,'uncertain',type(accepted).__name__+' instead of bool')
            raise ValueError('expected definite result')
        with self.db:self.record(key,'accepted' if accepted else 'failed')
        return accepted

    def reconcile(self,key,receipt,delivered):
        if not receipt or not isinstance(delivered,bool):raise ValueError('receipt')
        with self.db:
            n=self.db.execute("""UPDATE job SET state='checking' WHERE id=? AND
              state IN ('accepted','sending','uncertain')""",(key,)).rowcount
            if not n:raise ValueError('state')
            self.record(key,'delivered' if delivered else 'failed',receipt)

def mail(sender,destination,payload,key=None):
    """The message. With the key of the job each attempt has the same Message-ID, so that a mailbox can drop a repeated one."""
    message=EmailMessage()
    message['Date']=datetime.now(timezone.utc)
    if key is not None:
        domain=parseaddr(sender)[1].rpartition('@')[2] or 'localhost'
        message['Message-ID']=f'<{hashlib.sha256(key.encode()).hexdigest()[:40]}@{domain}>'
    message['From']=sender
    message['To']=destination
    message['Subject']=payload['subject']
    message.set_content(payload['html'],subtype='html')
    for f in payload['files']:
        main,sub=f['mime'].split('/')
        message.add_attachment(base64.b64decode(f['data']),maintype=main,subtype=sub,filename=f['name'])
    return message
