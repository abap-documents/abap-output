"""Single-operator archive for local use. One connection per operator."""
import hashlib, json, sqlite3, time, zipfile

def digest(data):
    return hashlib.sha256(data).hexdigest()

class Archive:
    def __init__(self, path):
        self.db = sqlite3.connect(path)
        self.db.executescript("""
        CREATE TABLE IF NOT EXISTS versions(id TEXT, rev INTEGER, body BLOB, sha TEXT,
          retain INTEGER, PRIMARY KEY(id,rev));
        CREATE TABLE IF NOT EXISTS events(seq INTEGER PRIMARY KEY, id TEXT, rev INTEGER,
          sha TEXT, actor TEXT, action TEXT, stamp INTEGER);
        CREATE TRIGGER IF NOT EXISTS immutable BEFORE UPDATE ON versions
          BEGIN SELECT RAISE(ABORT,'immutable'); END;
        CREATE TRIGGER IF NOT EXISTS retain BEFORE DELETE ON versions
          WHEN old.retain > unixepoch() BEGIN SELECT RAISE(ABORT,'retained'); END;
        CREATE TRIGGER IF NOT EXISTS audit BEFORE DELETE ON events BEGIN SELECT RAISE(ABORT,'audit'); END;
        CREATE TRIGGER IF NOT EXISTS audit2 BEFORE UPDATE ON events BEGIN SELECT RAISE(ABORT,'audit'); END;
        """)

    def store(self, key, data, actor, days=30):
        if not key or not actor or not data or not isinstance(days,int) or days<1:
            raise ValueError('Missing record or retention')
        with self.db as db:
            db.execute('BEGIN IMMEDIATE')
            rev, = db.execute('SELECT coalesce(max(rev),0)+1 FROM events WHERE id=?',(key,)).fetchone()
            sha = digest(data)
            db.execute('INSERT INTO versions VALUES(?,?,?,?,?)',(key,rev,data,sha,int(time.time())+days*86400))
            db.execute("INSERT INTO events VALUES(NULL,?,?,?,?, 'store',unixepoch())",(key,rev,sha,actor))
            return rev,sha

    def read(self,key,rev,sha):
        row=self.db.execute('SELECT body,sha FROM versions WHERE id=? AND rev=?',(key,rev)).fetchone()
        if not row or row[1]!=sha or digest(row[0])!=sha:
            raise ValueError('Version or digest mismatch')
        return row[0]

    def history(self,key,rev):
        return self.db.execute('SELECT sha,actor,action,stamp FROM events WHERE id=? AND rev=? ORDER BY seq',(key,rev)).fetchall()

    def record(self,key,rev,sha,actor,action):
        with self.db as db:
            db.execute('BEGIN IMMEDIATE')
            data=self.read(key,rev,sha)
            prior=self.history(key,rev)[-1]
            allowed={'store':['approve'],'approve':['issue','cancel'],'issue':['issue','cancel'],'cancel':['purge']}
            if not actor or prior[0]!=sha or action not in allowed.get(prior[2],[]):
                raise ValueError('Invalid transition')
            if action=='purge':
                db.execute('DELETE FROM versions WHERE id=? AND rev=?',(key,rev))
            db.execute('INSERT INTO events VALUES(NULL,?,?,?,?,?,unixepoch())',(key,rev,sha,actor,action))
            if action=='issue':
                return data

    def export(self,key,rev,sha,path):
        body=self.read(key,rev,sha) # before the file exists: a refused export leaves nothing behind
        with zipfile.ZipFile(path,'x') as out:
            out.writestr('package.zip',body)
            out.writestr('audit.json',json.dumps(dict(id=key,revision=rev,sha256=sha,events=self.history(key,rev)),indent=2))
