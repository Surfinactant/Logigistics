"""Read PNGs from installed game files or verified publisher downloads. Never execute JARs."""
import hashlib, json, os, re, struct, zipfile, tempfile
from pathlib import Path
from urllib.request import Request, urlopen
from urllib.parse import urlparse

PROJECTS={'computercraft':'cc-tweaked','polyfactory':'polyfactory','farmersdelight':'farmers-delight'}
GAME='26.3'
CACHE=Path(os.getenv('LOCALAPPDATA',Path.home()/'.cache'))/'Logigistics'/'assets'
MANIFEST='https://piston-meta.mojang.com/mc/game/version_manifest_v2.json'
HOSTS={'piston-meta.mojang.com','launchermeta.mojang.com','piston-data.mojang.com','launcher.mojang.com','api.modrinth.com','cdn.modrinth.com'}

def fetch(url,limit,digest=None,algorithm='sha1'):
    def check(u):
        p=urlparse(u)
        if p.scheme!='https' or p.hostname not in HOSTS:raise ValueError('Invalid publisher host')
    check(url)
    with urlopen(Request(url,headers={'User-Agent':'Surfinactant/Logigistics/3.1 (https://github.com/Surfinactant/Logigistics)'}),timeout=25) as r:
        check(r.geturl())
        data=r.read(limit+1)
    if len(data)>limit:raise ValueError('Oversized download')
    if digest is not None and hashlib.new(algorithm,data).hexdigest()!=digest:raise ValueError('Hash mismatch')
    return data

def distribution(ns):
    if ns=='minecraft':
        manifest=json.loads(fetch(MANIFEST,4<<20))
        releases={v['id']:v for v in manifest['versions'] if v['type']=='release'}
        v=releases.get(GAME) or releases[manifest['latest']['release']]
        client=json.loads(fetch(v['url'],4<<20,v['sha1']))['downloads']['client']
        return client['url'],client['sha1'],'sha1'
    versions=json.loads(fetch('https://api.modrinth.com/v2/project/'+PROJECTS[ns]+'/version',24<<20))
    choices=[v for v in versions if v['version_type']=='release' and v['files']]
    if not choices:choices=[v for v in versions if v['files']]
    v=max(choices,key=lambda v:(GAME in v['game_versions'],v['date_published']))
    f=max((f for f in v['files'] if f['filename'].endswith('.jar')),key=lambda f:f['primary'])
    return f['url'],f['hashes']['sha512'],'sha512'

def download(ns):
    import io
    url,digest,alg=distribution(ns)
    data=fetch(url,128<<20,digest,alg)
    CACHE.mkdir(parents=True,exist_ok=True)
    path=CACHE/(ns+'-'+GAME+'.zip')
    with tempfile.TemporaryDirectory(dir=CACHE) as tmp:
        work=Path(tmp)/'pack.zip'
        with zipfile.ZipFile(io.BytesIO(data)) as jar,zipfile.ZipFile(work,'w',zipfile.ZIP_DEFLATED) as pack:
            total=0
            for e in jar.infolist():
                k=e.filename
                if not re.fullmatch(r'assets/'+ns+r'/(?:textures/[a-z0-9_./-]+\.png|(?:models|items)/[a-z0-9_./-]+\.json)',k):continue
                if '..' in k or e.file_size>1048576:continue
                total+=e.file_size
                if total>128<<20:raise ValueError('Resource size')
                pack.writestr(k,jar.read(e))
            if not any(n.endswith('.png') for n in pack.namelist()):raise ValueError('No PNG resources')
        os.replace(work,path)
    return path

def installed():
    home=Path.home();app=Path(os.getenv('APPDATA',home))
    roots=[app/'.minecraft',home/'.minecraft',home/'Library/Application Support/minecraft',
           app/'com.modrinth.theseus/meta',app/'ModrinthApp/meta',app/'PrismLauncher']
    for ns in ['minecraft',*PROJECTS]:
        yield CACHE/(ns+'-'+GAME+'.zip')
    files=set()
    for root in roots:
        for folder in [root/'versions',root/'libraries/com/mojang/minecraft',root/'libraries/net/minecraft/client']:
            files.update(folder.glob('*/*.jar'))
        for pattern in ['*cc-tweaked*.jar','*polyfactory*.jar','*FarmersDelight*.jar','*farmers-delight*.jar']:
            files.update((root/'mods').glob(pattern))
    def priority(p):
        try:return (GAME in p.name,p.stat().st_mtime)
        except OSError:return (False,0)
    yield from sorted(files,key=priority,reverse=True)

def open_pack(path):
    z=zipfile.ZipFile(path)
    namespaces={k.split('/')[1] for k in z.NameToInfo if k.startswith('assets/') and '/textures/' in k and k.endswith('.png')}
    return z,namespaces

def model_paths(z,ns,name):
    def read(path):
        if path not in z.NameToInfo or z.getinfo(path).file_size>131072:return {}
        try:return json.loads(z.read(path))
        except (ValueError,zipfile.BadZipFile):return {}
    def key(s):
        return s.split(':',1) if ':' in s else (ns,s)
    spec=read(f'assets/{ns}/items/{name}.json').get('model',{})
    if isinstance(spec,dict):
        model=spec.get('model',spec.get('fallback',{}))
        if isinstance(model,dict):model=model.get('model')
        if isinstance(model,str):yield key(model)
    yield ns,'item/'+name
    yield ns,'block/'+name

def textures(z,ns,name):
    for space,model in model_paths(z,ns,name):
        values={}
        for depth in range(5):
            obj='assets/'+space+'/models/'+model+'.json'
            if obj not in z.NameToInfo or z.getinfo(obj).file_size>131072:break
            doc=json.loads(z.read(obj))
            for k,v in doc.get('textures',{}).items():values.setdefault(k,v)
            parent=doc.get('parent')
            if not parent:break
            space,model=parent.split(':',1) if ':' in parent else ('minecraft',parent)
        for k in ('layer0','all','front','side','top','particle',*values):
            v=values.get(k)
            if isinstance(v,str) and not v.startswith('#'):
                yield v.split(':',1) if ':' in v else (ns,v)

def png(packs,item):
    ns,_,name=item.partition(':')
    if not _:ns,name='minecraft',ns
    if not re.fullmatch('[a-z0-9_.-]+',ns) or not re.fullmatch('[a-z0-9_./-]+',name) or '..' in ns+name:return
    def paths():
        yield ns,'item/'+name
        yield ns,'block/'+name
        for z in packs:
            try:yield from textures(z,ns,name)
            except (ValueError,TypeError,KeyError,AttributeError,zipfile.BadZipFile):continue
        if ns=='minecraft':
            if name.endswith('shulker_box'):
                color=name.removesuffix('shulker_box').rstrip('_')
                yield ns,'entity/shulker/shulker'+('_'+color if color else '')
                yield ns,'entity/shulker/'+name
            if name in ('chest','trapped_chest','ender_chest'):yield ns,'entity/chest/'+{'chest':'normal','trapped_chest':'trapped','ender_chest':'ender'}[name]
            if name in ('clock','compass','recovery_compass'):yield ns,'item/'+name+'_00'
            if name=='filled_map':yield ns,'item/map'
        for suffix in ('_front','_side','_top'):yield ns,'block/'+name+suffix
    for space,tex in paths():
        k=f'assets/{space}/textures/{tex}.png'
        for z in packs:
            if k in z.NameToInfo and z.getinfo(k).file_size<=1048576:
                raw=z.read(k)
                if raw[:8]==b'\x89PNG\r\n\x1a\n' and max(struct.unpack('>II',raw[16:24]))<=2048:
                    return raw
