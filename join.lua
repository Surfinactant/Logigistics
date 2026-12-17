-- Install the public Logigistics terminal on a fresh computer.
local path="/startup.lua"
local marker="-- Logigistics 3.0 public terminal."
local function ours(p)
 if not fs.exists(p) or fs.isDir(p) then return false end
 local f=fs.open(p,"r")
 if not f then return false end
 local s=f.readLine();f.close()
 return s and s:sub(1,#marker)==marker
end
if fs.exists("/startup") or (fs.exists(path) and not ours(path)) then path="/logi-shop.lua" end
local url="https://raw.githubusercontent.com/Surfinactant/Logigistics/main/shop.lua"
local h,err=http.get(url)
assert(h,err)
local src=h.readAll()
h.close()
assert(src and src:sub(1,#marker)==marker,"Invalid shop download")
local main,why=load(src,"@shop.lua","t",_ENV)
assert(main,why)
if not fs.exists(path) or ours(path) then
 local temp=path..".install"
 if not fs.exists(temp) and not fs.isReadOnly(path) then
  local ok=pcall(function()
   local f=assert(fs.open(temp,"w"))
   f.write(src);f.close()
   local check=assert(fs.open(temp,"r"))
   local data=check.readAll();check.close()
   assert(data==src)
   if ours(path) then fs.delete(path) end
   fs.move(temp,path)
  end)
  if not ok then print("Could not save. Running once.") end
 end
end
main()
if path=="/logi-shop.lua" and ours(path) then print("Start again: /logi-shop") end
