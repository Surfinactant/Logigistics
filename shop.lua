-- Logigistics 3.0 public terminal. No HTTP or file access needed after installation.
-- UI 3.3, retains the 3.0 installer marker.
local id=os.getComputerID()
local mobile=pocket~=nil
local ko=true
local wired,radio={},{}
local opened={}
local function open(name,ch)
 local ok,active=pcall(peripheral.call,name,"isOpen",ch)
 if ok and not active and pcall(peripheral.call,name,"open",ch) then
  opened[#opened+1]={name,ch}
 end
end
local function discover()
 wired,radio={},{}
 for _,n in ipairs(peripheral.getNames()) do
  if peripheral.hasType(n,"modem") then
   local _,air=pcall(peripheral.call,n,"isWireless")
   local t=air and radio or wired
   t[#t+1]=n
   open(n,47201)
   if air then open(n,mobile and 47203 or 47202) end
  end
 end
end
local function tx(t,ch,msg)
 for _,n in ipairs(t) do pcall(peripheral.call,n,"transmit",ch,47201,msg) end
end
local function now()return os.epoch("utc") end
local serial=0
local function nonce()
 serial=serial+1
 return id.."-"..now().."-"..serial.."-"..math.random(1,999999)
end
local words={
 ["Collect"]="oKAAOw0/s6wzQBwz//9/AAAACAAsDAA8Dw//DAA8VVF8AAAA",
 ["Cart"]="AACAXDzADvzADHzAVBTVAAAAAAKAzN/Azs/AzM/AVEfVAAAA",
 ["Order"]="CIKADOPA7BvqTLPADMPAAAAAAADAXPT1DPryDPDwVFDQAAAA",
 ["Confirm"]="IKIA+1OD97NDEEFDVfVVAEAAgqAAcQz/k6BwAFAw///wAAAA",
 ["Place"]="gCKActPKscfVQFDA////AAAAgAgC4qeA1VpAQAQA////AAAA",
 ["Nearest"]="AwAADwQ1DwAwDwAwV1AwAAAAgAgC6qWA0VtAQwQA////AAAA",
 ["Back"]="oKKAcNvKMMfVEEHA////AAAAAAAoDfN8DPs+DPM8VFM8AAAA",
 ["Add"]="AgIA84MA+Hsq8tMAUwMAAAAAIAgC8AeA8eBAAAAAV1VVAQAA",
 ["Save"]="AIKAAOPA6BvqQLPAAMPAAAAAIgCAsegvcl8wET1w//TfAAAA",
}
local w,h=term.getSize()
local mono=not term.isColor()
local lines,old,buttons={}, {},{}
local function shade(c)
 if not mono then return c end
 return (c=="f" or c=="7" or c=="b" or c=="c") and "f" or "0"
end
local function put(x,y,s,fg,bg)
 if y<1 or y>h or x>w or x<1 then return end
 s=s:sub(1,w+1-x)
 local row=lines[y]
 fg,bg=shade(fg or "0"),shade(bg or "f")
 if fg==bg then fg=bg=="0" and "f" or "0" end
 local seg={s,fg:rep(#s),bg:rep(#s)}
 for i=1,3 do row[i]=row[i]:sub(1,x-1)..seg[i]..row[i]:sub(x+#s) end
end
local function rect(x,y,a,b,color)
 for j=y,y+b-1 do put(x,j,(" "):rep(a),"0",color) end
end
local function start()
 buttons={}
 for i=1,h do lines[i]={(" "):rep(w),("0"):rep(w),("f"):rep(w)} end
end
local function flush()
 for i,r in ipairs(lines) do
  if not old[i] or r[1]~=old[i][1] or r[2]~=old[i][2] or r[3]~=old[i][3] then
   term.setCursorPos(1,i);term.blit(r[1],r[2],r[3]);old[i]=r
  end
 end
end
local function center(x,y,width,s,fg,bg)
 s=s:sub(1,width)
 put(x+math.floor((width-#s)/2),y,s,fg,bg)
end
local function touch(x,y,a,b,f)
 buttons[#buttons+1]={x=x,y=y,r=x+a-1,b=y+b-1,fn=f}
end
local function mask(x,y,bits,fg,bg)
 if fg==bg then put(x,y," ","0",bg);return end
 if bits>31 then bits=63-bits;fg,bg=bg,fg end
 put(x,y,string.char(128+bits),fg,bg)
end
local alphabet="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local lookup={}
for i=1,#alphabet do lookup[alphabet:sub(i,i)]=i-1 end
local function text(x,y,width,s,fg,bg)
 local str=ko and words[s]
 if not str or #str/4>width then center(x,y+1,width,s,fg,bg);return end
 x=x+math.floor((width-#str/4)/2)
 for i=1,#str do mask(x+math.floor((i-1)/4),y+(i-1)%4,lookup[str:sub(i,i)],fg,bg) end
end
local function button(x,y,a,b,s,f,bg,fg)
 bg=bg or "7";fg=fg or "0"
 rect(x,y,a,b,bg)
 if b>=4 then text(x,y,a,s,fg,bg) else center(x,y+math.floor((b-1)/2),a,s,fg,bg) end
 touch(x,y,a,b,f)
end
local view,query,page,total,items,places="shop","",1,0,{},{}
local chosen,home,manual,version,hub,focus,qty
local cart,receipt,notice={},{},"Connecting..."
local pending,searchId,searchAt,timeout,beacons,refresh=nil,nil,0,0,{},0
local function columns()return w>=48 and 2 or 1 end
local function capacity()
 return (h-7)*columns()
end
local function member(d,n)
 if not n then return false end
 if d.pc==n then return true end
 for _,pc in ipairs(d.pcs or {}) do if pc==n then return true end end
 return false
end
local function badge(role)
 local best,range
 for n,b in pairs(beacons) do
  local valid=not role
  if role then for _,d in ipairs(places) do if member(d,n) and d[role] then valid=true;break end end end
  if valid and now()-b.when<12000 and (not range or b.dist<range) then best,range=n,b.dist end
 end
 return best,range
end
local function destination()
 if not mobile and home then chosen=home;return end
 if manual or #cart>0 or pending or view~="shop" then return end
 local n=badge("ok")
 local first,count=nil,0
 for _,d in ipairs(places) do
  if d.ok then
   first=first or d.name;count=count+1
   if member(d,n) then chosen=d.name;return end
  end
 end
 chosen=not mobile and count==1 and first or nil
end
local function send(m)
 if mobile then
  local relay=badge()
  if relay then m.hop=relay;tx(radio,47202,m) else tx(radio,47200,m) end
 elseif #wired>0 then tx(wired,47200,m)
 else tx(radio,47200,m) end
end
local function request()
 if pending then return end
 local cap=math.min(capacity(),48)
 searchId=nonce()
 send({v="LG3",pc=id,id=searchId,op="list",offset=(page-1)*cap,limit=cap,q=query})
 searchAt=now();refresh=searchAt+5500
end
local function newPage(n)
 page=math.max(1,n);items={};request()
end
local function index(key)
 for i,x in ipairs(cart) do if x.key==key then return i end end
end
local function add()
 local n=tonumber(qty)
 if not n or n<1 or n>4096 then notice="1 - 4096";return end
 local i=index(focus.key)
 if not i and #cart>=16 then notice="Max 16 items";return end
 cart[i or #cart+1]={key=focus.key,label=focus.label,qty=n,count=focus.count}
 view="shop";notice="";focus=nil
end
local function order(op)
 if not version then notice="Offline";view="cart";request();return end
 if pending or not chosen or (op=="order" and #cart==0) then return end
 local m={v="LG3",op=op,hub=hub,version=version,id=nonce(),pc=id,dest=chosen,lines={}}
 for i,r in ipairs(cart) do m.lines[i]={key=r.key,qty=r.qty} end
 pending=m;timeout=now()+25000;searchId=nil;notice="Sending...";send(m)
end
local subpage=1
local function received(m)
 if type(m)~="table" or m.v~="LG3" or m.pc~=id then return false end
 if pending and m.id==pending.id and m.hub==hub then
  subpage=1
  local op=pending.op
  pending=nil
  if m.error then notice=tostring(m.error);view="cart"
  elseif type(m.done)=="table" and type(m.moved)=="number" and type(m.requested)=="number" then
   receipt={}
   for _,x in ipairs(m.done) do
    local i=index(x.key)
    if i then
     local a=cart[i]
     receipt[#receipt+1]={label=a.label,moved=x.moved,qty=a.qty}
     a.qty=math.max(0,a.qty-x.moved)
     if a.qty==0 then table.remove(cart,i) end
    end
   end
   notice=(op=="collect" and "IN " or "OUT ")..m.moved.."/"..m.requested
   view="result"
  else notice="Check chest";view="cart" end
  request()
  return true
 end
 if searchId and m.id==searchId and type(m.version)=="string" and type(m.hub)=="number" and type(m.items)=="table" and type(m.places)=="table" and type(m.total)=="number" then
  if #m.items>48 or #m.places>64 or (hub and hub~=m.hub and (#cart>0 or version)) then return false end
  for _,r in ipairs(m.items) do
   if type(r)~="table" or type(r.key)~="string" or type(r.label)~="string" or type(r.count)~="number" then return false end
  end
  for _,r in ipairs(m.places) do if type(r)~="table" or type(r.name)~="string" or type(r.pc)~="number" then return false end end
  searchId=nil
  hub=m.hub;version=m.version;places=m.places;home=nil
  local known=false
  for _,d in ipairs(places) do
   if member(d,id) then home=d.name end
   if d.name==chosen then known=true end
  end
  if not known then chosen=nil;manual=false end
  destination()
  items=m.items;total=m.total
  if #items==0 and page>1 then newPage(1) end
  if notice=="Connecting..." or notice=="Offline" or notice=="No modem" then notice="" end
  return true
 end
 return false
end
local function net(side,ch,m,dist)
 if type(m)~="table" or m.v~="LG3" then return false end
 if mobile and ch==47203 and m.op=="beacon" and type(m.pc)=="number" and type(dist)=="number" then
  beacons[m.pc]={dist=dist,when=now()}
  destination()
  if not version and badge()==m.pc then request() end
  return true
 elseif not mobile and ch==47202 and home and #wired>0 then
  if m.op=="ping" then tx(radio,47203,{v="LG3",op="beacon",pc=id})
  elseif m.hop==id and (m.op=="list" or m.op=="collect" or m.op=="order") then tx(wired,47200,m) end
 elseif ch==47201 then
  if not mobile and home and m.hop==id and m.pc~=id then
   for _,n in ipairs(wired) do if n==side then tx(radio,47201,m);break end end
  end
  return received(m)
 end
 return false
end
local function openView(name) view=name;subpage=1 end
local function pickDest()
 if not mobile and home then notice="Fixed: "..home;return end
 openView("places")
end
local function trim(s,n)
 if #s<=n then return s end
 return s:sub(1,n-1).."~"
end
local scrolling=false
local scrollStart=now()
local function count(n)
 local s=tostring(n):reverse():gsub("(%d%d%d)","%1,"):reverse():gsub("^,","")
 return s
end
local function marquee(s,width)
 if #s<=width then return s end
 scrolling=true
 local t=math.floor((now()-scrollStart)/320)%(#s-width+10)
 local offset=math.max(0,math.min(t-5,#s-width))
 return s:sub(offset+1,offset+width)
end
local function title(r)
 return (r.key:find("#",1,true) and "@"..r.key:sub(-5).." " or "")..r.label
end
local function split(a,b,fn1,fn2)
 local f=math.floor(w/2)
 button(1,h-3,f,4,a,fn1,"7")
 button(f+1,h-3,w-f,4,b,fn2,"1","f")
end
local function pager(n,last,change,centerText)
 button(1,h-4,4,1,"<",function() if n>1 then change(n-1) end end)
 button(w-3,h-4,4,1,">",function() if n<last then change(n+1) end end)
 center(5,h-4,w-8,centerText or (n.."/"..last),"4","f")
end
local function shop()
 openView("shop");destination();request()
end
local function detail(r)
 focus=r;qty=tostring(index(r.key) and cart[index(r.key)].qty or 1)
 notice="";openView("item")
end
local cursor
local function paint()
 scrolling=false
 start()
 button(1,1,w-10,1,trim(chosen or (mobile and "Pick location" or "PC #"..id),w-10),pickDest,"1","f")
 button(w-9,1,4,1,ko and "EN" or "KO",function()ko=not ko end)
 button(w-5,1,3,1,"R",function()request() end,"b")
 button(w-2,1,3,1,"X",function()view="quit" end,"e")
 if pending then
  center(1,math.floor(h/2),w,"Sending to "..chosen,"4")
  center(1,math.floor(h/2)+2,w,"Please wait...")
  buttons={};flush();return
 end
 if view=="shop" then
  button(1,2,w-4,1,query=="" and "Type to search" or trim(query.."_",w-4),function()query="";newPage(1)end,"7")
  button(w-3,2,4,1,"CLR",function()query="";newPage(1)end,"b")
  local cols=columns()
  local span=math.floor((w-cols+1)/cols)
  for i,r in ipairs(items) do
   local col=(i-1)%cols
   local x=1+col*(span+1)
   local y=3+math.floor((i-1)/cols)
   local inCart=index(r.key)
   local bg=inCart and "b" or (y%2==1 and "7" or "f")
   local amount=count(r.count)
   local mark=inCart and ("+"..cart[inCart].qty.." ") or ""
   local free=span-#amount-#mark
   local name=marquee((r.key:find("#",1,true) and "* " or "")..r.label,math.max(1,free-2))
   local dots=(" ."):rep(span):sub(1,math.max(0,free-#name-1)).." "
   rect(x,y,span,1,bg)
   put(x,y,mark,"5",bg)
   put(x+#mark,y,name,"0",bg)
   put(x+#mark+#name,y,dots,"8",bg)
   put(x+span-#amount,y,amount,"4",bg)
   touch(x,y,span,1,function()detail(r)end)
  end
  if #items==0 then center(1,math.floor(h/2),w,notice~="" and notice or (searchId and "..." or "No items"),"8") end
  local last=math.max(1,math.ceil(total/math.min(48,capacity())))
  pager(page,last,newPage,notice~="" and notice or (page.."/"..last.."  +"..#cart))
  split("Collect","Cart",function()
   if mobile and not manual then
    local near=badge("receive")
    if near and #cart>0 then near=nil end
    for _,d in ipairs(places) do if member(d,near) then chosen=d.name;break end end
   end
   if chosen then openView("collect") else pickDest() end
  end,function()openView("cart")end)
 elseif view=="item" then
  center(1,3,w,marquee(focus.label,w),"4")
  center(1,4,w,trim(focus.key,w),"8")
  local hash=focus.key:match("#(.+)")
  if hash then center(1,6,w,"NBT "..hash:sub(1,12),"8") end
  if index(focus.key) then center(1,7,w,"Cart  "..cart[index(focus.key)].qty,"4") end
  center(1,9,w,notice~="" and notice or ("Stock  "..focus.count),"5")
  local y=h-6
  button(1,y,5,1,"-",function()qty=tostring(math.max(1,(tonumber(qty) or 1)-1))end)
  button(6,y,w-10,1,"Qty "..qty.."_",function()qty="" end,"b")
  button(w-4,y,5,1,"+",function()qty=tostring(math.min(4096,(tonumber(qty) or 0)+1))end)
  for i,n in ipairs({1,16,32,64,"All"}) do
   local x=math.floor((i-1)*w/5)+1
   button(x,y+1,math.floor(i*w/5)-x+1,2,tostring(n),function()qty=tostring(n=="All" and math.min(4096,focus.count) or n) end,i%2==0 and "7" or "b")
  end
  split("Back",index(focus.key) and "Save" or "Add",shop,add)
 elseif view=="collect" then
  text(1,4,w,"Collect","4","f")
  center(1,9,w,chosen or "-")
  center(1,11,w,"IN > DC")
  split("Back","Confirm",shop,function()order("collect")end)
 else
  local dest=view=="places"
  local result=view=="result"
  local list=dest and places or result and receipt or cart
  local cap=h-8
  local pages=math.max(1,math.ceil(#list/cap))
  subpage=math.min(subpage,pages)
  center(1,2,w,dest and "Pickup point" or result and notice or ("Cart  "..#cart.." / 16"),"4")
  for i=1,cap do
   local idx=(subpage-1)*cap+i
   local r=list[idx]
   if not r then break end
   local desc
   if dest then
    local b
    for pc,v in pairs(beacons) do
     if member(r,pc) and now()-v.when<12000 and (not b or v.dist<b.dist) then b=v end
    end
    local distance=b and now()-b.when<12000 and math.ceil(b.dist).."m" or ""
    desc=(chosen==r.name and "> " or "  ")..r.name.." "..(r.ok and distance or r.receive and "IN" or "OFF")
   elseif result then desc=trim(r.label,w-12).." "..r.moved.."/"..r.qty
   else desc=marquee(title(r),w-10).." x"..r.qty end
   local y=i+2
   button(1,y,w,1,desc,function()
    if dest then chosen=r.name;manual=true;shop()
    elseif not result then detail({key=r.key,label=r.label,count=(function()for _,it in ipairs(items) do if it.key==r.key then return it.count end end return r.count end)()}) end
   end,i%2==1 and "7" or "f")
   if not dest and not result then
    put(w-2,y," x ","0","e")
    table.insert(buttons,1,{x=w-2,y=y,r=w,b=y,fn=function()table.remove(cart,idx)end})
   end
  end
  if #list==0 then center(1,6,w,result and notice or "Empty","8") end
  pager(subpage,pages,function(n)subpage=n end,view=="cart" and notice~="" and notice or nil)
  if dest then split("Back","Nearest",shop,function()manual=false;chosen=nil;local n=badge("ok");for _,d in ipairs(places) do if member(d,n) and d.ok then chosen=d.name end end;shop()end)
  elseif result then split("Back","Cart",function()notice="";shop()end,function()notice="";openView("cart") end)
  else split("Back",chosen and "Order" or "Place",shop,function()if chosen then order("order") else pickDest() end end) end
 end
 if cursor and #buttons>0 then
  cursor=1+(cursor-1)%#buttons
  local b=buttons[cursor]
  put(b.x,b.y,">","f","4")
 end
 flush()
end
local function run()
 assert(w>=24 and h>=16,"Minimum 24x16")
 discover()
 if mobile then tx(radio,47202,{v="LG3",op="ping"}) end
 request();paint()
 local timer=os.startTimer(.32)
 local nextPing=now()+4000
 local debounce
 while view~="quit" do
  local ev,a,b,x,m,dist=os.pullEvent()
  local dirty=true
  if ev=="modem_message" then local ok,v=pcall(net,a,b,m,dist);dirty=ok and v
  elseif ev=="peripheral" or ev=="peripheral_detach" then discover();request()
  elseif ev=="timer" and a==timer then
   dirty=scrolling and not pending
   local t=now()
   if mobile and t>=nextPing then
    for n,v in pairs(beacons) do if t-v.when>12000 then beacons[n]=nil end end
    tx(radio,47202,{v="LG3",op="ping"});nextPing=t+4000
   end
   if pending and t>timeout then
    notice="Check chest!";pending=nil;view="result";receipt={};version=nil;dirty=true;request()
   elseif debounce and t>=debounce then debounce=nil;request()
   elseif t>=refresh then
    if searchId and t-searchAt>5000 then
     notice=(#wired+#radio==0) and "No modem" or "Offline"
     version=nil;dirty=true
    end
    request()
   end
   timer=os.startTimer(.32)
  elseif pending then dirty=false
  elseif ev=="term_resize" then
   w,h=term.getSize();old={};newPage(1)
  elseif ev=="mouse_click" and a==1 then
   cursor=nil
   for _,v in ipairs(buttons) do if b>=v.x and b<=v.r and x>=v.y and x<=v.b then v.fn();break end end
  elseif ev=="mouse_scroll" and view=="shop" then newPage(math.min(math.ceil(total/math.min(48,capacity())),page+a))
  elseif ev=="key" and a==keys.f10 then break
  elseif ev=="key" and (a==keys.tab or a==keys.right or a==keys.down) then cursor=(cursor or 0)+1
  elseif ev=="key" and (a==keys.left or a==keys.up) then cursor=(cursor or 1)-1
  elseif ev=="key" and a==keys.enter and cursor and buttons[cursor] then
   local f=buttons[cursor].fn;cursor=nil;f()
  elseif ev=="key" and a==keys.enter and view=="item" then add()
  elseif (ev=="char" or ev=="paste" or (ev=="key" and a==keys.backspace)) then
   if view=="shop" then
    query=ev=="key" and query:sub(1,-2) or (query..a):sub(1,48)
    page=1;items={};searchId=nil;notice="";debounce=now()+120
   elseif view=="item" then qty=ev=="key" and qty:sub(1,-2) or (qty..a:gsub("%D","")):sub(1,4) end
  else dirty=false end
  if ev=="mouse_click" or ev=="mouse_scroll" or ev=="char" or ev=="paste" or ev=="key" then scrollStart=now() end
  if dirty and view~="quit" then paint() end
 end
end
local ok,err=pcall(run)
for _,p in ipairs(opened) do pcall(peripheral.call,p[1],"close",p[2]) end
term.setBackgroundColor(colors.black);term.setTextColor(colors.white);term.clear();term.setCursorPos(1,1)
if not ok then error(err,0) end
