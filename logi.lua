-- Logigistics 3.3 | Surfinactant/Logigistics
local mode=...
local sessionUrl,sessionKey=quickUrl,quickToken
local cfg="/logi.cfg"
local function loadFile(path,default)
 if not fs.exists(path) then return default end
 local f=assert(fs.open(path,"r"))
 local t=textutils.unserialize(f.readAll())
 f.close()
 return t or default
end
local function save(path,t)
 local f=assert(fs.open(path,"w"))
 f.write(textutils.serialize(t))
 f.close()
end
local function call(name,method,...)
 if not peripheral.isPresent(name) then return nil end
 local ok,r=pcall(peripheral.call,name,method,...)
 if ok then return r end
end
local function discover(quiet)
 local found,names={},{}
 for _,side in ipairs(peripheral.getNames()) do
  if peripheral.hasType(side,"modem") and call(side,"isWireless")==false then
   for _,n in ipairs(call(side,"getNamesRemote") or {}) do
    if not found[n] and peripheral.hasType(n,"inventory") then
     found[n]=true
     names[#names+1]=n
    end
   end
  end
 end
 table.sort(names)
 if quiet then return names end
 for i,n in ipairs(names) do
  local items=call(n,"list")
  local slot=items and next(items)
  print(i.." "..n.." ["..tostring(call(n,"size")).."]")
  if slot then print("  "..items[slot].name) end
  if i%7==0 and i<#names then print("Enter for more");read() end
 end
 return names
end
local c=loadFile(cfg,{})
local function ask(s,mask) write(s.." > ");return read(mask) end
if mode=="probe" then print(#discover().." wired inventories");return end
if mode=="link" then

 local url=ask("GUI base URL (blank disables)"):gsub("/+$","")
 assert(url=="" or url:match("^https?://[^%s]+$"),"Invalid URL")
 local token=url~="" and ask("Pairing key","*") or ""
 assert(url=="" or #token>=16,"Key too short")
 c.url,c.token=url,token
 save(cfg,c);print("Saved. Run logi");return
end
-- A shared desk has a public label and a fixed set of input and output chests.
local function ports(t,devices)
 local labels,ids,assigned={},{},{}
 if t.desks==nil then return true end
 if type(t.desks)~="table" or #t.desks>64 then return false,"Invalid desks" end
 for _,d in ipairs(t.desks) do
  if type(d)~="table" or type(d.name)~="string" or #d.name>16 or not d.name:match("^[%w_%-]+$") or labels[d.name:lower()] then return false,"Invalid station name" end
  local pcs=d.pcs or {d.pc}
  if type(pcs)~="table" or (not d.pcs and not d.pc) then return false,"Invalid terminal ID" end
  for _,id in ipairs(pcs) do
   if type(id)~="number" or id<0 or id>2147483647 or id%1~=0 or ids[id] then return false,"Invalid terminal ID" end
   ids[id]=true
  end
  if d.pcs then d.pc=pcs[1] or -1 end
  labels[d.name:lower()]=true
  if type(d.ins)~="table" or type(d.outs)~="table" or (#d.outs==0 and (#d.ins==0 or not d.pcs)) then return false,"Need chest" end
  if d.auto~=nil and (type(d.auto)~="boolean" or (d.auto and #d.ins==0)) then return false,"Invalid pickup" end
  if d.title and (type(d.title)~="string" or #d.title>240) then return false,"Invalid title" end
  for i,group in ipairs({d.ins,d.outs}) do
   for _,n in ipairs(group) do
    if type(n)~="string" then return false,"Invalid chest" end
    if assigned[n] then return false,"Duplicate device" end
    assigned[n]=true
    if not ((i==1 and n==t.input) or (i==2 and n==t.output)) then devices[#devices+1]=n end
   end
  end
 end
 return true
end
local function hasInput(t)
 if t.input and t.input~="" then return true end
 for _,d in ipairs(t.desks or {}) do if #d.ins>0 then return true end end
 return false
end
local function pickupEnabled(t)
 local main=t.input and t.input~=""
 for _,d in ipairs(t.desks or {}) do
  if #d.ins>0 and d.auto~=false then return true end
  for _,n in ipairs(d.ins) do if n==t.input then main=false end end
 end
 return main
end
local function validate(t)
 if type(t)~="table" or type(t.store)~="table" or #t.store<1 or type(t.output)~="string"
  or type(t.auto)~="boolean" or type(t.interval)~="number" or t.interval%1~=0 or t.interval<2 or t.interval>15 then
  return false,"Invalid settings"
 end
 local devices={t.output}
 if t.input and t.input~="" then devices[#devices+1]=t.input end
 for _,n in ipairs(t.store) do devices[#devices+1]=n end
 local valid,why=ports(t,devices)
 if not valid then return false,why end
 if t.auto and not hasInput(t) then return false,"No input" end
 local seen={}
 for _,n in ipairs(devices) do
  if type(n)~="string" or seen[n] then return false,"Duplicate device" end
  seen[n]=true
 end
 for _,side in ipairs(peripheral.getNames()) do
  if peripheral.hasType(side,"modem") and call(side,"isWireless")==false then
   local found={}
   for _,n in ipairs(call(side,"getNamesRemote") or {}) do found[n]=true end
   local ok=true
   for _,n in ipairs(devices) do
    if not found[n] or not peripheral.hasType(n,"inventory") or not call(n,"list") then ok=false;break end
   end
   if ok then return true end
  end
 end
 return false,"Check devices and shared cable"
end
local prefixes={store="STOR",out="EXP",["in"]="INC"}
local function assignTags(t)
 local changed=false
 t.tags=t.tags or {}
 local seen,used={},{}
 for _,v in pairs(t.tags) do used[v:lower()]=true end
 local function add(n,role)
  if not n or n=="" or seen[n] then return end
  seen[n]=true
  local id=role.."/"..n
  if t.tags[id] then return end
  local i=1
  local prefix=prefixes[role].."#"
  while used[(prefix..string.format("%03d",i)):lower()] do i=i+1 end
  t.tags[id]=prefix..string.format("%03d",i)
  used[t.tags[id]:lower()]=true
  changed=true
 end
 for _,n in ipairs(t.store or {}) do add(n,"store") end
 add(t.output,"out");add(t.input,"in")
 for _,d in ipairs(t.desks or {}) do
  for _,n in ipairs(d.ins) do add(n,"in") end
  for _,n in ipairs(d.outs) do add(n,"out") end
 end
 return changed
end
local function renameTag(b,name)
 if not b or not name:match("^[%w_#%-]+$") or #name>20 then return "Select chest. Use A-Z 0-9 # _ - (1-20)" end
 local id=b.role.."/"..b.name
 if not c.tags[id] then return "Settings changed" end
 for k,v in pairs(c.tags) do
  if k~=id and name:lower()==v:lower() then return "Tag already used" end
 end
 c.tags[id]=name;b.tag=name
 c.revision=(c.revision or 0)+1
 save(cfg,c)
 return "Saved "..name
end
local function apply(t)
 if type(t)=="table" and t.desks==nil then t.desks=c.desks end
 local ok,why=validate(t)
 if not ok then return false,why end
 local nextCfg={tags=c.tags,desks=t.desks,input=t.input~="" and t.input or nil,output=t.output,store=t.store,auto=t.auto,
  interval=t.interval,url=c.url,token=c.token,revision=(c.revision or 0)+1}
 assignTags(nextCfg)
 save(cfg,nextCfg)
 c=nextCfg
 return true,"Settings saved"
end
if mode=="station" then
 assert(c.store,"Run logi setup first")
 c.desks=c.desks or {}
 for i,d in ipairs(c.desks) do print(i.." "..d.name.." PC "..table.concat(d.pcs or {d.pc},",")) end
 local action=ask("Add: Enter / Remove: number")
 if action~="" then
  assert(c.desks[tonumber(action)],"Unknown number")
  table.remove(c.desks,tonumber(action))
 else
  local d={name=ask("Station name (ASCII)"),pcs={}}
  for v in ask("Terminal IDs (comma / blank)"):gmatch("[^,%s]+") do d.pcs[#d.pcs+1]=assert(tonumber(v),"Invalid ID") end
  d.pc=d.pcs[1] or -1
  local ns=discover()
  local function pick(s)
   local out={}
   for v in ask(s):gmatch("[^,%s]+") do out[#out+1]=assert(ns[tonumber(v)],"Invalid number") end
   return out
  end
  d.ins=pick("IN numbers (blank allowed)")
  d.outs=pick("OUT numbers (blank allowed)")
  d.auto=#d.ins>0 and ask("Auto pickup? y/N"):lower()=="y"
  if d.auto then c.auto=true end
  table.insert(c.desks,d)
 end
 c.auto=c.auto==true;c.interval=c.interval or 4
 if ask("Share stock with network users? YES")=="YES" then assert(apply(c));print("Saved. Run logi") end
 return
end
if mode=="pairtest" then
 local t={input="",output="minecraft:chest_1",store={"minecraft:chest_0"},auto=false,interval=4}
 print("Storage: minecraft:chest_0")
 print("Output:  minecraft:chest_1")
 print("Auto input OFF. Replaces warehouse settings.")
 if ask("Save? type YES")~="YES" then return end
 assert(apply(t))
 print("Saved. Run logi");return
end
if mode=="import" then
 local t=textutils.unserializeJSON(ask("Paste settings JSON"))
 local ok,why=validate(t)
 assert(ok,why)
 print("IN "..(t.input or "-").." OUT "..t.output)
 print(#t.store.." storage. Auto: "..tostring(t.auto))
 if ask("Save? type YES")=="YES" then print(select(2,apply(t))) end
 return
end
if mode~="watch" and ((not c.store and not sessionUrl and (not c.url or c.url=="")) or mode=="setup") then
 local names=discover()
 assert(#names>=2,"Need 2 wired inventories. Check full modems.")
 local a,b=tonumber(ask("IN number (0 = none)")),tonumber(ask("OUT number"))
 assert((a==0 or names[a]) and names[b] and a~=b,"Invalid IN/OUT")
 local s=ask("Storage numbers e.g. 3,4,5 or all")
 local set={}
 if s=="all" then for i in ipairs(names) do set[i]=i~=a and i~=b end
 else
  for x in s:gmatch("[^,%s]+") do
   local i=tonumber(x)
   assert(names[i] and i~=a and i~=b,"Invalid storage")
   set[i]=true
  end
 end
 local st={}
 for i,n in ipairs(names) do if set[i] then st[#st+1]=n end end
 assert(#st>0,"No storage")
 print("IN "..(names[a] or "none").." OUT "..names[b])
 print(#st.." storage. Auto: "..tostring(a~=0))
 if ask("Save? type YES")~="YES" then return end
 assert(apply({input=names[a],output=names[b],store=st,auto=a~=0,interval=c.interval or 4}));print("Saved. Run logi");return
end
local rows,stock,missing,used,total={}, {},{},0,0
local logs=loadFile("/logi.history",{})
if c.store and mode~="watch" and assignTags(c) then save(cfg,c) end
local status,link="Ready","LOCAL"
local auto=hasInput(c) and c.auto~=false
if not c.store then status="Use desktop > Warehouse settings" end
local function note(msg)
 status=msg
 table.insert(logs,1,os.date("!%m-%d %H:%M:%S").." "..msg)
 logs[51]=nil
 save("/logi.history",logs)
end
local function key(x) return x.name..(x.nbt and "#"..x.nbt or "") end
-- Send display data to the desktop only. The NBT digest is an identity, not a payload.
local details={}
local function describeItem(d)
 local t={}
 local function plain(v)
  if type(v)=="string" then return v:sub(1,240) end
  if type(v)=="number" or type(v)=="boolean" then return v end
 end
 for _,key in ipairs({"maxDamage","damage","unbreakable","maxCount","mapId","mapID","mapName","mapScale","dimension","centerX","centerZ"}) do
  t[key]=plain(d[key])
 end
 for _,key in ipairs({"lore","potionEffects","enchantments"}) do
  if type(d[key])=="table" then
   local lines={}
   for i,v in ipairs(d[key]) do
    if i>32 then break end
    if type(v)=="table" then
     lines[#lines+1]={name=plain(v.name),displayName=plain(v.displayName),level=plain(v.level),duration=plain(v.duration)}
    elseif type(v)=="string" then lines[#lines+1]=plain(v) end
   end
   if #lines>0 then t[key]=lines end
  end
 end
 local comp=type(d.components)=="table" and d.components or {}
 t.mapId=t.mapId or t.mapID or plain(comp["minecraft:map_id"]) or plain(d.map)
 local box=d.contents or d.items or d.container or comp["minecraft:container"]
 if type(box)=="table" then
  t.contents={};t.contentsKnown=next(box)==nil
  for _,entry in pairs(box) do
   if type(entry)=="table" then
    local v=entry.item or entry
    if type(v)=="table" and type(v.name or v.id)=="string" then
     t.contentsKnown=true
     t.contents[#t.contents+1]={name=plain(v.displayName or v.name or v.id),count=plain(v.count or v.Count)}
    end
   end
   if #t.contents>=27 then break end
  end
 end
 return t
end
local labels={}
local bins={}
local function describe(n,role,list,size)
 local b={name=n,role=role,tag=c.tags and c.tags[role.."/"..n],online=list~=nil and size~=nil,size=size or 0,slots={}}
 for slot,x in pairs(list or {}) do
  local k=key(x)
  b.slots[#b.slots+1]={slot=slot,key=k,label=labels[k] or x.name,count=x.count}
 end
 bins[#bins+1]=b
end
local function scan()
 bins={}
 rows,stock,missing,used,total={},{},{},0,0
 for _,n in ipairs(c.store or {}) do
  local list,size=call(n,"list"),call(n,"size")
  if list and size then
   total=total+size
   for slot,x in pairs(list) do
    used=used+1
    local k=key(x)
    if not stock[k] then
     if not labels[k] then
      local d=call(n,"getItemDetail",slot)
      if d and key(d)==k then
       labels[k]=d.displayName or x.name
       details[k]=describeItem(d)
      else labels[k]=x.name end
     end
     stock[k]={key=k,label=labels[k],search=(k.." "..labels[k]):lower(),count=0,loc={}}
     rows[#rows+1]=stock[k]
    end
    local r=stock[k]
    r.count=r.count+x.count
    r.loc[#r.loc+1]={n,slot}
   end
  else missing[#missing+1]=n end
  describe(n,"store",list,size)
 end
 for _,n in ipairs({c.output,c.input}) do
  local list=call(n,"list")
  if not list then missing[#missing+1]=n end
  describe(n,n==c.output and "out" or "in",list,call(n,"size"))
 end
 for _,d in ipairs(c.desks or {}) do
  for i,g in ipairs({d.ins,d.outs}) do
   for _,n in ipairs(g) do
    if n~=c.input and n~=c.output then
    local list=call(n,"list")
    if not list then missing[#missing+1]=n end
    describe(n,i==1 and "in" or "out",list,call(n,"size"))
    end
   end
  end
 end
 for k in pairs(labels) do if not stock[k] or not details[k] then labels[k]=nil;details[k]=nil end end
 table.sort(rows,function(a,b)return a.key<b.key end)
end
local function move(n,slot,k,dest,count)
 local x=call(n,"getItemDetail",slot)
 if not x or key(x)~=k then return 0 end
 return call(n,"pushItems",dest,slot,math.min(count,x.count)) or 0
end
local function groupFor(target,station)
 for _,d in ipairs(c.desks or {}) do
  if not station or d.name==station then
   for _,n in ipairs(d.outs) do if n==target then return d.outs end end
  end
 end
end
local function withdraw(k,q,src,outputs)
 local r=stock[k]
 local left=q
 if r then
  for _,out in ipairs(outputs or groupFor(c.output) or {c.output}) do
   if peripheral.isPresent(out) then
    for _,p in ipairs(r.loc) do
     left=left-move(p[1],p[2],k,out,left)
     if left==0 then break end
    end
   end
   if left==0 then break end
  end
 end
 note(src..(left>0 and " PARTIAL " or " OUT ")..(q-left).."/"..q.." "..k)
 return q-left
end
local function deposit(input)
 local list=call(input,"list") or {}
 local moved,requested=0,0
 local changed=false
 for slot,x in pairs(list) do
  local k,left=key(x),x.count
  local seen={}
  local function try(n)
   if left>0 and not seen[n] then
    seen[n]=true
    left=left-move(input,slot,k,n,left)
   end
  end
  if stock[k] then for _,p in ipairs(stock[k].loc) do try(p[1]) end end
  for _,n in ipairs(c.store or {}) do if left==0 then break end;try(n) end
  moved=moved+x.count-left;requested=requested+x.count
  if left<x.count then note("IN +"..(x.count-left).." "..k);changed=true end
  if left>0 then status="Input pending: check space/network" end
 end
 return changed,moved,requested
end
local result={}
local function validOutput(dest)
 if type(dest)~="string" then return false end
 if dest==c.output then return true end
 for _,d in ipairs(c.desks or {}) do
  for _,n in ipairs(d.outs) do if n==dest then return true end end
 end
 return false
end
local function delivery(job)
 if not validOutput(job.target) then return nil end
 if job.station then return groupFor(job.target,job.station) end
 return {job.target}
end
local function webBatch(job)
 local outputs=delivery(job)
 local lines=job.lines
 local invalid={id=job.id,error="Invalid cart"}
 if not c.store or not outputs or type(lines)~="table" or #lines<1 or #lines>16 then return invalid end
 local seen={}
 for _,x in ipairs(lines) do
  if type(x)~="table" or type(x.key)~="string" or #x.key>512 or seen[x.key] or type(x.qty)~="number" or x.qty%1~=0 or x.qty<1 or x.qty>4096 then return invalid end
  seen[x.key]=true
 end
 local receipt={id=job.id,done={},moved=0}
 for i,x in ipairs(lines) do
  local n=withdraw(x.key,x.qty,"WEB",outputs)
  receipt.done[i]={key=x.key,moved=n}
  receipt.moved=receipt.moved+n
 end
 return receipt
end
local function sync()
 local endpoint=sessionUrl or c.url
 if not endpoint or endpoint=="" then return end
 if not http then link="HTTP OFF";return end
 local data={multiStation=1,webCart=1,webOrders=1,bins=bins,version=2,devices=discover(true),settings={desks=c.desks or {},input=c.input or "",output=c.output or "",store=c.store or {},auto=auto,interval=c.interval or 4,revision=c.revision or 0},pc=os.getComputerID(),items={},logs=logs,missing=missing,used=used,total=total,result=result,status=status}
 for i,r in ipairs(rows) do data.items[i]={key=r.key,label=r.label,count=r.count,detail=details[r.key]} end
 local ok,h,err,fail=pcall(http.post,{url=endpoint.."/sync",body=textutils.serializeJSON(data),
  headers={["Content-Type"]="application/json",Authorization="Bearer "..(sessionKey or c.token)},timeout=4,redirect=false})
 if not ok or not h then
  if fail then fail.close() end
  link="GUI ERR";status=tostring(ok and err or h);return
 end
 local job=textutils.unserializeJSON(h.readAll());h.close()
 link="GUI ON"
 if not job or not job.id or job.id==result.id then return end
 if job.revision and job.revision~=(c.revision or 0) then
  result={id=job.id,error="Settings changed"}
 elseif job.kind=="webBatch" then
  result={id=job.id}
  result=webBatch(job)
  scan()
 elseif job.kind=="config" then
  local saved,why=apply(job.settings)
  result={id=job.id}
  if saved then
   auto=c.auto
   note("Settings saved: "..#c.store.." storage")
   scan()
  else result.error=why;status=why end
 elseif c.store and type(job.qty)=="number" and job.qty%1==0 and job.qty>=1 and job.qty<=1000000 and type(job.key)=="string" then
  if job.kind=="web" or job.target then
   local outputs=delivery(job)
   if not outputs or (job.kind=="web" and job.qty>4096) then result={id=job.id,error="Invalid destination"}
   else result={id=job.id,moved=withdraw(job.key,job.qty,job.kind=="web" and "WEB" or "PC",outputs)} end
  else result={id=job.id,moved=withdraw(job.key,job.qty,"PC")} end
  scan()
 end
 if job.kind=="webBatch" then return true end
end
if mode=="watch" then
 local url=ask("HTTPS base URL"):gsub("/+$","")
 local token=ask("Observer key","*")
 assert(http and url:match("^https?://") and #token>=16,"Check URL/key and HTTP")
 print("Read only: all wired inventories. Ctrl+T exits")
 while true do
  c={store=discover(true),tags=c.tags};assignTags(c)
  scan()
  local ok,h,err,fail=pcall(http.post,{url=url.."/observe",
   body=textutils.serializeJSON({pc=os.getComputerID(),bins=bins}),
   headers={["Content-Type"]="application/json",Authorization="Bearer "..token},timeout=5,redirect=false})
  if ok and h then h.close();print("Synced "..#bins.." inventories")
  else if fail then fail.close() end;print("Sync failed: "..tostring(ok and err or h)) end
  sleep(8)
 end
end
-- Only the warehouse owner can change station routing. The client never supplies a chest.
local boot=tostring(os.epoch and os.epoch("utc") or 0).."-"..os.getComputerID().."-"..math.random(100000,999999)
local recent,sequence={},{}
local function desk(name)
 for _,d in ipairs(c.desks or {}) do if d.name==name then return d end end
end
local function online(names)
 for _,n in ipairs(names) do if peripheral.isPresent(n) then return true end end
 return false
end
local function process(req)
 if type(req)~="table" or req.v~="LG3" or not c.store or not c.desks or #c.desks==0 then return end
 if type(req.id)~="string" or #req.id>72 or type(req.pc)~="number" then return end
 local version=boot..":"..(c.revision or 0)
 local answer={v="LG3",id=req.id,pc=req.pc,version=version,hub=os.getComputerID(),hop=req.hop}
 if req.op=="list" then
  answer.places={}
  for i,d in ipairs(c.desks) do
   local pcs=d.pcs or {d.pc}
   local terminal=pcs[1] or -1
   for _,id in ipairs(pcs) do if req.pc==id then terminal=id end end
   answer.places[i]={name=d.name,pc=terminal,pcs=pcs,ok=online(d.outs),receive=online(d.ins)}
  end
  local query=type(req.q)=="string" and req.q:sub(1,48):lower() or ""
  local offset=math.max(0,math.floor(tonumber(req.offset) or 0))
  local limit=math.min(48,math.max(1,math.floor(tonumber(req.limit) or 12)))
  answer.items={};answer.total=0
  for _,r in ipairs(rows) do
   if query=="" or r.search:find(query,1,true) then
    answer.total=answer.total+1
    if answer.total>offset and #answer.items<limit then
     answer.items[#answer.items+1]={key=r.key,label=r.label,count=r.count}
    end
   end
  end
  return answer
 end
 if req.op~="order" and req.op~="collect" then return end
 if req.hub~=answer.hub then return end
 local rid=req.pc.."/"..req.id
 if recent[rid] then return recent[rid] end
 local d=desk(req.dest)
 if req.version~=version or not d then answer.error="Refresh & try again";return answer end
 local action=req.op=="collect"
 if not online(action and d.ins or d.outs) then answer.error="Chest offline";return answer end
 if not action then
  if type(req.lines)~="table" or #req.lines<1 or #req.lines>16 then answer.error="Bad cart";return answer end
  local seen={}
  for _,x in ipairs(req.lines) do
   if type(x)~="table" or type(x.key)~="string" or #x.key>512 or seen[x.key] or type(x.qty)~="number" or x.qty<1 or x.qty>4096 or x.qty%1~=0 then answer.error="Invalid line";return answer end
   seen[x.key]=true
  end
 end
 sequence[#sequence+1]=rid
 if #sequence>256 then recent[table.remove(sequence,1)]=nil end
 recent[rid]={v="LG3",pc=req.pc,version=version,id=req.id,hub=answer.hub,hop=req.hop,error="Check chest first"}
 answer.done={};answer.moved=0;answer.requested=0
 if action then
  for _,n in ipairs(d.ins) do
   local _,count,totalIn=deposit(n)
   answer.moved=answer.moved+count;answer.requested=answer.requested+totalIn
  end
 else
  for _,x in ipairs(req.lines) do
   local n=withdraw(x.key,x.qty,d.name.." #"..req.pc,d.outs)
   answer.done[#answer.done+1]={key=x.key,qty=x.qty,moved=n}
   answer.requested=answer.requested+x.qty
   answer.moved=answer.moved+n
  end
 end
 recent[rid]=answer
 return answer,true
end
local function sendReply(side,reply)
 if reply then call(side,"transmit",47201,47200,reply) end
end
local opened={}
local function radios()
 for _,side in ipairs(peripheral.getNames()) do
  if peripheral.hasType(side,"modem") and not call(side,"isOpen",47200) then
   call(side,"open",47200);opened[side]=true
  end
 end
end
local mailbox={}
local function capture()
 while true do
  local ev,side,ch,rc,msg=os.pullEvent()
  if ev=="modem_message" and ch==47200 and type(msg)=="table" and msg.v=="LG3" then
   if #mailbox<80 then
    mailbox[#mailbox+1]={side,msg}
    if #mailbox==1 then os.queueEvent("logi_ready") end
   end
  elseif ev=="peripheral" then radios() end
 end
end
local w,h=term.getSize()
local filter,selected,page,amount,field="",nil,1,"64","search"
local visible={}
local revision=c.revision
local function line(y,s,bg,fg)
 term.setCursorPos(1,y);term.setBackgroundColor(bg or colors.black);term.setTextColor(fg or colors.white)
 term.clearLine();term.write(s:sub(1,w))
end
local function label(r)
 return r.label..(r.key:find("#",1,true) and " @"..r.key:sub(-7) or "")
end
local editing=mode=="tag"
local tagPage,target,draft,tagMessage=1,nil,"","Select a chest"
local function tagScreen()
 local cap=h-6
 local pages=math.max(1,math.ceil(#bins/cap))
 tagPage=math.max(1,math.min(pages,tagPage))
 line(1," [Back]  Chest tags   "..tagPage.."/"..pages,colors.orange,colors.black)
 line(2," Alias                 Device",colors.gray)
 visible={}
 for y=3,h-4 do
  local b=bins[(tagPage-1)*cap+y-2]
  visible[y]=b
  line(y,b and string.format(" %-21s %s",b.tag or "-",b.name) or "",b and b.name==target and colors.blue or colors.black)
 end
 line(h-3," [ < ] [ > ]   "..(target or ""),colors.gray)
 line(h-2," Tag: "..draft.."_",colors.black,colors.yellow)
 line(h-1," [ SAVE ]    [ Clear ]    [ Back ]",colors.orange,colors.black)
 line(h,tagMessage)
end
local function tagEvent(e,a,x,y)
 local commit=false
 if e=="mouse_scroll" then tagPage=tagPage+a
 elseif e=="mouse_click" and a==1 then
  if visible[y] then target=visible[y].name;draft="";tagMessage="Type tag, then Enter"
  elseif y==1 or (y==h-1 and x>=25) then editing=false
  elseif y==h-3 and x<=12 then tagPage=tagPage+(x<=6 and -1 or 1)
  elseif y==h-1 then if x<=10 then commit=true else draft="" end end
 elseif e=="char" or e=="paste" then draft=(draft..a:gsub("[^%w_#%-]","")):sub(1,20)
 elseif e=="key" and a==keys.backspace then draft=draft:sub(1,-2)
 elseif e=="key" and a==keys.enter then commit=true end
 if commit then
  tagMessage="Select a chest"
  for _,b in ipairs(bins) do if b.name==target then tagMessage=renameTag(b,draft);break end end
 end
end
local function draw()
 if editing then tagScreen();return end
 if revision~=c.revision then selected=nil;revision=c.revision;page=1 end
 local list={}
 for _,r in ipairs(rows) do
  if r.search:find(filter:lower(),1,true) then list[#list+1]=r end
 end
 local cap=h-7
 local pages=math.max(1,math.ceil(#list/cap))
 page=math.min(pages,math.max(1,page))
 line(1," [Tags] DC #"..os.getComputerID().."  "..link.."  "..#(c.desks or {}).." desks  "..used.."/"..total,colors.orange,colors.black)
 line(2," Find  "..filter..(field=="search" and "_" or ""),colors.gray)
 line(3," Item   "..page.."/"..pages.."    Offline "..#missing.."      Count",colors.black,#missing>0 and colors.red or colors.orange)
 visible={}
 for y=4,h-4 do
  local r=list[(page-1)*cap+y-3]
  visible[y]=r
  line(y,r and string.format(" %-"..(w-12).."s %9d",label(r):sub(1,w-12),r.count) or "",r and r.key==selected and colors.blue or y%2==0 and colors.gray or colors.black)
 end
 line(h-3,selected or " Select item | Tab: qty | F10: quit",colors.black,colors.yellow)
 line(h-2," Qty "..amount..(field=="qty" and "_" or "")..string.rep(" ",8-#amount-(field=="qty" and 1 or 0)).."[ WITHDRAW ]  [ CLEAR ] [1][64][ALL]",colors.orange,colors.black)
 line(h-1," [ < ] [ > ]  [Refresh]  [Auto "..(auto and "ON " or "OFF").."]  [Quit]",colors.gray)
 line(h,status,colors.black,colors.lightGray)
end
local function send()
 local q=tonumber(amount)
 if selected and stock[selected] and q and q>=1 and q<=1000000 then
  withdraw(selected,q,"MC");scan();selected=nil
 else status="Select item and quantity 1-1000000" end
end
local function refresh()
 scan()
 if auto then
  local changed,covered=false,{}
  for _,d in ipairs(c.desks or {}) do
   for _,n in ipairs(d.ins) do
    covered[n]=true
    if d.auto~=false and deposit(n) then changed=true end
   end
  end
  if c.input and not covered[c.input] and deposit(c.input) then changed=true end
  if changed then scan() end
 end
 local ok,err=pcall(sync)
 if ok and err==true then ok,err=pcall(sync) end
 if not ok then link="GUI ERR";status=tostring(err) end
end
assert(w>=45 and h>=10,"Use Advanced Computer")
local function hub()
line(1,"Scanning warehouse...")
refresh();draw()
local timer=os.startTimer(c.interval or 4)
local deadline=os.clock()+(c.interval or 4)
while true do
 local e,a,x,y
 if #mailbox>0 then
  local pair=table.remove(mailbox,1)
  local ok,res,dirty=pcall(process,pair[2])
  if ok then sendReply(pair[1],res) else status="Order error: "..tostring(res) end
  if dirty or not ok then scan();draw() end
  if #mailbox>0 then os.queueEvent("logi_ready") end
 end
 if os.clock()>=deadline then e,a="timer",timer else e,a,x,y=os.pullEvent() end
 if e=="timer" and a==timer then refresh();timer=os.startTimer(c.interval or 4);deadline=os.clock()+(c.interval or 4)
 elseif e=="key" and a==keys.f10 then break
 elseif editing then tagEvent(e,a,x,y)
 elseif e=="mouse_click" and a==1 and y==1 and x<=8 then editing=true
 elseif e=="mouse_scroll" then page=page+a
 elseif e=="mouse_click" and a==1 then
  if visible[y] then selected=visible[y].key;field="qty"
  elseif y==2 then field="search"
  elseif y==h-2 then
   if x<=13 then field="qty";amount=""
   elseif x<=25 then send()
   elseif x<=36 then filter="";field="search";selected=nil;page=1
   elseif x>=38 and x<=40 then amount="1";field="qty"
   elseif x>=41 and x<=44 then amount="64";field="qty"
   elseif x>=45 and x<=49 and stock[selected] then amount=tostring(math.min(1000000,stock[selected].count));field="qty" end
  elseif y==h-1 then
   if x<=6 then page=page-1 elseif x<=12 then page=page+1 elseif x<=23 then scan()
   elseif x<=35 then
    if pickupEnabled(c) or auto then
     auto=not auto;c.auto=auto;c.revision=(c.revision or 0)+1;save(cfg,c)
    else status="Enable auto pickup in station settings." end
   elseif x<=43 then break end
  end
 elseif e=="char" or e=="paste" then
  if field=="search" then filter=(filter..a):sub(1,w-9);page=1;selected=nil
  else amount=(amount..a:gsub("%D","")):sub(1,7) end
 elseif e=="key" then
  if a==keys.f10 then break
  elseif a==keys.backspace then
   if field=="qty" then amount=amount:sub(1,-2) else filter=filter:sub(1,-2);page=1;selected=nil end
  elseif a==keys.tab then field=field=="qty" and "search" or "qty"
  elseif a==keys.enter and field=="qty" then send() end
 else e=nil end
 if e then draw() end
end
term.setBackgroundColor(colors.black);term.setTextColor(colors.white);term.clear();term.setCursorPos(1,1)
end
if parallel then
 radios()
 local ok,err=pcall(parallel.waitForAny,hub,capture)
 for side in pairs(opened) do call(side,"close",47200) end
 if not ok then error(err,0) end
else hub() end
