-- Headless PoB2 benchmark: engine speed and how upgrade gains combine.
-- Run from the PoB2 checkout's src/ directory with the pinned LuaJIT:
--   LUA_UTF8_DIR=/path/to/luautf8 /path/to/luajit /path/to/headless_bench.lua
-- Builds a synthetic level 92 Spark Sorceress, times evaluations, and compares
-- summed single-item gains with the real combined result.
package.path = package.path .. ";../runtime/lua/?.lua;../runtime/lua/?/init.lua"
package.cpath = (os.getenv("LUA_UTF8_DIR") or ".") .. "/?.so;" .. package.cpath
arg = {}
local P=print; print=function() end
dofile("HeadlessWrapper.lua"); print=P
newBuild()
local function frame() build.buildFlag=true; runCallback("OnFrame") end
build.characterLevel=92; build.characterLevelAutoMode=false
if build.controls and build.controls.characterLevel then build.controls.characterLevel:SetText("92") end
for id,c in pairs(build.spec.tree.classes) do if c.name=="Sorceress" then build.spec:SelectClass(id) end end
frame()
-- allocate ~115 nodes, preferring spell/life/ES notables nearest first
local want={"Spell Damage","maximum Energy Shield","Lightning Damage","Critical","Cast Speed","maximum Life"}
local function good(n) if n.type~="Notable" or n.ascendancyName then return false end
 for _,l in ipairs(n.sd or {}) do for _,w in ipairs(want) do if l:find(w,1,true) then return true end end end end
local used=0
while used<110 do
 local best
 for _,n in pairs(build.spec.nodes) do if not n.alloc and n.path and #n.path>0 and good(n) and (not best or #n.path<#best.path or (#n.path==#best.path and n.id<best.id)) then best=n end end
 if not best then break end
 build.spec:AllocNode(best); used=build.spec:CountAllocNodes()
end
build.skillsTab:PasteSocketGroup("Spark 20/20  1\n"); 
build.skillsTab.socketGroupList[1].includeInFullDPS=true
frame()
local IT=build.itemsTab
local function mk(s) return new("Item"):Item(s) end
local function R(base,impl,lines) return "Rarity: RARE\nTest\n"..base.."\nItem Level: 82\nImplicits: 0\n"..table.concat(lines,"\n") end
local cur={
["Weapon 1"]=R("Withered Wand",0,{"60% increased Spell Damage","10% increased Cast Speed","+2 to Level of all Lightning Spell Skills"}),
["Weapon 2"]=R("Hallowed Focus",0,{"+40 to maximum Energy Shield","30% increased Spell Damage"}),
["Helmet"]=R("Ancestral Tiara",0,{"+60 to maximum Life","+20% to Fire Resistance"}),
["Body Armour"]=R("Vile Robe",0,{"+70 to maximum Life","+25% to Cold Resistance"}),
["Gloves"]=R("Vaal Gloves",0,{"+50 to maximum Life","Adds 1 to 20 Lightning Damage to Attacks"}),
["Boots"]=R("Sandsworn Sandals",0,{"25% increased Movement Speed","+20% to Lightning Resistance"}),
["Amulet"]=R("Stellar Amulet",0,{"+1 to Level of all Spell Skills","+40 to maximum Life"}),
["Ring 1"]=R("Sapphire Ring",0,{"+20% to Fire Resistance","+30 to maximum Life"}),
["Ring 2"]=R("Topaz Ring",0,{"+20% to Cold Resistance","+30 to maximum Mana"}),
["Belt"]=R("Heavy Belt",0,{"+50 to maximum Life","+15% to Fire Resistance"}),
}
local up={
["Weapon 1"]=R("Withered Wand",0,{"110% increased Spell Damage","25% increased Cast Speed","+4 to Level of all Lightning Spell Skills","70% increased Critical Hit Chance for Spells"}),
["Weapon 2"]=R("Hallowed Focus",0,{"+70 to maximum Energy Shield","70% increased Spell Damage","50% increased Critical Hit Chance for Spells"}),
["Gloves"]=R("Vaal Gloves",0,{"+90 to maximum Life","25% increased Critical Damage Bonus","+35% to Cold Resistance"}),
["Amulet"]=R("Stellar Amulet",0,{"+3 to Level of all Spell Skills","20% increased Cast Speed","35% increased Critical Hit Chance"}),
["Ring 1"]=R("Sapphire Ring",0,{"30% increased Lightning Damage","15% increased Cast Speed","+35% to Fire Resistance"}),
["Body Armour"]=R("Vile Robe",0,{"+150 to maximum Life","90% increased Energy Shield","+40% to Lightning Resistance"}),
}
local function equip(slot,item) IT:AddItem(item,true); IT.slots[slot]:SetSelItemId(item.id) end
local ids={}
for s,t in pairs(cur) do local ok,e=pcall(function() local i=mk(t); assert(i.baseName,"nobase "..s); equip(s,i); ids[s]=i.id end); if not ok then P("ERR",s,e) end end
frame()
local o=build.calcsTab.mainOutput
P("nodes",used,"Life",o.Life,"ES",o.EnergyShield,"FullDPS",o.FullDPS,"EHP",o.TotalEHP,"CritCh",o.CritChance)
local clock=os.clock
local t=clock(); local calc,base=build.calcsTab:GetMiscCalculator(); P("getMiscCalculator ms",(clock()-t)*1000)
local function T(label,n,f) f() ; local t=clock(); for i=1,n do f(i) end; P(label,string.format("%.1f ms",(clock()-t)*1000/n)) end
local items={}; for s,x in pairs(up) do items[s]=mk(x); assert(items[s].baseName,s) end
T("parse item",100,function() mk(up.Amulet) end)
for _,s in ipairs{"Weapon 1","Amulet","Body Armour"} do T("swap full "..s,40,function() calc({repSlotName=s,repItem=items[s]}) end) end
T("swap skipEHP Amulet",40,function() calc({repSlotName="Amulet",repItem=items.Amulet},true,nil,true) end)
for s,i in pairs(items) do IT:AddItem(i,true) end
local flip=false
T("multi equip + rebuild frame (6 slots)",20,function() flip=not flip; for s,i in pairs(items) do IT.slots[s]:SetSelItemId(flip and i.id or ids[s]) end; frame() end)
for s,i in pairs(items) do IT.slots[s]:SetSelItemId(ids[s]) end frame()
-- additivity
calc,base=build.calcsTab:GetMiscCalculator()
local bd,be=base.FullDPS,base.TotalEHP
local sd,se=0,0
local pd,pe=1,1
for s,i in pairs(items) do local r=calc({repSlotName=s,repItem=i}); local d,e=r.FullDPS/bd-1,r.TotalEHP/be-1; P(string.format("  %-12s DPS %+.1f%%  EHP %+.1f%%",s,d*100,e*100)); sd=sd+d;se=se+e;pd=pd*(1+d);pe=pe*(1+e) end
for s,i in pairs(items) do IT.slots[s]:SetSelItemId(i.id) end frame()
local a=build.calcsTab.mainOutput
P(string.format("ALL actual DPS %+.1f%% (sum %+.1f%%, product %+.1f%%) EHP %+.1f%% (sum %+.1f%%, product %+.1f%%)",(a.FullDPS/bd-1)*100,sd*100,(pd-1)*100,(a.TotalEHP/be-1)*100,se*100,(pe-1)*100))
-- consistency: single slot swap vs real equip
for s,i in pairs(items) do IT.slots[s]:SetSelItemId(ids[s]) end frame()
calc=build.calcsTab:GetMiscCalculator(); local r=calc({repSlotName="Amulet",repItem=items.Amulet}); IT.slots.Amulet:SetSelItemId(items.Amulet.id) frame()
P("swap vs equip",r.FullDPS,build.calcsTab.mainOutput.FullDPS,r.TotalEHP,build.calcsTab.mainOutput.TotalEHP)
-- determinism/save roundtrip
local xml=build:SaveDB("code"); P("xml bytes",xml and #xml)
local d0,e0=build.calcsTab.mainOutput.FullDPS,build.calcsTab.mainOutput.TotalEHP
local t=clock(); loadBuildFromXML(xml,"rt"); P("load ms",(clock()-t)*1000,"roundtrip",d0,build.calcsTab.mainOutput.FullDPS,e0,build.calcsTab.mainOutput.TotalEHP)
P("mem MB",collectgarbage("count")/1024)
