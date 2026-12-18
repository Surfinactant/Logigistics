"""Read PNGs from installed game files or verified publisher downloads. Never execute JARs."""
import hashlib, json, os, re, struct, zipfile, tempfile
from pathlib import Path
from urllib.request import Request, urlopen
from urllib.parse import urlparse

PROJECTS={'computercraft':'cc-tweaked','polyfactory':'polyfactory','farmersdelight':'farmers-delight'}
GAME='26.3'
CACHE=Path(os.getenv('LOCALAPPDATA',Path.home()/'.cache'))/'Logigistics'/'assets'
MANIFEST='https://piston-meta.mojang.com/mc/game/version_manifest_v2.json'
HOSTS={'resources.download.minecraft.net','piston-meta.mojang.com','launchermeta.mojang.com','piston-data.mojang.com','launcher.mojang.com','api.modrinth.com','cdn.modrinth.com'}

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
                if not re.fullmatch(r'assets/'+ns+r'/(?:textures/[a-z0-9_./-]+\.png|(?:lang|models|items)/[a-z0-9_./-]+\.json)',k):continue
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

def korean():
    lang=CACHE/'ko_kr.json'
    if lang.exists():return json.loads(lang.read_bytes())
    app=Path(os.getenv('APPDATA',Path.home()))
    for folder in (app/'.minecraft/assets',app/'com.modrinth.theseus/meta/assets',app/'PrismLauncher/assets',Path.home()/'.minecraft/assets'):
        for idx in sorted((folder/'indexes').glob('*.json'),key=lambda p:p.stat().st_mtime,reverse=True):
            try:
                h=json.loads(idx.read_bytes())['objects']['minecraft/lang/ko_kr.json']['hash']
                if not re.fullmatch('[a-f0-9]{40}',h):continue
                data=(folder/'objects'/h[:2]/h).read_bytes()
                if hashlib.sha1(data).hexdigest()==h:return json.loads(data)
            except (OSError,KeyError,ValueError):continue
    manifest=json.loads(fetch(MANIFEST,4<<20))
    releases={v['id']:v for v in manifest['versions'] if v['type']=='release'}
    v=releases.get(GAME) or releases[manifest['latest']['release']]
    index=json.loads(fetch(v['url'],4<<20,v['sha1']))['assetIndex']
    h=json.loads(fetch(index['url'],16<<20,index['sha1']))['objects']['minecraft/lang/ko_kr.json']['hash']
    data=fetch('https://resources.download.minecraft.net/'+h[:2]+'/'+h,4<<20,h)
    result=json.loads(data)
    CACHE.mkdir(parents=True,exist_ok=True)
    lang.write_bytes(data)
    return result

LANG={'en_us':{},'ko_kr':{}}
GUESSES=json.loads(Path(__file__).with_name('tentative.json').read_bytes())
def read_names(z,names):
    for ns in names:
        for loc in LANG:
            path=f'assets/{ns}/lang/{loc}.json'
            if path not in z.NameToInfo or z.getinfo(path).file_size>4<<20:continue
            try:
                for k,v in json.loads(z.read(path)).items():
                    if isinstance(v,str):LANG[loc].setdefault(k,v)
            except (ValueError,AttributeError,zipfile.BadZipFile):continue

def names(key,label):
    ident=key.partition('#')[0]
    ns,_,item=ident.partition(':')
    if not _:return '',label,False
    keys=[f'{k}.{ns}.{item}' for k in ('item','block')]
    k=next((k for k in keys if k in LANG['en_us']),None)
    if not k:k=next((k for k in keys if k in LANG['ko_kr'] or k in GUESSES),keys[0])
    en=LANG['en_us'].get(k) or label
    if '%' in en or en==ident:en=item.replace('_',' ').title()
    kr=LANG['ko_kr'].get(k)
    if kr and '%' not in kr:return kr,en,False
    if k in GUESSES:return GUESSES[k],en,True
    words={'iron':'철','gold':'금','golden':'황금','diamond':'다이아몬드','stone':'돌','copper':'구리','oak':'참나무','cobblestone':'조약돌','redstone':'레드스톤','steel':'강철','plate':'판','wood':'목재','bread':'빵','meat':'고기','apple':'사과','dust':'가루','bucket':'양동이','slab':'반 블록','planks':'판자','sword':'검','pickaxe':'곡괭이','ore':'광석','chest':'상자','ingot':'주괴','gear':'기어','machine':'기계','press':'압착기','motor':'모터','pipe':'관','block':'블록','filter':'필터','hammer':'망치','cable':'케이블','advanced':'고급','computer':'컴퓨터','shulker':'셜커','box':'상자','map':'지도','filled':'채워진','book':'책','enchanted':'마법이 부여된','wireless':'무선','modem':'모뎀','pocket':'포켓','monitor':'모니터'}
    parts=en.split()
    guess=' '.join(words.get(w.lower(),w) for w in parts)
    if guess==en:guess=' '.join(words.get(w,w.title()) for w in item.split('_'))
    if not re.search('[가-힣]',guess):guess=guess+' 아이템'
    return guess,en,True

def display(key,label):
    kr,en,guess=names(key,label)
    return (kr+(' (?)' if guess else '')+' ('+en+')') if kr else en
