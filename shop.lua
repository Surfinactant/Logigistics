-- Logigistics 3.0 public terminal. No HTTP or file access needed after installation.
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
 ["iron_ingot"]="IgCAueM/ctMzETMz//8zAAAAIAgC8g6D8gwBUVxA////AAAA",
 ["gold_ingot"]="AoAAD881D88wD88wV9UVAAAAIAgC8g6D8gwBUVxA////AAAA",
 ["copper_ingot"]="AgCADwDADwrqDwDAV1DAAAAAIoqAM8wAs+wAAAQA////AAAACIKADOPA7BvqTLPADMPAAAAAIAgC8g6D8gwBUVxA////AAAA",
 ["netherite_ingot"]="oqqAAIwAqu6KqqqqAAAAoqqAMAwAEowAq+qqAAAAIoqAM8wAUFwA/99fAQAAgqqAcAwAQVVAqqqqAAAAqqKsXPP8DPP8DFN8AAAECIKADGPAXCfVDMPAAAAAoAgC8Q1D0+wAqq6qAAAA",
 ["coal"]="AgCAoewAUlwAwTxA//3/AAAAoqCAMPT9MNDwAABwVdVwAEAA",
 ["charcoal"]="AACAXDzADvzADHzAVBTVAAAAoqCAMPT9MNDwAABwVdVwAEAA",
 ["diamond"]="oqqAMAwAEAwA999/AQAAgqqAcAwAQVVAqqqqAAAAg+rAsAwBQVFA999fAQAAqCjqHPD1DfDw/HDwAABAqqCsXVD8DAD8DAD8AAAE",
 ["emerald"]="g+qAcAwAQ9VA+++PqqqqAAAAoqqA8AwAU9VA+++PqqqqAAAAKqAAPzM3/zMzAQMz1XVRABAAAAAoXVD8DAD8DAD8BAB8AAAA",
 ["redstone"]="IoqAs8wAUdwA///PqqqqAAAAAAAoXVD8DAD8DAD8BAB8AAAAAACoA4B8qHA8AtA8AQD8AAAAAAKA3tf1z8Pwz8PwRUPQAAAA",
 ["lapis_lazuli"]="ogCA+egv818wEb9w//TfAAAAAoAAD881D88wD88wV9UVAAAAAgCAoewAUlwAwTxA//3/AAAA",
 ["quartz"]="AgCAoewAUlwAwTxA//3/AAAAoqAAOwyvs6cww8s4//THAAAA",
 ["amethyst_shard"]="oA4A8/HAUA0A999fAQAAAIKAgHPA1CfVANPAAAAAIgCA8fwlMS8wqrSeAAAACACsL6B8XtU9DQD8AAAEIgDAMa8AUB8A//3/ABAA",
 ["raw_iron"]="IgCAueM/ctMzETMz//8zAAAAgiCAet71t+XwQRNw///wAAAAAgCAoewAUlwAwTxA//3/AAAA",
 ["raw_gold"]="AoAAD881D88wD88wV9UVAAAAgiCAet71t+XwQRNw///wAAAAAgCAoewAUlwAwTxA//3/AAAA",
 ["raw_copper"]="AgCADwDADwrqDwDAV1DAAAAAIoqAM8wAs+wAAAQA////AAAAgiCAet71t+XwQRNw///wAAAAAgCAoewAUlwAwTxA//3/AAAA",
 ["iron_ore"]="IgCAueM/ctMzETMz//8zAAAAIACAM6ztsq7wURx4VfVFABAAAgCAoewAUlwAwTxA//3/AAAA",
 ["gold_ore"]="AoAAD881D88wD88wV9UVAAAAIACAM6ztsq7wURx4VfVFABAAAgCAoewAUlwAwTxA//3/AAAA",
 ["apple"]="AAoAoqHAAUtAAAQAV1VVAQAAIAgCMg6BsqyAQVwAV1VVAQAA",
 ["golden_apple"]="IKIA+1un96/xEEzzVfFFAEAAAoAAD881D88wD88wV9UVAAAAAAoAoqHAAUtAAAQAV1VVAQAAIAgCMg6BsqyAQVwAV1VVAQAA",
 ["carrot"]="oqAAMwwtMwcwAQ84VXRFABAAAwAADwQ1DwAwDwAwV1AwAAAA",
 ["potato"]="IACAM451sH8wAA8wVXVVABAAoAgC8qXA8UtAEAQAV1VVAQAA",
 ["bread"]="oqCAo7xt036w091wVfTXABAA",
 ["wheat"]="oqAAM0M/s6MzAAMz//9xAAAA",
 ["wheat_seeds"]="oqAAM0M/s6MzAAMz//9xAAAAAA4AUVvAoqeAAA1A////AAAAgqAAcwD4s6pHAFQNVfF0ABAA",
 ["sugar_cane"]="AAoAoqHAAUtAAAQAV1VVAQAAoqCAMTztMzzwAQwwVXRFABAAAIKAAOPA6BvqQLPAAMPAAAAAAIKAAOPA6BvqQLPAAMPAAAAA",
 ["sugar"]="AgAAoWM/UtMzwQMz//9zAAAAoqCAMTztMzzwAQwwVXRFABAA",
 ["egg"]="oqAAM8M3M8MzAEMz1XVRABAAIgCAM4N3sHPzAAPz9dVRAEAA",
 ["milk_bucket"]="oCOAHtPADceV1HPAAAAAoCOAHt9/Dcsq1HfVAAEAovACMwx1UV8w9/TXQEAAqiDKHj71D33wDjTfAAAAgqqAcAwAQVVAqqqqAAAA",
 ["water_bucket"]="AgAAXzM3DzOzDzMzVxUxAAAAgqAAMwyts68wAB0419RFQAAAAgCAXTztD7/wDT34BhTFAAAAgqKAcA0C0q6AAUBA////AAAA",
 ["lava_bucket"]="oADKH/z1Dv3w9VTfAABAovAAMwz1UV8w//3/ABAAovACMwx1UV8w9/TXQEAAqiDKHj71D33wDjTfAAAAgqqAcAwAQVVAqqqqAAAA",
 ["bucket"]="gqAAMwyts68wAB0419RFQAAAAgCAXTztD7/wDT34BhTFAAAAgqKAcA0C0q6AAUBA////AAAA",
 ["stone"]="AwAAXzM3D7MzDzMzBxUxAAAA",
 ["cobblestone"]="CACoDwB8vXo+H1A8DQD8AAAAgqAAMwyAs64AAB8A19VVQAAAAwAAXzM3D7MzDzMzBxUxAAAA",
 ["sand"]="AAAoXVD8DAr+DAD8VVB8AAAAIoqAs8wAUVwAV9VFq+qqAAAA",
 ["gravel"]="oAgC8qXA8UtAEAQAV1VVAQAAKgAAPYP3vFPzAAPz1XVRABAA",
 ["clay"]="IgCAsew/cl0wET5w//3/AAAAAAAoXfP8DPv+DPP8BFF8AAAA",
 ["dirt"]="IACIsv/3+w3x86/AMFXVAAAA",
 ["glass"]="gAKAeNtqD8MALcsqUFPAAAAAIoqAM8wAs+wAAAQA////AAAA",
 ["obsidian"]="IAIAsnMD+zPD87NDMFMVAAAAAKAoeVr+HAP8PAv+UfA8AAAAAgCAoewAUlwAwTxA//3/AAAA",
 ["sandstone"]="AAoAoqHAAUtAAAQAV1VVAQAAgqAAcwy1s65wAF8wVXVVABAA",
 ["brick"]="oqCAQzzAo7zAw8wA//3/AAAAAwAAXzM3D7MzDzMzBxUxAAAA",
 ["oak_log"]="ogDA+fw1UQxw//X/ABAAoqqAAAwAAAwA999fAQAAqKOAXNPADMfV/PPAAAAAoiDKO97103Jwqq+wAAAAqCjAHLzADXzA/Dz/AABA",
 ["oak_planks"]="ogDA+fw1UQxw//X/ABAAoqqAAAwAAAwA999fAQAAqKOAXNPADMfV/PPAAAAAoqDAcVT1UVDw///wAEAAoA4A8/HAUA0A999fAQAA",
 ["spruce_log"]="oAgC8gWAUVAA99/fAQAAqCjqHPD1DPXw/HDwAABAoqqAAMwAUVVAqqqqAAAAoiDKO97103Jwqq+wAAAAqCjAHLzADXzA/Dz/AABA",
 ["birch_log"]="oA4A8/HAUA0A999fAQAAIgDA8fwAEQxA//T/ABAAoqqAAAwAAAwA999fAQAAqKOAXNPADMfV/PPAAAAAoiDKO97103Jwqq+wAAAAqCjAHLzADXzA/Dz/AABA",
 ["stick"]="oqAAMwwAs6wAAA8AVXVVABAAoqqA8AwAUAwAV9VFq6qqAAAAIAgC8AeAs6BAAAAA////AAAA",
 ["torch"]="IKIA+xP4cduO//fNqvq0AAAAAwAAdzM3MzOzMzMzVxURAAAA",
 ["paper"]="CCCADnzl/5/wXz34DHTFAAAAgqKAcA0C0q6AAUBA////AAAA",
 ["book"]="ogCA+ewAU0yA9/zAqvy/AAAA",
 ["rail"]="IoqAs8wAUdwA///PqqqqAAAAoKAAO0M/saMzQBMz//8xAAAA",
 ["chest"]="AgCAoewtAl8wAQ04VXRFABAAoAgC8qXA8UtAEAQAV1VVAQAA",
 ["barrel"]="AADA3Nj1zszwzMzwREDFAAAA",
 ["hopper"]="gAAww4tw+Mw+0s40wQFwAAAQoAwA8V1A8//AEoQA////AAAA",
 ["crafting_table"]="oAoA8+HAcI1A///PqqqqAAAAIgCAsewAM1yAEAxAVXVVABAAoqqA8AwAUAwAV9VFq6qqAAAA",
 ["furnace"]="oogDuXrDdr3DUQwBV1VVAQAAAAAoDfN8DPs+DPM8VFM8AAAA",
 ["ender_pearl"]="gvAAcAzvUfBwuvvwqqqwAAAAoqqAcAwAMIwAA8QA////AAAAIACAs6x/c1CwEABw///wAAAACIKADOPA7BvqTLPADMPAAAAA",
 ["blaze_rod"]="qyIqdzM3MzMz/z8xAQAAIoqA8+wAqu6KqqqqAAAAgqqAcAwAQVVAqqqqAAAACAKsD4B8XtA8DQL8AAAEoqAAMwwAUV4A//3/ABAAoqqA8AwAqq6Kq6qqAAAA",
 ["slime_ball"]="AyAAgzM3ewMzwyMzAzURAAAAIoqAM8wAsewAAAQAV1VVAQAAgqAAMwy/s64wAF8w//3/AAAAAgAAdzM3M7MzMzMzVxURAAAA",
 ["gunpowder"]="oogDuXrDdr3DUQwBV1VVAQAAgqAAMwyAs64AAB8A19VVQAAA",
 ["bone"]="oqqAo+6A091Aw+eAqvv/AAAA",
 ["string"]="AgAAqWM/UtMzAQMz//9xAAAA",
 ["leather"]="IAgC8AeA8eBAAAAAV1VVAQAACoCAD3zA/x7ATzzAD1TVAAAA",
 ["feather"]="IACAMwB4sXoHAAUJ//P0AAAAoqAAMzM/NzMzATMz//9zAAAA",
 ["arrow"]="oogDuXrDdr3DUQwBV1VVAQAAAgAAqGM3QtMzAQMz1XVRABAA",
 ["bow"]="IKCA+t339ezzEBxzVXVRABAA",
 ["shield"]="oqCAQzzt475wAA04VXRFABAAoq6A8V1AUV1A9//Pq+qqAAAA",
 ["iron_sword"]="IgCAueM/ctMzETMz//8zAAAAIACAM45/sH8wAD8w//3/AAAA",
 ["iron_pickaxe"]="IgCAueM/ctMzETMz//8zAAAAAgCADwwAD/wADwwAVxSVAAAAIADAM0jv8zxw//3wqvSfAAAAgqKAcA0C0q6AAUBA////AAAA",
 ["diamond_pickaxe"]="oqqAMAwAEAwA999/AQAAgqqAcAwAQVVAqqqqAAAAg+rAsAwBQVFA999fAQAACwgADywAD1wA/zy/AAAAIgDAM2z1+76wqvSeAAAAgqqAcAwAQVVAqqqqAAAA",
 ["iron_block"]="IgCAueM/ctMzETMz//8zAAAAAwAAdzM3MzMzMzMzVxURAAAAAAKAzN/Azs/AzM/AVEfVAAAA",
 ["gold_block"]="AoAAD881D88wD88wV9UVAAAAAwAAdzM3MzMzMzMzVxURAAAAAAKAzN/Azs/AzM/AVEfVAAAA",
 ["diamond_block"]="oqqAMAwAEAwA999/AQAAgqqAcAwAQVVAqqqqAAAAg+rAsAwBQVFA999fAQAAqyIqdzM3MzMz/z8xAQAACKqAzN/Azc/A/MfvAAAA",
 ["redstone_block"]="IoqA8+wAqu6KqqqqAAAAqqCsXVD8DAD8DAD8AAAEAAC8A6B8VrA8AQD8AAAAqKOq3tP1z8PwTUPwAAAAqyIqdzM3MzMz/z8xAQAACKqAzN/Azc/A/MfvAAAA",
 ["iron_nugget"]="IgCAueM/ctMzETMz//8zAAAACACoDwB8vXo+H1A8DQD8AAAAIACAM48AsH8AAA8AVXVVABAA",
 ["gold_nugget"]="AoAAD881D88wD88wV9UVAAAACACoDwB8vXo+H1A8DQD8AAAAIACAM48AsH8AAA8AVXVVABAA",
 ["honey_bottle"]="CMAADOP3VtPzDMPzVNVxAAAAoqCAQzjvo75ww88w//TfAAAA",
 ["cooked_beef"]="AACoA4B8qHA8AtA8AQD8AAAAoqqA80wAU4wA8//PqqqqAAAAgqKAcA0C0q6AAUBA////AAAAAAAsD8A8D8A8DcA8VVV8AAAA",
 ["beef"]="AACoA4B8qHo+AtA8AQD8AAAACAAsDAA8Dw//DAA8VVF8AAAAIAgC8AeAs6BAAAAA////AAAA",
 ["rotten_flesh"]="AoAAUtwAoa4AA2wA//3/AAAAgADAeLT1DMDwLODwUBDQAAAAAgAAqGM3QtMzAQMz1XVRABAAIgCAsew/cl0wET5w//3/AAAA",
 ["netherrack"]="oqqAAAwAAMwA8//PqqqqAAAAoqqAcAwAMIwAA8QA////AAAAIqCAMPzAUFzAVf1Aqv6/AAAA",
 ["cobbled_deepslate"]="AgCAqe4/Ut8wAQ8w//3/AAAAAIDAMMj1+HzwcNzwEMDFAAAAgqAAcwy1s65wAF8wVXVVABAA",
 ["andesite"]="gqAAcQT906BwAFAwVdVwAEAAAACAoaR9A1CwAABwVdVwAEAAgqAAcwy1s65wAF8wVXVVABAA",
 ["diorite"]="AgCAoew/Qt0wwT4w//3/AAAAAAKAzN/Azs/AzM/AVEfVAAAAgqAAcwy1s65wAF8wVXVVABAA",
 ["granite"]="oogDuXrDdr3DUQwBV1VVAQAAIACAM45tsHcwAAs4VXRFABAAgqAAcwy1s65wAF8wVXVVABAA",
 ["snowball"]="AACAVDT1ADrwADDwABDQAAAAoqCAMwjvMy7wAT0w//TfAAAAgqKAcA0C0q6AAUBA////AAAA",
 ["bone_meal"]="oqCA47D403iG89RL/+O0AAAAIAgC8AeA8eBAAAAAV1VVAQAAAAMAz3MAzzsqzzMAVQMAAAAA",
 ["white_wool"]="wgKA6c0A0s6AQABAV1VVAQAAgqAAcQT9k6BwAFAw13VwQQAAgqAAMwyts68wAB0419RFQAAAoqAAMzM/NzMzATMz//9zAAAA",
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
-- Original 12x9 storage pictograms. Each 2x3 character block uses two colours.
local sprites={
 ingot={"....aaaaaa..","...a000000a.","..a0000000ab",".a0000000abb","a0000000abbb","aaaaaaaabbb.","bbbbbbbbbb..","bbbbbbbbb...","............"},
 gem={"....aaaa....","..aa0000aa..",".a00000000a.","a000aaaa000a","baaa0000aaab",".bba0000abb.","..bba00abb..","....baab....",".....bb....."},
 lump={".....aaa....","...aa00aaa..","..a00aaaaab.",".a00aaaaaabb","aaaaaaaaabbb","baaaaaaabbbb","bbaaabbbbb..",".bbbbbbb....","............"},
 log={"..aaaaaaaa..",".a00000000a.","a00aaaaaa00a","a0000000000a","baaaaaaaaabb","baaabaaabaab","baaabaaabaab",".bbabbabbbb.","...bbbbbb..."},
 block={".....aa.....","...aaaaaa...",".aaaaaaaaaa.","aaaaaabbbbbb","aaaaaabbbbbb","aaaaaabbbbbb",".aaaaabbbbb.","...aaabbb...",".....ab....."},
 sword={".........0aa","........0aab",".......0aab.","......0aab..","..b..0aab...","...b0aab....","....bbb.....","..bb..bb....",".bb........."},
 pick={"....aaaaaa..","...a000000a.",".......abbab","......bb..ab",".....bb....b","....bb......","...bb.......","..bb........",".bb........."},
 fruit={".....b.aa...","......ba....","..aaaaaaaa..",".a00aaaaaab.","a00aaaaaaabb","aaaaaaaaabbb",".aaaaaaabbb.","..baaabbbb..","...bb..bb..."},
 dust={".....a......","..a....a....",".....aa.....","....a00a.a..","...aa0aaa...","..a00aaaab..",".a00aaaaabb.","aaaaaaaabbbb","..bbbbbbbb.."},
 paper={"...00000000.","..000000000.","..00bbbb00..","..00000000..",".00bbbb00...",".00000000...",".00bbb00....","00000000....","bbbbbbbb...."},
 plant={"....a..a....","..aaa..aaa..","...aa..aa...",".a...aa...a.",".aaa.aa.aaa.","..aaaaaabb..",".....bb.....",".....bb.....",".....bb....."},
 ball={"....aaaa....","..aa000aaa..",".a000aaaaab.","a00aaaaaaabb","aaaaaaaaabbb","aaaaaaaabbbb",".baaaaabbbb.","..bbbbbbbb..","....bbbb...."}
}
local palette={{"diamond","39"},{"emerald","5d"},{"iron","08"},{"gold","41"},{"copper","1c"},{"netherite","7f"},{"coal","7f"},{"redstone","ec"},{"lapis","b9"},{"amethyst","a2"},{"quartz","08"},{"obsidian","ab"},{"ender","93"},{"slime","5d"},{"wheat","41"},{"apple","ec"},{"carrot","1c"},{"potato","4c"},{"stone","87"},{"dirt","c1"},{"oak","1c"},{"sand","48"},{"glass","39"},{"gravel","87"},{"leaves","5d"},{"grass","5d"},{"bone","08"},{"clay","38"},{"brick","ec"},{"blaze","41"},{"wool","08"},{"string","08"},{"torch","41"}}
local function icon(x,y,k,bg)
 local name=k:match(":(.-)#") or k:match(":(.*)") or k
 local shape="block"
 for _,p in ipairs({{"ingot","ingot"},{"pickaxe","pick"},{"axe","pick"},{"sword","sword"},{"shovel","sword"},{"log","log"},{"stem","log"},{"block","block"},{"ore","block"},{"diamond","gem"},{"emerald","gem"},{"redstone","dust"},{"powder","dust"},{"dust","dust"},{"coal","lump"},{"raw_","lump"},{"apple","fruit"},{"potato","fruit"},{"carrot","fruit"},{"paper","paper"},{"book","paper"},{"sapling","plant"},{"wheat","plant"},{"seeds","plant"},{"ball","ball"},{"pearl","ball"},{"egg","ball"}}) do
  if name:find(p[1],1,true) then shape=p[2];break end
 end
 local colors="83"
 for _,p in ipairs(palette) do if name:find(p[1],1,true) then colors=p[2];break end end
 local spr=sprites[shape]
 for i=0,5 do for j=0,2 do
  local px,hasblank={},false
  for n=0,5 do
   local q=2*i+n%2+1
   local ch=spr[j*3+math.floor(n/2)+1]:sub(q,q)
   if ch=="." then hasblank=true end
   px[n]=ch
  end
  local bits,bright,dim=0,false,false
  for n=0,5 do
   local ch=px[n]
   if ch=="0" then bright=true elseif ch=="b" then dim=true end
   if (hasblank and ch~=".") or (not hasblank and ch~="b") then bits=bits+2^n end
  end
  local a,b=colors:sub(1,1),colors:sub(2,2)
  if mono then
   mask(x+i,y+j,bits,"0","f")
  elseif not hasblank and bright and not dim then
   bits=0
   for n=0,5 do if px[n]=="0" then bits=bits+2^n end end
   mask(x+i,y+j,bits,"0",a)
  else
   mask(x+i,y+j,bits,hasblank and dim and b or a,hasblank and bg or b)
  end
 end end
end

local view,query,page,total,items,places="shop","",1,0,{},{}
local chosen,home,manual,version,hub,focus,qty
local cart,receipt,notice={},{},"Connecting..."
local pending,searchId,searchAt,timeout,beacons,refresh=nil,nil,0,0,{},0
local listMode=false
local function capacity()
 return listMode and h-7 or math.floor(w/8)*math.floor((h-7)/5)
end
local function badge(role)
 local best,range
 for n,b in pairs(beacons) do
  local valid=not role
  if role then for _,d in ipairs(places) do if d.pc==n and d[role] then valid=true;break end end end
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
   if d.pc==n then chosen=d.name;return end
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
   if d.pc==id then home=d.name end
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
local function count(n)
 if n>999999 then return math.floor(n/100000)/10 .."M" end
 return tostring(n)
end
local function title(r)
 return r.label..(r.key:find("#",1,true) and " @"..r.key:sub(-5) or "")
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
 start()
 button(1,1,w-10,1,trim(chosen or (mobile and "Pick location" or "PC #"..id),w-10),pickDest,"1","f")
 button(w-9,1,4,1,ko and "EN" or "KO",function()ko=not ko end)
 button(w-5,1,3,1,listMode and "#" or "=",function()listMode=not listMode;newPage(1) end,"b")
 button(w-2,1,3,1,"X",function()view="quit" end,"e")
 if pending then
  center(1,math.floor(h/2),w,"Sending to "..chosen,"4")
  center(1,math.floor(h/2)+2,w,"Please wait...")
  buttons={};flush();return
 end
 if view=="shop" then
  button(1,2,w-4,1,query=="" and "Type to search" or trim(query.."_",w-4),function()end,"7")
  button(w-3,2,4,1,"CLR",function()query="";newPage(1)end,"b")
  local cols=math.floor(w/8)
  for i,r in ipairs(items) do
   local inCart=index(r.key)
   local bg=inCart and "b" or (i%2==1 and "7" or "f")
   if listMode then
    local y=i+2
    rect(1,y,w,1,bg)
    put(1,y,trim(title(r),w-8),"0",bg)
    put(w-#count(r.count)+1,y,count(r.count),"4",bg)
    touch(1,y,w,1,function()detail(r)end)
   else
    local col=(i-1)%cols
    local x=1+math.floor(col*w/cols)
    local width=math.floor((col+1)*w/cols)-x+1
    local y=3+math.floor((i-1)/cols)*5
    rect(x,y,width-1,5,bg)
    icon(x+math.floor((width-7)/2),y,r.key,bg)
    center(x,y+3,width-1,trim(r.label:gsub(" Ingot",""):gsub(" ",""),width-1),"0",bg)
    center(x,y+4,width-1,count(r.count),"4",bg)
    touch(x,y,width,5,function()detail(r)end)
   end
  end
  if #items==0 then center(1,math.floor(h/2),w,notice~="" and notice or (searchId and "..." or "No items"),"8") end
  local last=math.max(1,math.ceil(total/math.min(48,capacity())))
  pager(page,last,newPage,notice~="" and notice or (page.."/"..last.."  +"..#cart))
  split("Collect","Cart",function()
   if mobile and not manual then
    local near=badge("receive")
    if near and #cart>0 then near=nil end
    for _,d in ipairs(places) do if d.pc==near then chosen=d.name;break end end
   end
   if chosen then openView("collect") else pickDest() end
  end,function()openView("cart")end)
 elseif view=="item" then
  center(1,3,w,trim(title(focus),w),"4")
  center(1,4,w,trim(focus.key,w),"8")
  local base=focus.key:match(":(.-)#") or focus.key:match(":(.+)") or focus.key
  if ko and words[base] then text(1,5,w,base,"0","f") else icon(math.floor((w-6)/2)+1,5,focus.key,"f") end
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
    local b=beacons[r.pc]
    local distance=b and now()-b.when<12000 and math.ceil(b.dist).."m" or ""
    desc=(chosen==r.name and "> " or "  ")..r.name.." "..(r.ok and distance or "OFF")
   elseif result then desc=trim(r.label,w-12).." "..r.moved.."/"..r.qty
   else desc=trim(title(r),w-10).." x"..r.qty end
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
  if dest then split("Back","Nearest",shop,function()manual=false;chosen=nil;local n=badge("ok");for _,d in ipairs(places) do if d.pc==n and d.ok then chosen=d.name end end;shop()end)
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
 local timer=os.startTimer(.4)
 local nextPing=now()+4000
 local debounce
 while view~="quit" do
  local ev,a,b,x,m,dist=os.pullEvent()
  local dirty=true
  if ev=="modem_message" then local ok,v=pcall(net,a,b,m,dist);dirty=ok and v
  elseif ev=="peripheral" or ev=="peripheral_detach" then discover();request()
  elseif ev=="timer" and a==timer then
   dirty=false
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
   timer=os.startTimer(.4)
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
  if dirty and view~="quit" then paint() end
 end
end
local ok,err=pcall(run)
for _,p in ipairs(opened) do pcall(peripheral.call,p[1],"close",p[2]) end
term.setBackgroundColor(colors.black);term.setTextColor(colors.white);term.clear();term.setCursorPos(1,1)
if not ok then error(err,0) end
