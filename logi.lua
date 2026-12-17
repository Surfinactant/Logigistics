-- Logigistics 2.2 | Surfinactant/Logigistics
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
local function validate(t)
 if type(t)~="table" or type(t.store)~="table" or #t.store<1 or type(t.output)~="string"
  or type(t.auto)~="boolean" or type(t.interval)~="number" or t.interval%1~=0 or t.interval<2 or t.interval>15 then
  return false,"Invalid settings"
 end
 local devices={t.output}
 if t.input and t.input~="" then devices[#devices+1]=t.input elseif t.auto then return false,"No input" end
 for _,n in ipairs(t.store) do devices[#devices+1]=n end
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
local function apply(t)
 local ok,why=validate(t)
 if not ok then return false,why end
 local nextCfg={input=t.input~="" and t.input or nil,output=t.output,store=t.store,auto=t.auto,
  interval=t.interval,url=c.url,token=c.token,revision=(c.revision or 0)+1}
 save(cfg,nextCfg)
 c=nextCfg
 return true,"Settings saved"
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
local status,link="Ready","LOCAL"
local auto=c.input~=nil and c.auto~=false
if not c.store then status="Use desktop > Warehouse settings" end
local function note(msg)
 status=msg
 table.insert(logs,1,os.date("!%m-%d %H:%M:%S").." "..msg)
 logs[51]=nil
 save("/logi.history",logs)
end
local function key(x) return x.name..(x.nbt and "#"..x.nbt or "") end
local labels={}
local bins={}
local function describe(n,role,list,size)
 local b={name=n,role=role,online=list~=nil and size~=nil,size=size or 0,slots={}}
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
      labels[k]=d and d.displayName or x.name
     end
     stock[k]={key=k,label=labels[k],count=0,loc={}}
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
 table.sort(rows,function(a,b)return a.key<b.key end)
end
local function move(n,slot,k,dest,count)
 local x=call(n,"getItemDetail",slot)
 if not x or key(x)~=k then return 0 end
 return call(n,"pushItems",dest,slot,math.min(count,x.count)) or 0
end
local function withdraw(k,q,src)
 local r=stock[k]
 local left=q
 if r then
  for _,p in ipairs(r.loc) do
   left=left-move(p[1],p[2],k,c.output,left)
   if left==0 then break end
  end
 end
 note(src..(left>0 and " PARTIAL " or " OUT ")..(q-left).."/"..q.." "..k)
 return q-left
end
local function deposit()
 local list=call(c.input,"list") or {}
 local changed=false
 for slot,x in pairs(list) do
  local k,left=key(x),x.count
  local seen={}
  local function try(n)
   if left>0 and not seen[n] then
    seen[n]=true
    left=left-move(c.input,slot,k,n,left)
   end
  end
  if stock[k] then for _,p in ipairs(stock[k].loc) do try(p[1]) end end
  for _,n in ipairs(c.store or {}) do if left==0 then break end;try(n) end
  if left<x.count then note("IN +"..(x.count-left).." "..k);changed=true end
  if left>0 then status="Input pending: check space/network" end
 end
 return changed
end
local result={}
local function sync()
 local endpoint=sessionUrl or c.url
 if not endpoint or endpoint=="" then return end
 if not http then link="HTTP OFF";return end
 local data={bins=bins,version=2,devices=discover(true),settings={input=c.input or "",output=c.output or "",store=c.store or {},auto=auto,interval=c.interval or 4,revision=c.revision or 0},pc=os.getComputerID(),items={},logs=logs,missing=missing,used=used,total=total,result=result,status=status}
 for i,r in ipairs(rows) do data.items[i]={key=r.key,label=r.label,count=r.count} end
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
 elseif job.kind=="config" then
  local saved,why=apply(job.settings)
  result={id=job.id}
  if saved then
   auto=c.auto
   note("Settings saved: "..#c.store.." storage")
   scan()
  else result.error=why;status=why end
 elseif c.store and type(job.qty)=="number" and job.qty%1==0 and job.qty>=1 and job.qty<=1000000 and type(job.key)=="string" then
  result={id=job.id,moved=withdraw(job.key,job.qty,"PC")}
  scan()
 end
end
if mode=="watch" then
 local url=ask("HTTPS base URL"):gsub("/+$","")
 local token=ask("Observer key","*")
 assert(http and url:match("^https?://") and #token>=16,"Check URL/key and HTTP")
 print("Read only: all wired inventories. Ctrl+T exits")
 while true do
  c={store=discover(true)}
  scan()
  local ok,h,err,fail=pcall(http.post,{url=url.."/observe",
   body=textutils.serializeJSON({pc=os.getComputerID(),bins=bins}),
   headers={["Content-Type"]="application/json",Authorization="Bearer "..token},timeout=5,redirect=false})
  if ok and h then h.close();print("Synced "..#bins.." inventories")
  else if fail then fail.close() end;print("Sync failed: "..tostring(ok and err or h)) end
  sleep(8)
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
local function draw()
 if revision~=c.revision then selected=nil;revision=c.revision;page=1 end
 local list={}
 for _,r in ipairs(rows) do
  if (r.label.." "..r.key):lower():find(filter:lower(),1,true) then list[#list+1]=r end
 end
 local cap=h-7
 local pages=math.max(1,math.ceil(#list/cap))
 page=math.min(pages,math.max(1,page))
 line(1," LOGIGISTICS   /   "..link.."     Slots "..used.."/"..total,colors.orange,colors.black)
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
 if auto and deposit() then scan() end
 local ok,err=pcall(sync)
 if not ok then link="GUI ERR";status=tostring(err) end
end
assert(w>=45 and h>=10,"Use Advanced Computer")
line(1,"Scanning warehouse...")
refresh();draw()
local timer=os.startTimer(c.interval or 4)
while true do
 local e,a,x,y=os.pullEvent()
 if e=="timer" and a==timer then refresh();timer=os.startTimer(c.interval or 4)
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
    if c.input then
     auto=not auto;c.auto=auto;c.revision=(c.revision or 0)+1;save(cfg,c)
    else status="No input. Run logi setup to add one." end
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
