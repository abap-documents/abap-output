"""Generate local delivery evidence from a trusted Studio archive. Never connects to a provider."""
import argparse, json, sqlite3, zipfile, re
from pathlib import Path
from outbox import MAX_BYTES, Outbox, mail

def prepare(source,folder):
    folder=Path(folder)
    with zipfile.ZipFile(source) as bundle:
        entries=bundle.infolist()
        if len(entries)>64 or len(set(bundle.namelist()))!=len(entries) or sum(e.file_size for e in entries)>64000000:
            raise ValueError('Archive size or duplicate entries')
        meta=json.loads(bundle.read('order.json'))
        checks=json.loads(bundle.read('checks.json'))
        number=meta['number']
        # the number names the attachments, so it follows the outbox's rule for a file name
        if not isinstance(number,str) or not re.fullmatch(r'[A-Za-z0-9][-A-Za-z0-9._]{0,31}',number) or checks['kind']!=meta['kind'] or checks['currency']!=meta['currency']:
            raise ValueError('Inconsistent manifest')
        files=[]
        for ext,mime in [('pdf','application/pdf'),('xml','application/xml'),('docx','application/vnd.openxmlformats-officedocument.wordprocessingml.document')]:
            name=number+'.'+ext
            if name in bundle.namelist():
                files.append(dict(name=name,mime=mime,content=bundle.read(name)))
        if not files or not files[0]['content'].startswith(b'%PDF'):raise ValueError('Missing PDF')
        if sum(len(f['content']) for f in files)>MAX_BYTES:raise ValueError('Documents exceed 10 MiB')
    folder.mkdir(parents=True,exist_ok=False)
    q=Outbox(folder/'jobs.sqlite',[('demo','STORE','preview'),('demo','MAIL','buyer@example.invalid')])
    try:
        for channel,key,dest in [('STORE','archive','preview'),('MAIL','message','buyer@example.invalid')]:
            q.submit('demo',channel,[(key,dest)],'Preview '+number,'<p>Sample documents attached.</p>',files)
        q.dispatch('archive')
        def write_message(key,channel,dest,payload):
            (folder/'preview.eml').write_bytes(mail('sender@example.invalid',dest,payload,key).as_bytes())
            return True
        q.dispatch('message',write_message)
        history=q.db.execute('SELECT id,state FROM event ORDER BY seq').fetchall()
        (folder/'history.json').write_text(json.dumps(history,indent=2))
        return history
    finally:
        q.db.close()

if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('source')
    cli.add_argument('new_folder')
    args=cli.parse_args()
    prepare(args.source,args.new_folder)
