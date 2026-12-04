-- Two fictional suit modules. Neither adds a touch action during the expedition.
local M={}
local kits={
    pulse={name="Импульс",detail="Дальше бьёт по одной цели",range=165,damage=12,cooldown=.46},
    arc={name="Разряд",detail="Ближе, но задевает вторую цель",range=145,damage=10,cooldown=.53,
        jump_range=78,jump_damage=7}
}
function M.id(id) return kits[id] and id or "pulse" end
function M.get(id) return kits[M.id(id)] end
return M
