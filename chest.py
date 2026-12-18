"""Local textures and hover-only inventory details. Requires Tk 8.6."""
import tkinter as tk, zipfile, struct, re
from collections import Counter
from functools import lru_cache

import official_assets as resources
import threading,queue

class Assets:
    def __init__(self):
        self.packs=[];self.known=set();self.inbox=queue.Queue();self.errors=set()
        self.started=False;self.loading=False

    def start(self):
        if self.started:return
        self.started=self.loading=True
        def load():
            known=set()
            def add(path):
                z,names=resources.open_pack(path)
                if names-known:
                    resources.read_names(z,names);known.update(names);self.inbox.put((z,names))
                else:z.close()
            try:
                for path in resources.installed():
                    try:
                        if path.is_file():add(path)
                        if known.issuperset({'minecraft',*resources.PROJECTS}):break
                    except (OSError,zipfile.BadZipFile):continue
                try:
                    resources.LANG['ko_kr'].update(resources.korean())
                    self.inbox.put((None,True))
                except Exception:self.inbox.put((None,'ko_kr'))
                for ns in ['minecraft',*resources.PROJECTS]:
                    if ns in known:continue
                    try:add(resources.download(ns))
                    except Exception:self.inbox.put((None,ns))
            finally:self.inbox.put((None,None))
        threading.Thread(target=load,daemon=True).start()

    def poll(self):
        changed=False
        while not self.inbox.empty():
            z,names=self.inbox.get()
            if z:self.packs.append(z);self.known.update(names)
            elif names is True:pass
            elif names:self.errors.add(names)
            else:self.loading=False
            changed=True
        if changed:self.icon.cache_clear()
        return changed

    @lru_cache(maxsize=320)
    def icon(self,item):
        try:
            raw=resources.png(self.packs,item)
            if raw:
                im=tk.PhotoImage(data=raw,format='png')
                n=min(im.width(),im.height())
                if n<1:raise ValueError
                tile=tk.PhotoImage(width=n,height=n)
                tile.tk.call(str(tile),'copy',str(im),'-from',0,0,n,n)
                return tile.zoom(max(1,40//n)) if n<=40 else tile.subsample((n+39)//40)
        except (tk.TclError,ValueError,OSError,zipfile.BadZipFile,struct.error):pass
        return None

def info(row):
    d=row.get('detail') or {}
    ident,_,nbt=row['key'].partition('#')
    lines=[row['label'],f"보유 {row['count']:,}개"]
    for enchant in d.get('enchantments') or []:
        if isinstance(enchant,str):lines.append(enchant);continue
        title=enchant.get('displayName') or enchant.get('name','')
        if enchant.get('level') is not None and not re.search(r' (?:[IVX]+|[0-9]+)$',title):title+=f" {enchant['level']}" 
        lines.append('✦ '+title)
    if d.get('unbreakable'):lines.append('파괴 불가')
    elif d.get('maxDamage'):
        m=d['maxDamage'];lines.append(f"내구도 {m-d.get('damage',0)} / {m}")
    for effect in d.get('potionEffects') or []:
        if isinstance(effect,dict):
            lines.append((effect.get('displayName') or effect.get('name',''))+(f"  {effect['duration']}초" if effect.get('duration') else ''))
    lines.extend(x for x in d.get('lore') or [] if isinstance(x,str))
    if ident.endswith(':filled_map') or 'mapId' in d:
        lines.append(f"지도 #{d['mapId']}" if d.get('mapId') is not None else '지도 번호를 서버에서 제공하지 않음')
        for k,t in [('mapName','지도명'),('dimension','차원'),('mapScale','축척 단계')]:
            if k in d:lines.append(f'{t}  {d[k]}')
        if 'centerX' in d and 'centerZ' in d:lines.append(f"중심 X {d['centerX']}  Z {d['centerZ']}")
    if ident.endswith('shulker_box') or d.get('contentsKnown'):
        if not d.get('contentsKnown'):lines.append('내용물을 서버에서 제공하지 않음')
        elif not d.get('contents'):lines.append('빈 상자')
        else:
            contents=Counter()
            for it in d['contents']:
                if it.get('count') is None:lines.append('  '+it['name'])
                else:contents[it['name']]+=int(it['count'])
            lines.extend(f"  {k.removeprefix('minecraft:')}  ×{v}" for k,v in contents.items())
    lines.append(ident)
    if nbt:lines.append('NBT  '+nbt[:12])
    return lines

class Chest(tk.Frame):
    def __init__(self,parent):
        super().__init__(parent,bg='#c6c6c6',padx=8,pady=8)
        self.assets=Assets()
        self.rows=[];self.selected=None;self.tip=None;self.images=[]
        self.size=54
        self.left=self.offset=self.columns=0
        self.query=''
        self.status=tk.Label(self,bg='#c6c6c6',fg='#29232d')
        self.status.pack(side='bottom',pady=(5,0))
        self.scrollbar=tk.Scrollbar(self,orient='vertical',command=self.scroll)
        self.scrollbar.pack(side='right',fill='y')
        self.canvas=c=tk.Canvas(self,bg='#c6c6c6',highlightthickness=0,width=1,height=1,takefocus=True)
        c.pack(fill='both',expand=True)
        c.bind('<Configure>',lambda e:self.paint())
        c.bind('<Motion>',self.hover)
        c.bind('<Leave>',lambda e:self.hide())
        c.bind('<Button-1>',self.click)
        c.bind('<MouseWheel>',self.wheel)
        for key,v in [('<Button-4>',-1),('<Button-5>',1),('<Up>',-1),('<Down>',1)]:
            c.bind(key,lambda e,v=v:self.scroll('scroll',v,'units'))
        c.bind('<Home>',lambda e:self.scroll('moveto',0))
        c.bind('<End>',lambda e:self.scroll('moveto',1))
        self.bind('<Unmap>',lambda e:self.hide())

    def update_rows(self,rows,query=''):
        if not self.assets.started:
            self.assets.start()
            self.after(200,self.poll)
        if self.rows==rows and self.query==query:return
        positions={r['key']:i for i,r in enumerate(rows)}
        if query!=self.query:
            self.offset=0
        elif self.columns and self.offset:
            i=(self.offset//self.size)*self.columns
            for j in range(i,min(i+self.columns,len(self.rows))):
                key=self.rows[j]['key']
                if key in positions:
                    self.offset=(positions[key]//self.columns)*self.size+self.offset%self.size
                    break
        self.query=query
        self.rows=rows
        if self.selected not in positions:self.selected=None
        self.paint()

    def poll(self):
        if self.assets.poll():
            self.paint()
            self.event_generate("<<NamesLoaded>>")
        if self.assets.loading:self.after(200,self.poll)

    def hide(self):
        if self.tip:self.tip.destroy();self.tip=None

    def wheel(self,e):
        # High-resolution Windows wheels may emit deltas smaller than 120.
        scale=120 if self.tk.call('tk','windowingsystem')=='win32' else 1
        pixels=round(e.delta*self.size/scale)
        if e.delta and not pixels:pixels=1 if e.delta>0 else -1
        self.scroll('scroll',-pixels,'pixels')
        return 'break'

    def scroll(self,action,value,unit=None):
        if not self.columns:return
        height=self.canvas.winfo_height()
        extent=((len(self.rows)+self.columns-1)//self.columns)*self.size
        if action=='moveto':
            pos=round(float(value)*extent)
        else:
            step={'units':self.size,'pixels':1,'pages':max(1,height-self.size)}[unit]
            pos=self.offset+int(value)*step
        pos=max(0,min(pos,extent-height))
        if pos!=self.offset:
            self.offset=pos
            self.paint()

    def paint(self):
        self.hide()
        c=self.canvas
        w,h=c.winfo_width(),c.winfo_height()
        if min(w,h)<2:return
        size=self.size
        cols=max(1,w//size)
        if self.columns and self.columns!=cols:
            anchor=self.offset//size*self.columns
            self.offset=(anchor//cols)*size+self.offset%size
        self.columns=cols
        self.left=max(0,(w-cols*size)//2)
        extent=((len(self.rows)+cols-1)//cols)*size
        self.offset=max(0,min(self.offset,extent-h))
        self.scrollbar.set(self.offset/max(1,extent),min(1,(self.offset+h)/max(1,extent)))
        first=self.offset//size*cols
        stop=min(len(self.rows),((self.offset+h+size-1)//size)*cols)
        c.delete('all');self.images=[]
        msg='공식 PNG 로딩 중' if self.assets.loading else ('일부 리소스 다운로드 실패' if self.assets.errors else '마우스를 올려 상세 보기')
        self.status.config(text=f'{len(self.rows):,}종    ·    {msg}')
        if not self.rows:
            c.create_text(w//2,h//2,text='검색 결과가 없습니다' if self.query else '표시할 재고가 없습니다',fill='#494949')
            return
        for j in range(first,stop):
            x,y=self.left+j%cols*size,j//cols*size-self.offset
            row=self.rows[j]
            active=row and self.selected==row['key']
            c.create_rectangle(x,y,x+size-1,y+size-1,fill='#fff',outline='')
            c.create_rectangle(x,y,x+size-3,y+size-3,fill='#393939',outline='')
            c.create_rectangle(x+3,y+3,x+size-3,y+size-3,fill='#bb9956' if active else '#878787',outline='#ffcf66' if active else '')
            img=self.assets.icon(row['key'].split('#')[0])
            self.images.append(img)
            if img:c.create_image(x+size//2,y+size//2-2,image=img)
            else:c.create_text(x+size//2,y+size//2-2,text='…' if self.assets.loading else '?',fill='white',font=('Consolas',16))
            if (row.get('detail') or {}).get('enchantments'):
                c.create_text(x+10,y+10,text='✦',fill='#ecbbff',font=('Segoe UI',12,'bold'))
            count=row['count']
            label=str(count) if count<100000 else f'{count//1000}k'
            for offset,color in [(2,'#202020'),(0,'white')]:
                c.create_text(x+size-5+offset,y+size-4+offset,text=label,anchor='se',fill=color,font=('Consolas',11,'bold'))

    def at(self,e):
        if not self.columns or not 0<=e.y<self.canvas.winfo_height():return
        x=(e.x-self.left)//self.size
        j=(e.y+self.offset)//self.size*self.columns+x
        if 0<=x<self.columns and 0<=j<len(self.rows):return self.rows[j]

    def click(self,e):
        self.canvas.focus_set()
        r=self.at(e)
        self.selected=r['key'] if r else None
        self.paint();self.hover(e)

    def hover(self,e):
        r=self.at(e)
        if not r:self.hide();return
        if self.tip and self.tip.key==r['key']:return
        self.hide()
        t=self.tip=tk.Toplevel(self);t.key=r['key']
        t.withdraw();t.overrideredirect(True);t.configure(bg='#6634ad',padx=2,pady=2)
        data=info(r)
        kr,en,guess=resources.names(r['key'],r['label'])
        head=tk.Frame(t,bg='#180f24')
        head.pack(fill='x')
        def fragment(text,fg='#ffd777',size=10):
            tk.Label(head,text=text,bg='#180f24',fg=fg,font=('Malgun Gothic',size,'bold'),wraplength=240).pack(side='left')
        fragment('  '+(kr or en))
        if guess:fragment(' (?)','#ff922c',8)
        if kr:fragment(' ('+en+')  ')
        ident=r['key'].partition('#')[0]
        data=[ident]+[v for v in data[1:] if v!=ident]
        if r['label'] not in (ident,kr,en):data.insert(1,r['label'])
        for i,line in enumerate(data):
            color='#a9a1bc' if i==0 else '#ad94e2' if line.startswith('✦') else '#b2bbc9' if ':' in line or line.startswith('NBT') else '#f1ebff'
            tk.Label(t,text=line,bg='#180f24',fg=color,padx=10,pady=1,anchor='w',justify='left',
                     wraplength=380,font=('Malgun Gothic',10 if i==0 else 9,'bold' if i==0 else 'normal')).pack(fill='x')
        t.update_idletasks()
        width,height=t.winfo_reqwidth(),t.winfo_reqheight()
        x=e.x_root+16
        if x+width>t.winfo_screenwidth():x=e.x_root-width-12
        y=min(e.y_root+12,t.winfo_screenheight()-height-45)
        t.geometry(f'+{max(0,x)}+{max(0,y)}');t.deiconify();t.lift()
