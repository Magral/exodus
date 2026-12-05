-- Fictional suit modules; no extra expedition touch action.
local M={}
local kits={
    pulse={name="Импульс",detail="Дальше бьёт по одной цели",range=165,damage=12,cooldown=.46},
    arc={name="Разряд",detail="Ближе, но задевает вторую цель",range=145,damage=10,cooldown=.53,
        jump_range=78,jump_damage=7},
    resonator={name="Резонатор",detail="Меньше дальность; сильнее по открытой цели",
        range=118,damage=8,cooldown=.52,counter_bonus=15,price=18},
    focus={name="Фокус",detail="На месте сильнее; на ходу слабее Импульса",
        range=134,damage=7,cooldown=.62,steady_bonus=10},
    ring={name="Кольцо",detail="На близкой дистанции задевает до трёх врагов вокруг",
        range=90,damage=10,cooldown=.66,ring_damage=8},
    chill={name="Иней",detail="На миг замедляет врага; не останавливает атаку",
        range=138,damage=8,cooldown=.94,chill_seconds=.64,chill_speed=.52}
}
function M.id(id) return kits[id] and id or "pulse" end
function M.price(id) return kits[id] and (kits[id].price or 0) end
function M.get(id) return kits[M.id(id)] end
return M
