SpelllistSettings = {
    ['Default'] = {
        -- OT-MMO: iconos propios (arte/iconos-habilidades/build.py); el orden de la tira = clientId
        iconFile = '/images/game/spells/otmmo-32x32',
        iconsForGameCooldown = '/images/game/spells/otmmo-20x20',
        iconSize = {
            width = 32,
            height = 32
        },
        iconSizeCooldown = {
            width = 20,
            height = 22
        },
        spellListWidth = 210,
        spellWindowWidth = 550,
    } --[[,
['Custom'] =  {
  iconFile = '/images/game/spells/custom',
  iconSize = {width = 32, height = 32},
  spellOrder = {
    'Chain Lighting'
    ,'Chain Healing'
    ,'Divine Chain'
    ,'Berserk Chain'
    ,'Cheat death'
    ,'Brutal Charge'
    ,'Empower Summons'
    ,'Summon Doppelganger'
  }
}]]
}

-- check "/docs/generate_spell_data.py"
-- spells from canary
SpellInfo = {
    Default = {
        ['Lightest Magic Missile'] = {id = 0, name = 'Lightest Magic Missile', words = 'adori dis min vis', type = 'Conjure', level = 1, mana = 5, soul = 0, maglevel = 0, icon = '', clientId = 129, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {0}, special = false, source = 3147}, 
        ['Light Healing'] = {id = 1, name = 'Light Healing', words = 'exura', type = 'Instant', level = 8, mana = 20, soul = 0, maglevel = 0, icon = '', clientId = 5, group = {[2] = 1000}, needTarget = false, parameter = false, range = -1, exhaustion = 1000, premium = false, vocations = {1, 2, 3, 5, 6, 7, 9, 10}, special = false, source = 0},
        ['Intense Healing'] = {id = 2, name = 'Intense Healing', words = 'exura gran', type = 'Instant', level = 20, mana = 70, soul = 0, maglevel = 0, icon = '', clientId = 6, group = {[2] = 1000}, needTarget = false, parameter = false, range = -1, exhaustion = 1000, premium = false, vocations = {1, 2, 3, 5, 6, 7, 9, 10}, special = false, source = 0}, 
        ['Ultimate Healing'] = {id = 3, name = 'Ultimate Healing', words = 'exura vita', type = 'Instant', level = 30, mana = 160, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[2] = 1000}, needTarget = false, parameter = false, range = -1, exhaustion = 1000, premium = false, vocations = {1, 2, 5, 6}, special = false, source = 0},
        ['Intense Healing Rune'] = {id = 4, name = 'Intense Healing Rune', words = 'adura gran', type = 'Conjure', level = 15, mana = 120, soul = 2, maglevel = 0, icon = '', clientId = 73, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {2, 6}, special = false, source = 3147}, 
        ['Ultimate Healing Rune'] = {id = 5, name = 'Ultimate Healing Rune', words = 'adura vita', type = 'Conjure', level = 24, mana = 400, soul = 3, maglevel = 0, icon = '', clientId = 61, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {2, 6}, special = false, source = 3147},
        ['Haste'] = {id = 6, name = 'Haste', words = 'utani hur', type = 'Instant', level = 14, mana = 60, soul = 0, maglevel = 0, icon = '', clientId = 100, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = true, vocations = {1, 2, 3, 4, 5, 6, 7, 8, 9, 10}, special = false, source = 0}, 
        ['Light Magic Missile Rune'] = {id = 7, name = 'Light Magic Missile Rune', words = 'adori min vis', type = 'Conjure', level = 15, mana = 120, soul = 1, maglevel = 0, icon = '', clientId = 72, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {1, 2, 5, 6}, special = false, source = 3147},
        ['Heavy Magic Missile Rune'] = {id = 8, name = 'Heavy Magic Missile Rune', words = 'adori vis', type = 'Conjure', level = 25, mana = 350, soul = 2, maglevel = 0, icon = '', clientId = 76, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {1, 2, 5, 6}, special = false, source = 3147},
        ['Summon Creature'] = {id = 9, name = 'Summon Creature', words = 'utevo res', type = 'Instant', level = 25, mana = 0, soul = 0, maglevel = 0, icon = '', clientId = 117, group = {[3] = 2000}, needTarget = false, parameter = true, range = -1, exhaustion = 2000, premium = false, vocations = {1, 2, 5, 6}, special = false, source = 0},
        ['Light'] = {id = 10, name = 'Light', words = 'utevo lux', type = 'Instant', level = 8, mana = 20, soul = 0, maglevel = 0, icon = '', clientId = 116, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {1, 2, 3, 4, 5, 6, 7, 8, 9, 10}, special = false, source = 0},
        ['Great Light'] = {id = 11, name = 'Great Light', words = 'utevo gran lux', type = 'Instant', level = 13, mana = 60, soul = 0, maglevel = 0, icon = '', clientId = 115, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {1, 2, 3, 4, 5, 6, 7, 8, 9, 10}, special = false, source = 0},
        ['Convince Creature Rune'] = {id = 12, name = 'Convince Creature Rune', words = 'adeta sio', type = 'Conjure', level = 16, mana = 200, soul = 3, maglevel = 0, icon = '', clientId = 89, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {2, 6}, special = false, source = 3147}, 
        ['Energy Wave'] = {id = 13, name = 'Energy Wave', words = 'exevo vis hur', type = 'Instant', level = 38, mana = 170, soul = 0, maglevel = 0, icon = '', clientId = 42, group = {[1] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 8000, premium = false, vocations = {1, 5}, special = false, source = 0},
        ['Chameleon Rune'] = {id = 14, name = 'Chameleon Rune', words = 'adevo ina', type = 'Conjure', level = 27, mana = 600, soul = 2, maglevel = 0, icon = '', clientId = 90, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {2, 6}, special = false, source = 3147}, 
        ['Fireball Rune'] = {id = 15, name = 'Fireball Rune', words = 'adori flam', type = 'Conjure', level = 27, mana = 460, soul = 3, maglevel = 0, icon = '', clientId = 78, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = true, vocations = {1, 5}, special = false, source = 3147},
        ['Great Fireball Rune'] = {id = 16, name = 'Great Fireball Rune', words = 'adori mas flam', type = 'Conjure', level = 30, mana = 530, soul = 3, maglevel = 0, icon = '', clientId = 77, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {1, 5}, special = false, source = 3147},
        ['Fire Bomb Rune'] = {id = 17, name = 'Fire Bomb Rune', words = 'adevo mas flam', type = 'Conjure', level = 27, mana = 600, soul = 4, maglevel = 0, icon = '', clientId = 81, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {1, 2, 5, 6}, special = false, source = 3147},
        ['Explosion Rune'] = {id = 18, name = 'Explosion Rune', words = 'adevo mas hur', type = 'Conjure', level = 31, mana = 570, soul = 4, maglevel = 0, icon = '', clientId = 82, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {1, 2, 5, 6}, special = false, source = 3147},
        ['Fire Wave'] = {id = 19, name = 'Fire Wave', words = 'exevo flam hur', type = 'Instant', level = 18, mana = 25, soul = 0, maglevel = 0, icon = '', clientId = 43, group = {[1] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 4000, premium = true, vocations = {1, 5}, special = false, source = 0},
        ['Find Person'] = {id = 20, name = 'Find Person', words = 'exiva', type = 'Instant', level = 8, mana = 20, soul = 0, maglevel = 0, icon = '', clientId = 113, group = {[3] = 2000}, needTarget = false, parameter = true, range = -1, exhaustion = 2000, premium = false, vocations = {1, 2, 3, 4, 5, 6, 7, 8, 9, 10}, special = false, source = 0},
        ['Sudden Death Rune'] = {id = 21, name = 'Sudden Death Rune', words = 'adori gran mort', type = 'Conjure', level = 45, mana = 985, soul = 5, maglevel = 0, icon = '', clientId = 63, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {1, 5}, special = false, source = 3147}, 
        ['Energy Beam'] = {id = 22, name = 'Energy Beam', words = 'exevo vis lux', type = 'Instant', level = 23, mana = 40, soul = 0, maglevel = 0, icon = '', clientId = 40, group = {[1] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 4000, premium = false, vocations = {1, 5}, special = false, source = 0},
        ['Great Energy Beam'] = {id = 23, name = 'Great Energy Beam', words = 'exevo gran vis lux', type = 'Instant', level = 29, mana = 110, soul = 0, maglevel = 0, icon = '', clientId = 41, group = {[1] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 6000, premium = false, vocations = {1, 5}, special = false, source = 0}, 
        ["Hell's Core"] = {id = 24, name = "Hell's Core", words = 'exevo gran mas flam', type = 'Instant', level = 60, mana = 1100, soul = 0, maglevel = 0, icon = '', clientId = 48, group = {[1] = 4000}, needTarget = false, parameter = false, range = -1, exhaustion = 40000, premium = true, vocations = {1, 5}, special = false, source = 0},
        ['Fire Field Rune'] = {id = 25, name = 'Fire Field Rune', words = 'adevo grav flam', type = 'Conjure', level = 15, mana = 240, soul = 1, maglevel = 0, icon = '', clientId = 80, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {1, 2, 5, 6}, special = false, source = 3147}, 
        ['Poison Field Rune'] = {id = 26, name = 'Poison Field Rune', words = 'adevo grav pox', type = 'Conjure', level = 14, mana = 200, soul = 1, maglevel = 0, icon = '', clientId = 68, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {1, 2, 5, 6}, special = false, source = 3147},
        ['Energy Field Rune'] = {id = 27, name = 'Energy Field Rune', words = 'adevo grav vis', type = 'Conjure', level = 18, mana = 320, soul = 2, maglevel = 0, icon = '', clientId = 84, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {1, 2, 5, 6}, special = false, source = 3147},
        ['Fire Wall Rune'] = {id = 28, name = 'Fire Wall Rune', words = 'adevo mas grav flam', type = 'Conjure', level = 33, mana = 780, soul = 4, maglevel = 0, icon = '', clientId = 79, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {1, 2, 5, 6}, special = false, source = 3147}, 
        ['Cure Poison'] = {id = 29, name = 'Cure Poison', words = 'exana pox', type = 'Instant', level = 10, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 9, group = {[2] = 1000}, needTarget = false, parameter = false, range = -1, exhaustion = 6000, premium = false, vocations = {1, 2, 3, 4, 5, 6, 7, 8, 9, 10}, special = false, source = 0},
        ['Destroy Field Rune'] = {id = 30, name = 'Destroy Field Rune', words = 'adito grav', type = 'Conjure', level = 17, mana = 120, soul = 2, maglevel = 0, icon = '', clientId = 86, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {1, 2, 3, 5, 6, 7}, special = false, source = 3147}, 
        ['Cure Poison Rune'] = {id = 31, name = 'Cure Poison Rune', words = 'adana pox', type = 'Conjure', level = 15, mana = 200, soul = 1, maglevel = 0, icon = '', clientId = 88, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {2, 6}, special = false, source = 3147},
        ['Poison Wall Rune'] = {id = 32, name = 'Poison Wall Rune', words = 'adevo mas grav pox', type = 'Conjure', level = 29, mana = 640, soul = 3, maglevel = 0, icon = '', clientId = 67, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {1, 2, 5, 6}, special = false, source = 3147},
        ['Energy Wall Rune'] = {id = 33, name = 'Energy Wall Rune', words = 'adevo mas grav vis', type = 'Conjure', level = 41, mana = 1000, soul = 5, maglevel = 0, icon = '', clientId = 83, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {1, 2, 5, 6}, special = false, source = 3147}, 
        -- id 34 -35 ?
        ['Salvation'] = {id = 36, name = 'Salvation', words = 'exura gran san', type = 'Instant', level = 60, mana = 210, soul = 0, maglevel = 0, icon = '', clientId = 59, group = {[2] = 1000}, needTarget = false, parameter = false, range = -1, exhaustion = 1000, premium = true, vocations = {3, 7}, special = false, source = 0},
        -- id 37?
        ['Creature Illusion'] = {id = 38, name = 'Creature Illusion', words = 'utevo res ina', type = 'Instant', level = 23, mana = 100, soul = 0, maglevel = 0, icon = '', clientId = 99, group = {[3] = 2000}, needTarget = false, parameter = true, range = -1, exhaustion = 2000, premium = false, vocations = {1, 2, 5, 6}, special = false, source = 0}, 
        ['Strong Haste'] = {id = 39, name = 'Strong Haste', words = 'utani gran hur', type = 'Instant', level = 20, mana = 100, soul = 0, maglevel = 0, icon = '', clientId = 101, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = true, vocations = {1, 2, 5, 6, 9, 10}, special = false, source = 0},
        -- id 40 - 41 ?
        ['Food'] = {id = 42, name = 'Food', words = 'exevo pan', type = 'Instant', level = 14, mana = 120, soul = 1, maglevel = 0, icon = '', clientId = 98, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {2, 6}, special = false, source = 0}, 
        ['Strong Ice Wave'] = {id = 43, name = 'Strong Ice Wave', words = 'exevo gran frigo hur', type = 'Instant', level = 40, mana = 170, soul = 0, maglevel = 0, icon = '', clientId = 45, group = {[1] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 8000, premium = false, vocations = {2, 6}, special = false, source = 0},
        ['Magic Shield'] = {id = 44, name = 'Magic Shield', words = 'utamo vita', type = 'Instant', level = 14, mana = 50, soul = 0, maglevel = 0, icon = '', clientId = 123, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 14000, premium = false, vocations = {1, 2, 5, 6}, special = false, source = 0}, 
        ['Invisibility'] = {id = 45, name = 'Invisibility', words = 'utana vid', type = 'Instant', level = 35, mana = 440, soul = 0, maglevel = 0, icon = '', clientId = 93, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {1, 2, 5, 6}, special = false, source = 0},
        -- id 46 - 47?
        ['Conjure Poisoned Arrow'] = {id = 48, name = 'Conjure Poisoned Arrow', words = 'exevo con pox', type = 'Conjure', level = 16, mana = 130, soul = 2, maglevel = 0, icon = '', clientId = 0, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {3, 7}, special = false, source = 0},
        ['Conjure Explosive Arrow'] = {id = 49, name = 'Conjure Explosive Arrow', words = 'exevo con flam', type = 'Conjure', level = 25, mana = 290, soul = 3, maglevel = 0, icon = '', clientId = 108, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {3, 7}, special = false, source = 0}, 
        ['Soulfire Rune'] = {id = 50, name = 'Soulfire Rune', words = 'adevo res flam', type = 'Conjure', level = 27, mana = 420, soul = 3, maglevel = 0, icon = '', clientId = 66, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = true, vocations = {1, 2, 5, 6}, special = false, source = 3147},
        ['Conjure Arrow'] = {id = 51, name = 'Conjure Arrow', words = 'exevo con', type = 'Conjure', level = 13, mana = 100, soul = 1, maglevel = 0, icon = '', clientId = 105, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {3, 7}, special = false, source = 0}, 
        -- id 52 - 53 ?
        ['Paralyze Rune'] = {id = 54, name = 'Paralyze Rune', words = 'adana ani', type = 'Conjure', level = 54, mana = 1400, soul = 3, maglevel = 0, icon = '', clientId = 70, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = true, vocations = {2, 6}, special = false, source = 3147},
        ['Energy Bomb Rune'] = {id = 55, name = 'Energy Bomb Rune', words = 'adevo mas vis', type = 'Conjure', level = 37, mana = 880, soul = 5, maglevel = 0, icon = '', clientId = 85, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = true, vocations = {1, 5}, special = false, source = 3147}, 
        ['Wrath of Nature'] = {id = 56, name = 'Wrath of Nature', words = 'exevo gran mas tera', type = 'Instant', level = 55, mana = 700, soul = 0, maglevel = 0, icon = '', clientId = 47, group = {[1] = 4000}, needTarget = false, parameter = false, range = -1, exhaustion = 40000, premium = true, vocations = {2, 6}, special = false, source = 0},
        ['Strong Ethereal Spear'] = {id = 57, name = 'Strong Ethereal Spear', words = 'exori gran con', type = 'Instant', level = 90, mana = 55, soul = 0, maglevel = 0, icon = '', clientId = 58, group = {[1] = 2000}, needTarget = true, parameter = false, range = 7, exhaustion = 8000, premium = true, vocations = {3, 7}, special = false, source = 0}, 
        -- id 58?
        ['Front Sweep'] = {id = 59, name = 'Front Sweep', words = 'exori min', type = 'Instant', level = 70, mana = 200, soul = 0, maglevel = 0, icon = '', clientId = 19, group = {[1] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 6000, premium = true, vocations = {4, 8}, special = false, source = 0},
        -- id 60?
        ['Brutal Strike'] = {id = 61, name = 'Brutal Strike', words = 'exori ico', type = 'Instant', level = 16, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 22, group = {[1] = 2000}, needTarget = true, parameter = false, range = 1, exhaustion = 6000, premium = false, vocations = {4, 8}, special = false, source = 0}, 
        ['Annihilation'] = {id = 62, name = 'Annihilation', words = 'exori gran ico', type = 'Instant', level = 110, mana = 300, soul = 0, maglevel = 0, icon = '', clientId = 23, group = {[1] = 2000}, needTarget = true, parameter = false, range = 1, exhaustion = 30000, premium = true, vocations = {4, 8}, special = false, source = 0},
        -- id 63 -> 74?
        ['Ultimate Light'] = {id = 75, name = 'Ultimate Light', words = 'utevo vis lux', type = 'Instant', level = 26, mana = 140, soul = 0, maglevel = 0, icon = '', clientId = 114, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = true, vocations = {1, 2, 5, 6}, special = false, source = 0},
        ['Magic Rope'] = {id = 76, name = 'Magic Rope', words = 'exani tera', type = 'Instant', level = 9, mana = 20, soul = 0, maglevel = 0, icon = '', clientId = 104, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = true, vocations = {1, 2, 3, 4, 5, 6, 7, 8, 9, 10}, special = false, source = 0},
        ['Stalagmite Rune'] = {id = 77, name = 'Stalagmite Rune', words = 'adori tera', type = 'Conjure', level = 24, mana = 350, soul = 2, maglevel = 0, icon = '', clientId = 65, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {1, 2, 5, 6}, special = false, source = 3147}, 
        ['Disintegrate Rune'] = {id = 78, name = 'Disintegrate Rune', words = 'adito tera', type = 'Conjure', level = 21, mana = 200, soul = 3, maglevel = 0, icon = '', clientId = 87, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = true, vocations = {1, 2, 3, 5, 6, 7}, special = false, source = 3147},
        ['Conjure Bolt'] = {id = 79, name = 'Conjure Bolt', words = 'exevo con mort', type = 'Conjure', level = 17, mana = 140, soul = 2, maglevel = 0, icon = '', clientId = 0, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = true, vocations = {3, 7}, special = false, source = 0}, 
        ['Berserk'] = {id = 80, name = 'Berserk', words = 'exori', type = 'Instant', level = 35, mana = 115, soul = 0, maglevel = 0, icon = '', clientId = 20, group = {[1] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 4000, premium = true, vocations = {4, 8}, special = false, source = 0},
        ['Levitate'] = {id = 81, name = 'Levitate', words = 'exani hur', type = 'Instant', level = 12, mana = 50, soul = 0, maglevel = 0, icon = '', clientId = 124, group = {[3] = 2000}, needTarget = false, parameter = true, range = -1, exhaustion = 2000, premium = true, vocations = {1, 2, 3, 4, 5, 6, 7, 8, 9, 10}, special = false, source = 0}, 
        ['Mass Healing'] = {id = 82, name = 'Mass Healing', words = 'exura gran mas res', type = 'Instant', level = 36, mana = 150, soul = 0, maglevel = 0, icon = '', clientId = 8, group = {[2] = 1000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = true, vocations = {2, 6}, special = false, source = 0},
        ['Animate Dead Rune'] = {id = 83, name = 'Animate Dead Rune', words = 'adana mort', type = 'Conjure', level = 27, mana = 600, soul = 5, maglevel = 0, icon = '', clientId = 92, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = true, vocations = {1, 2, 5, 6}, special = false, source = 3147}, 
        ['Heal Friend'] = {id = 84, name = 'Heal Friend', words = 'exura sio', type = 'Instant', level = 18, mana = 120, soul = 0, maglevel = 0, icon = '', clientId = 7, group = {[2] = 1000}, needTarget = true, parameter = true, range = -1, exhaustion = 1000, premium = true, vocations = {2, 6}, special = false, source = 0},
        -- id 85?
        ['Magic Wall Rune'] = {id = 86, name = 'Magic Wall Rune', words = 'adevo grav tera', type = 'Conjure', level = 32, mana = 750, soul = 5, maglevel = 0, icon = '', clientId = 71, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = true, vocations = {1, 5}, special = false, source = 3147},
        ['Death Strike'] = {id = 87, name = 'Death Strike', words = 'exori mort', type = 'Instant', level = 16, mana = 20, soul = 0, maglevel = 0, icon = '', clientId = 37, group = {[1] = 2000}, needTarget = false, parameter = false, range = 3, exhaustion = 2000, premium = true, vocations = {1, 5}, special = false, source = 0},
        ['Energy Strike'] = {id = 88, name = 'Energy Strike', words = 'exori vis', type = 'Instant', level = 12, mana = 20, soul = 0, maglevel = 0, icon = '', clientId = 28, group = {[1] = 2000}, needTarget = false, parameter = false, range = 3, exhaustion = 2000, premium = true, vocations = {1, 2, 5, 6}, special = false, source = 0}, 
        ['Flame Strike'] = {id = 89, name = 'Flame Strike', words = 'exori flam', type = 'Instant', level = 14, mana = 20, soul = 0, maglevel = 0, icon = '', clientId = 25, group = {[1] = 2000}, needTarget = false, parameter = false, range = 3, exhaustion = 2000, premium = true, vocations = {1, 2, 5, 6}, special = false, source = 0},
        ['Cancel Invisibility'] = {id = 90, name = 'Cancel Invisibility', words = 'exana ina', type = 'Instant', level = 26, mana = 200, soul = 0, maglevel = 0, icon = '', clientId = 94, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = true, vocations = {3, 7}, special = false, source = 0},
        ['Poison Bomb Rune'] = {id = 91, name = 'Poison Bomb Rune', words = 'adevo mas pox', type = 'Conjure', level = 25, mana = 520, soul = 2, maglevel = 0, icon = '', clientId = 69, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = true, vocations = {2, 6}, special = false, source = 3147},
        -- two id= 92?
        ['Conjure Wand of Darkness'] = {id = 92, name = 'Conjure Wand of Darkness', words = 'exevo gran mort', type = 'Conjure', level = 41, mana = 250, soul = 0, maglevel = 0, icon = '', clientId = 141, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 1800000, premium = true, vocations = {1, 5}, special = false, source = 0}, 
        ['Enchant Staff'] = {id = 92, name = 'Enchant Staff', words = 'exeta vis', type = 'Conjure', level = 41, mana = 80, soul = 0, maglevel = 0, icon = '', clientId = 141, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = true, vocations = {5}, special = false, source = 3289},
        ['Challenge'] = {id = 93, name = 'Challenge', words = 'exeta res', type = 'Instant', level = 20, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 96, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = true, vocations = {8}, special = false, source = 0},
        ['Wild Growth Rune'] = {id = 94, name = 'Wild Growth Rune', words = 'adevo grav vita', type = 'Conjure', level = 27, mana = 600, soul = 5, maglevel = 0, icon = '', clientId = 60, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = true, vocations = {2, 6}, special = false, source = 3147},
        ['Conjure Power Bolt'] = {id = 95, name = 'Conjure Power Bolt', words = 'exevo con vis', type = 'Conjure', level = 59, mana = 700, soul = 4, maglevel = 0, icon = '', clientId = 89, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = true, vocations = {7}, special = false, source = 0},
        -- id 96 -> 104?
        ['Fierce Berserk'] = {id = 105, name = 'Fierce Berserk', words = 'exori gran', type = 'Instant', level = 90, mana = 340, soul = 0, maglevel = 0, icon = '', clientId = 21, group = {[1] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 6000, premium = true, vocations = {4, 8}, special = false, source = 0},
        ['Groundshaker'] = {id = 106, name = 'Groundshaker', words = 'exori mas', type = 'Instant', level = 33, mana = 160, soul = 0, maglevel = 0, icon = '', clientId = 24, group = {[1] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 8000, premium = true, vocations = {4, 8}, special = false, source = 0},
        ['Whirlwind Throw'] = {id = 107, name = 'Whirlwind Throw', words = 'exori hur', type = 'Instant', level = 28, mana = 40, soul = 0, maglevel = 0, icon = '', clientId = 18, group = {[1] = 2000}, needTarget = true, parameter = false, range = 5, exhaustion = 6000, premium = true, vocations = {4, 8}, special = false, source = 0},
        ['Conjure Sniper Arrow'] = {id = 108, name = 'Conjure Sniper Arrow', words = 'exevo con hur', type = 'Conjure', level = 24, mana = 160, soul = 3, maglevel = 0, icon = '', clientId = 240, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = true, vocations = {3, 7}, special = false, source = 0},
        ['Conjure Piercing Bolt'] = {id = 109, name = 'Conjure Piercing Bolt', words = 'exevo con grav', type = 'Conjure', level = 33, mana = 180, soul = 3, maglevel = 0, icon = '', clientId = 48, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = true, vocations = {3, 7}, special = false, source = 0},
        ['Enchant Spear'] = {id = 110, name = 'Enchant Spear', words = 'exeta con', type = 'Conjure', level = 45, mana = 350, soul = 3, maglevel = 0, icon = '', clientId = 103, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = true, vocations = {3, 7}, special = false, source = 3277},
        ['Ethereal Spear'] = {id = 111, name = 'Ethereal Spear', words = 'exori con', type = 'Instant', level = 23, mana = 25, soul = 0, maglevel = 0, icon = '', clientId = 17, group = {[1] = 2000}, needTarget = true, parameter = false, range = 7, exhaustion = 2000, premium = true, vocations = {3, 7}, special = false, source = 0},
        ['Ice Strike'] = {id = 112, name = 'Ice Strike', words = 'exori frigo', type = 'Instant', level = 15, mana = 20, soul = 0, maglevel = 0, icon = '', clientId = 31, group = {[1] = 2000}, needTarget = false, parameter = false, range = 3, exhaustion = 2000, premium = true, vocations = {1, 2, 5, 6}, special = false, source = 0},
        ['Terra Strike'] = {id = 113, name = 'Terra Strike', words = 'exori tera', type = 'Instant', level = 13, mana = 20, soul = 0, maglevel = 0, icon = '', clientId = 34, group = {[1] = 2000}, needTarget = false, parameter = false, range = 3, exhaustion = 2000, premium = false, vocations = {1, 2, 5, 6}, special = false, source = 0},
        ['Icicle Rune'] = {id = 114, name = 'Icicle Rune', words = 'adori frigo', type = 'Conjure', level = 28, mana = 460, soul = 3, maglevel = 0, icon = '', clientId = 74, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = true, vocations = {2, 6}, special = false, source = 3147},
        ['Avalanche Rune'] = {id = 115, name = 'Avalanche Rune', words = 'adori mas frigo', type = 'Conjure', level = 30, mana = 530, soul = 3, maglevel = 0, icon = '', clientId = 91, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {2, 6}, special = false, source = 3147},
        ['Stone Shower Rune'] = {id = 116, name = 'Stone Shower Rune', words = 'adori mas tera', type = 'Conjure', level = 28, mana = 430, soul = 3, maglevel = 0, icon = '', clientId = 64, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = true, vocations = {2, 6}, special = false, source = 3147},
        ['Thunderstorm Rune'] = {id = 117, name = 'Thunderstorm Rune', words = 'adori mas vis', type = 'Conjure', level = 28, mana = 430, soul = 3, maglevel = 0, icon = '', clientId = 62, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = true, vocations = {1, 5}, special = false, source = 3147},
        ['Eternal Winter'] = {id = 118, name = 'Eternal Winter', words = 'exevo gran mas frigo', type = 'Instant', level = 60, mana = 1050, soul = 0, maglevel = 0, icon = '', clientId = 49, group = {[1] = 4000}, needTarget = false, parameter = false, range = 5, exhaustion = 40000, premium = true, vocations = {2, 6}, special = false, source = 0},
        ['Rage of the Skies'] = {id = 119, name = 'Rage of the Skies', words = 'exevo gran mas vis', type = 'Instant', level = 55, mana = 600, soul = 0, maglevel = 0, icon = '', clientId = 51, group = {[1] = 4000}, needTarget = false, parameter = false, range = -1, exhaustion = 40000, premium = true, vocations = {1, 5}, special = false, source = 0},
        ['Terra Wave'] = {id = 120, name = 'Terra Wave', words = 'exevo tera hur', type = 'Instant', level = 38, mana = 170, soul = 0, maglevel = 0, icon = '', clientId = 46, group = {[1] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 4000, premium = true, vocations = {2, 6}, special = false, source = 0},
        ['Ice Wave'] = {id = 121, name = 'Ice Wave', words = 'exevo frigo hur', type = 'Instant', level = 18, mana = 25, soul = 0, maglevel = 0, icon = '', clientId = 44, group = {[1] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 4000, premium = false, vocations = {2, 6}, special = false, source = 0},
        ['Divine Missile'] = {id = 122, name = 'Divine Missile', words = 'exori san', type = 'Instant', level = 40, mana = 20, soul = 0, maglevel = 0, icon = '', clientId = 38, group = {[1] = 2000}, needTarget = false, parameter = false, range = 4, exhaustion = 2000, premium = true, vocations = {3, 7}, special = false, source = 0},
        ['Wound Cleansing'] = {id = 123, name = 'Wound Cleansing', words = 'exura ico', type = 'Instant', level = 8, mana = 40, soul = 0, maglevel = 0, icon = '', clientId = 2, group = {[2] = 1000}, needTarget = false, parameter = false, range = -1, exhaustion = 1000, premium = false, vocations = {4, 8}, special = false, source = 0},
        ['Divine Caldera'] = {id = 124, name = 'Divine Caldera', words = 'exevo mas san', type = 'Instant', level = 50, mana = 160, soul = 0, maglevel = 0, icon = '', clientId = 39, group = {[1] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 4000, premium = true, vocations = {3, 7}, special = false, source = 0},
        ['Divine Healing'] = {id = 125, name = 'Divine Healing', words = 'exura san', type = 'Instant', level = 35, mana = 160, soul = 0, maglevel = 0, icon = '', clientId = 1, group = {[2] = 1000}, needTarget = false, parameter = false, range = -1, exhaustion = 1000, premium = false, vocations = {3, 7}, special = false, source = 0},
        ['Train Party'] = {id = 126, name = 'Train Party', words = 'utito mas sio', type = 'Instant', level = 32, mana = 60, soul = 0, maglevel = 0, icon = '', clientId = 119, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = true, vocations = {4, 8}, special = false, source = 0},
        ['Protect Party'] = {id = 127, name = 'Protect Party', words = 'utamo mas sio', type = 'Instant', level = 32, mana = 90, soul = 0, maglevel = 0, icon = '', clientId = 122, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = true, vocations = {3, 7}, special = false, source = 0},
        ['Heal Party'] = {id = 128, name = 'Heal Party', words = 'utura mas sio', type = 'Instant', level = 32, mana = 120, soul = 0, maglevel = 0, icon = '', clientId = 125, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = true, vocations = {2, 6}, special = false, source = 0},
        ['Enchant Party'] = {id = 129, name = 'Enchant Party', words = 'utori mas sio', type = 'Instant', level = 32, mana = 120, soul = 0, maglevel = 0, icon = '', clientId = 112, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = true, vocations = {1, 5}, special = false, source = 0},
        ['Holy Missile Rune'] = {id = 130, name = 'Holy Missile Rune', words = 'adori san', type = 'Conjure', level = 27, mana = 300, soul = 3, maglevel = 0, icon = '', clientId = 75, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = true, vocations = {3, 7}, special = false, source = 3147},
        ['Charge'] = {id = 131, name = 'Charge', words = 'utani tempo hur', type = 'Instant', level = 25, mana = 100, soul = 0, maglevel = 0, icon = '', clientId = 97, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = true, vocations = {4, 8}, special = false, source = 0},
        ['Protector'] = {id = 132, name = 'Protector', words = 'utamo tempo', type = 'Instant', level = 55, mana = 200, soul = 0, maglevel = 0, icon = '', clientId = 121, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = true, vocations = {4, 8}, special = false, source = 0},
        ['Blood Rage'] = {id = 133, name = 'Blood Rage', words = 'utito tempo', type = 'Instant', level = 60, mana = 290, soul = 0, maglevel = 0, icon = '', clientId = 95, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = true, vocations = {4, 8}, special = false, source = 0},
        ['Swift Foot'] = {id = 134, name = 'Swift Foot', words = 'utamo tempo san', type = 'Instant', level = 55, mana = 400, soul = 0, maglevel = 0, icon = '', clientId = 118, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 10000, premium = true, vocations = {3, 7}, special = false, source = 0},
        ['Sharpshooter'] = {id = 135, name = 'Sharpshooter', words = 'utito tempo san', type = 'Instant', level = 60, mana = 450, soul = 0, maglevel = 0, icon = '', clientId = 120, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 10000, premium = false, vocations = {3, 7}, special = false, source = 0},
        -- 136->137?
        ['Ignite'] = {id = 138, name = 'Ignite', words = 'utori flam', type = 'Instant', level = 26, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 54, group = {[1] = 2000}, needTarget = true, parameter = false, range = 3, exhaustion = 30000, premium = false, vocations = {1, 5}, special = false, source = 0},
        ['Curse'] = {id = 139, name = 'Curse', words = 'utori mort', type = 'Instant', level = 75, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 53, group = {[1] = 2000}, needTarget = true, parameter = false, range = 3, exhaustion = 40000, premium = false, vocations = {1, 5}, special = false, source = 0},
        ['Electrify'] = {id = 140, name = 'Electrify', words = 'utori vis', type = 'Instant', level = 34, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 55, group = {[1] = 2000}, needTarget = true, parameter = false, range = 3, exhaustion = 30000, premium = false, vocations = {1, 5}, special = false, source = 0},
        ['Inflict Wound'] = {id = 141, name = 'Inflict Wound', words = 'utori kor', type = 'Instant', level = 40, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 56, group = {[1] = 2000}, needTarget = true, parameter = false, range = 1, exhaustion = 30000, premium = false, vocations = {4, 8, 9 , 10}, special = false, source = 0},
        ['Envenom'] = {id = 142, name = 'Envenom', words = 'utori pox', type = 'Instant', level = 50, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 57, group = {[1] = 2000}, needTarget = true, parameter = false, range = 3, exhaustion = 40000, premium = false, vocations = {2, 6}, special = false, source = 0},
        ['Holy Flash'] = {id = 143, name = 'Holy Flash', words = 'utori san', type = 'Instant', level = 70, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 52, group = {[1] = 2000}, needTarget = true, parameter = false, range = 3, exhaustion = 40000, premium = false, vocations = {3, 7}, special = false, source = 0},
        ['Cure Bleeding'] = {id = 144, name = 'Cure Bleeding', words = 'exana kor', type = 'Instant', level = 45, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 11, group = {[2] = 1000}, needTarget = false, parameter = false, range = -1, exhaustion = 6000, premium = true, vocations = {2, 4, 6, 8}, special = false, source = 0},
        ['Cure Burning'] = {id = 145, name = 'Cure Burning', words = 'exana flam', type = 'Instant', level = 30, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 12, group = {[2] = 1000}, needTarget = false, parameter = false, range = -1, exhaustion = 6000, premium = true, vocations = {2, 6}, special = false, source = 0},
        ['Cure Electrification'] = {id = 146, name = 'Cure Electrification', words = 'exana vis', type = 'Instant', level = 22, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 13, group = {[2] = 1000}, needTarget = false, parameter = false, range = -1, exhaustion = 6000, premium = true, vocations = {2, 6}, special = false, source = 0},
        ['Cure Curse'] = {id = 147, name = 'Cure Curse', words = 'exana mort', type = 'Instant', level = 80, mana = 40, soul = 0, maglevel = 0, icon = '', clientId = 10, group = {[2] = 1000}, needTarget = false, parameter = false, range = -1, exhaustion = 6000, premium = true, vocations = {3, 7}, special = false, source = 0},
        ['Physical Strike'] = {id = 148, name = 'Physical Strike', words = 'exori moe ico', type = 'Instant', level = 16, mana = 20, soul = 0, maglevel = 0, icon = '', clientId = 16, group = {[1] = 2000}, needTarget = false, parameter = false, range = 3, exhaustion = 2000, premium = true, vocations = {2, 6}, special = false, source = 0},
        ['Lightning'] = {id = 149, name = 'Lightning', words = 'exori amp vis', type = 'Instant', level = 55, mana = 60, soul = 0, maglevel = 0, icon = '', clientId = 50, group = {[1] = 2000}, needTarget = false, parameter = false, range = 4, exhaustion = 8000, premium = true, vocations = {1, 5}, special = false, source = 0},
        ['Strong Flame Strike'] = {id = 150, name = 'Strong Flame Strike', words = 'exori gran flam', type = 'Instant', level = 70, mana = 60, soul = 0, maglevel = 0, icon = '', clientId = 26, group = {[1] = 2000}, needTarget = false, parameter = false, range = 3, exhaustion = 8000, premium = true, vocations = {1, 5}, special = false, source = 0},
        ['Strong Energy Strike'] = {id = 151, name = 'Strong Energy Strike', words = 'exori gran vis', type = 'Instant', level = 80, mana = 60, soul = 0, maglevel = 0, icon = '', clientId = 29, group = {[1] = 2000}, needTarget = false, parameter = false, range = 3, exhaustion = 8000, premium = true, vocations = {1, 5}, special = false, source = 0},
        ['Strong Ice Strike'] = {id = 152, name = 'Strong Ice Strike', words = 'exori gran frigo', type = 'Instant', level = 80, mana = 60, soul = 0, maglevel = 0, icon = '', clientId = 32, group = {[1] = 2000}, needTarget = false, parameter = false, range = 3, exhaustion = 8000, premium = true, vocations = {2, 6}, special = false, source = 0},
        ['Strong Terra Strike'] = {id = 153, name = 'Strong Terra Strike', words = 'exori gran tera', type = 'Instant', level = 70, mana = 60, soul = 0, maglevel = 0, icon = '', clientId = 35, group = {[1] = 2000}, needTarget = false, parameter = false, range = 3, exhaustion = 8000, premium = true, vocations = {2, 6}, special = false, source = 0},
        ['Ultimate Flame Strike'] = {id = 154, name = 'Ultimate Flame Strike', words = 'exori max flam', type = 'Instant', level = 90, mana = 100, soul = 0, maglevel = 0, icon = '', clientId = 27, group = {[1] = 2000}, needTarget = false, parameter = false, range = 3, exhaustion = 30000, premium = true, vocations = {1, 5}, special = false, source = 0},
        ['Ultimate Energy Strike'] = {id = 155, name = 'Ultimate Energy Strike', words = 'exori max vis', type = 'Instant', level = 100, mana = 100, soul = 0, maglevel = 0, icon = '', clientId = 30, group = {[1] = 2000}, needTarget = false, parameter = false, range = 3, exhaustion = 30000, premium = true, vocations = {1, 5}, special = false, source = 0},
        ['Ultimate Ice Strike'] = {id = 156, name = 'Ultimate Ice Strike', words = 'exori max frigo', type = 'Instant', level = 100, mana = 100, soul = 0, maglevel = 0, icon = '', clientId = 33, group = {[1] = 2000}, needTarget = false, parameter = false, range = 3, exhaustion = 30000, premium = true, vocations = {2, 6}, special = false, source = 0},
        ['Ultimate Terra Strike'] = {id = 157, name = 'Ultimate Terra Strike', words = 'exori max tera', type = 'Instant', level = 90, mana = 100, soul = 0, maglevel = 0, icon = '', clientId = 36, group = {[1] = 2000}, needTarget = false, parameter = false, range = 3, exhaustion = 30000, premium = true, vocations = {2, 6}, special = false, source = 0},
        ['Intense Wound Cleansing'] = {id = 158, name = 'Intense Wound Cleansing', words = 'exura gran ico', type = 'Instant', level = 80, mana = 200, soul = 0, maglevel = 0, icon = '', clientId = 3, group = {[2] = 1000}, needTarget = false, parameter = false, range = -1, exhaustion = 600000, premium = true, vocations = {4, 8}, special = false, source = 0},
        ['Recovery'] = {id = 159, name = 'Recovery', words = 'utura', type = 'Instant', level = 50, mana = 75, soul = 0, maglevel = 0, icon = '', clientId = 14, group = {[2] = 1000}, needTarget = false, parameter = false, range = -1, exhaustion = 60000, premium = false, vocations = {3, 4, 7, 8}, special = false, source = 0},
        ['Intense Recovery'] = {id = 160, name = 'Intense Recovery', words = 'utura gran', type = 'Instant', level = 100, mana = 165, soul = 0, maglevel = 0, icon = '', clientId = 15, group = {[2] = 1000}, needTarget = false, parameter = false, range = -1, exhaustion = 1000, premium = true, vocations = {3, 4, 7, 8}, special = false, source = 0},
        -- id 161 - 165?
        ['Practice Healing'] = {id = 166, name = 'Practice Healing', words = 'exura dis', type = 'Instant', level = 1, mana = 5, soul = 0, maglevel = 0, icon = '', clientId = 127, group = {[2] = 1000}, needTarget = false, parameter = false, range = -1, exhaustion = 1000, premium = false, vocations = {0}, special = false, source = 0},
        ['Practise Fire Wave'] = {id = 167, name = 'Practise Fire Wave', words = 'exevo dis flam hur', type = 'Instant', level = 1, mana = 5, soul = 0, maglevel = 0, icon = '', clientId = 128, group = {[1] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 4000, premium = false, vocations = {0}, special = false, source = 0},
        ["Apprentice's Strike"] = {id = 169, name = "Apprentice's Strike", words = 'exori min flam', type = 'Instant', level = 8, mana = 6, soul = 0, maglevel = 0, icon = '', clientId = 126, group = {[1] = 2000}, needTarget = false, parameter = false, range = 3, exhaustion = 2000, premium = false, vocations = {1, 2, 5, 6}, special = false, source = 0},
        ['Bruise Bane'] = {id = 170, name = 'Bruise Bane', words = 'exura infir ico', type = 'Instant', level = 1, mana = 10, soul = 0, maglevel = 0, icon = '', clientId = 134, group = {[2] = 1000}, needTarget = false, parameter = false, range = -1, exhaustion = 1000, premium = false, vocations = {4, 8}, special = false, source = 0},
        -- id 171 - 172?
        ["Magic Patch"] = { id = 172, name = "Magic Patch", words = "exura infir", type = "Instant", level = 1, mana = 6, soul = 0, icon = "magicpatch", group = { [2] = 1000 }, needTarget = false, parameter = false, range = 0, exhaustion = 1000, premium = false, vocations = { 1, 2, 3, 5, 6, 7, 9, 10 } },
        ['Chill Out'] = {id = 173, name = 'Chill Out', words = 'exevo infir frigo hur', type = 'Instant', level = 1, mana = 8, soul = 0, maglevel = 0, icon = '', clientId = 135, group = {[1] = 2000}, needTarget = false, parameter = false, range = 1, exhaustion = 4000, premium = false, vocations = {2, 6}, special = false, source = 0},
        -- Two id 174?
        ['Magic Patch'] = {id = 174, name = 'Magic Patch', words = 'exura infir', type = 'Instant', level = 1, mana = 6, soul = 0, maglevel = 0, icon = '', clientId = 133, group = {[2] = 1000}, needTarget = false, parameter = false, range = -1, exhaustion = 1000, premium = false, vocations = {1, 2, 3, 5, 6, 7, 9, 10}, special = false, source = 0},
        ['Mud Attack'] = {id = 174, name = 'Mud Attack', words = 'exori infir tera', type = 'Instant', level = 1, mana = 6, soul = 0, maglevel = 0, icon = '', clientId = 136, group = {[1] = 2000}, needTarget = false, parameter = false, range = 3, exhaustion = 2000, premium = false, vocations = {2, 6}, special = false, source = 0},
        -- Two id 175?
        ['Arrow Call'] = {id = 176, name = 'Arrow Call', words = 'exevo infir con', type = 'Conjure', level = 1, mana = 10, soul = 1, maglevel = 0, icon = '', clientId = 137, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {3, 7}, special = false, source = 0},
        ['Buzz'] = {id = 177, name = 'Buzz', words = 'exori infir vis', type = 'Instant', level = 1, mana = 6, soul = 0, maglevel = 0, icon = '', clientId = 132, group = {[1] = 2000}, needTarget = false, parameter = false, range = 3, exhaustion = 2000, premium = false, vocations = {1, 5}, special = false, source = 0},
        ['Scorch'] = {id = 178, name = 'Scorch', words = 'exevo infir flam hur', type = 'Instant', level = 1, mana = 8, soul = 0, maglevel = 0, icon = '', clientId = 131, group = {[1] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 4000, premium = false, vocations = {1, 5}, special = false, source = 0},
        -- id 179 - 190?
        ['Conjure Royal Star'] = {id = 191, name = 'Conjure Royal Star', words = 'exevo gran con grav', type = 'Conjure', level = 150, mana = 1000, soul = 0, maglevel = 0, icon = '', clientId = 0, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = true, vocations = {3, 7}, special = false, source = 0},
        -- id 192 - 193?
        ['Knight familiar'] = {id = 194, name = 'Knight familiar', words = 'utevo gran res eq', type = 'Instant', level = 200, mana = 1000, soul = 0, maglevel = 0, icon = '', clientId = 142, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 0, premium = false, vocations = {4, 8}, special = false, source = 0},
        ['Paladin familiar'] = {id = 195, name = 'Paladin familiar', words = 'utevo gran res sac', type = 'Instant', level = 200, mana = 2000, soul = 0, maglevel = 0, icon = '', clientId = 144, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 0, premium = false, vocations = {3, 7}, special = false, source = 0},
        ['Sorcerer familiar'] = {id = 196, name = 'Sorcerer familiar', words = 'utevo gran res ven', type = 'Instant', level = 200, mana = 3000, soul = 0, maglevel = 0, icon = '', clientId = 145, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 0, premium = false, vocations = {1, 5}, special = false, source = 0},
        ['Druid familiar'] = {id = 197, name = 'Druid familiar', words = 'utevo gran res dru', type = 'Instant', level = 200, mana = 3000, soul = 0, maglevel = 0, icon = '', clientId = 143, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 0, premium = false, vocations = {2, 6}, special = false, source = 0},
        -- id 198 - 236?
        ['Chivalrous Challenge'] = {id = 237, name = 'Chivalrous Challenge', words = 'exeta amp res', type = 'Instant', level = 150, mana = 80, soul = 0, maglevel = 0, icon = '', clientId = 111, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = true, vocations = {4, 8}, special = false, source = 0},
        ['Divine Dazzle'] = {id = 238, name = 'Divine Dazzle', words = 'exana amp res', type = 'Instant', level = 250, mana = 80, soul = 0, maglevel = 0, icon = '', clientId = 138, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 16000, premium = true, vocations = {3, 7}, special = false, source = 0},
        ['Fair Wound Cleansing'] = {id = 239, name = 'Fair Wound Cleansing', words = 'exura med ico', type = 'Instant', level = 300, mana = 90, soul = 0, maglevel = 0, icon = '', clientId = 4, group = {[2] = 1000}, needTarget = false, parameter = false, range = -1, exhaustion = 1000, premium = true, vocations = {4, 8}, special = false, source = 0},
        ['Great Fire Wave'] = {id = 240, name = 'Great Fire Wave', words = 'exevo gran flam hur', type = 'Instant', level = 38, mana = 120, soul = 0, maglevel = 0, icon = '', clientId = 102, group = {[1] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 4000, premium = true, vocations = {1, 5}, special = false, source = 0},
        ['Restoration'] = {id = 241, name = 'Restoration', words = 'exura max vita', type = 'Instant', level = 300, mana = 260, soul = 0, maglevel = 0, icon = '', clientId = 107, group = {[2] = 1000}, needTarget = false, parameter = false, range = -1, exhaustion = 6000, premium = false, vocations = {1, 2, 5, 6}, special = false, source = 0},
        ["Nature's Embrace"] = {id = 242, name = "Nature's Embrace", words = 'exura gran sio', type = 'Instant', level = 300, mana = 400, soul = 0, maglevel = 0, icon = '', clientId = 106, group = {[2] = 1000}, needTarget = true, parameter = true, range = -1, exhaustion = 60000, premium = true, vocations = {2, 6}, special = false, source = 0},
        ['Expose Weakness'] = {id = 243, name = 'Expose Weakness', words = 'exori moe', type = 'Instant', level = 275, mana = 400, soul = 0, maglevel = 0, icon = '', clientId = 109, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 12000, premium = false, vocations = {1, 5}, special = false, source = 0},
        ['Sap Strength'] = {id = 244, name = 'Sap Strength', words = 'exori kor', type = 'Instant', level = 275, mana = 300, soul = 0, maglevel = 0, icon = '', clientId = 110, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 12000, premium = false, vocations = {1, 5}, special = false, source = 0},
        ['Cancel Magic Shield'] = {id = 245, name = 'Cancel Magic Shield', words = 'exana vita', type = 'Instant', level = 14, mana = 50, soul = 0, maglevel = 0, icon = '', clientId = 146, group = {[3] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {1, 2, 5, 6}, special = false, source = 0},
        -- 246 -> 259?
        ['Divine Grenade'] = {id = 258, name = 'Divine Grenade', words = 'exevo tempo mas san', type = 'Instant', level = 300, mana = 160, soul = 0, maglevel = 0, icon = '', clientId = 155, group = {[1] = 2000}, needTarget = true, parameter = false, range = 7, exhaustion = 1000, premium = true, vocations = {3, 7}, special = true, source = 0},
        ['Great Death Beam'] = {id = 260, name = 'Great Death Beam', words = 'exevo max mort', type = 'Instant', level = 300, mana = 140, soul = 0, maglevel = 0, icon = '', clientId = 157, group = {[1] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 10000, premium = false, vocations = {1, 5}, special = true, source = 0},
        ["Executioner's Throw"] = {id = 261, name = "Executioner's Throw", words = 'exori amp kor', type = 'Instant', level = 300, mana = 225, soul = 0, maglevel = 0, icon = '', clientId = 152, group = {[1] = 2000}, needTarget = true, parameter = false, range = 5, exhaustion = 18000, premium = true, vocations = {4, 8}, special = true, source = 0},
        ['Ice Burst'] = {id = 262, name = 'Ice Burst', words = 'exevo ulus frigo', type = 'Instant', level = 300, mana = 230, soul = 0, maglevel = 0, icon = '', clientId = 153, group = {[1] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 22000, premium = true, vocations = {2, 6}, special = true, source = 0},
        ['Terra Burst'] = {id = 263, name = 'Terra Burst', words = 'exevo ulus tera', type = 'Instant', level = 300, mana = 230, soul = 0, maglevel = 0, icon = '', clientId = 154, group = {[1] = 2000}, needTarget = false, parameter = false, range = -1, exhaustion = 22000, premium = true, vocations = {2, 6}, special = true, source = 0},
        ['Avatar of Steel'] = {id = 264, name = 'Avatar of Steel', words = 'uteta res eq', type = 'Instant', level = 300, mana = 800, soul = 0, maglevel = 0, icon = '', clientId = 148, group = {[3] = 2000}, needTarget = false, parameter = true, range = -1, exhaustion = 7200000, premium = true, vocations = {4, 8}, special = true, source = 0},
        ['Avatar of Light'] = {id = 265, name = 'Avatar of Light', words = 'uteta res sac', type = 'Instant', level = 300, mana = 1500, soul = 0, maglevel = 0, icon = '', clientId = 150, group = {[3] = 2000}, needTarget = false, parameter = true, range = -1, exhaustion = 7200000, premium = true, vocations = {3, 7}, special = true, source = 0},
        ['Avatar of Storm'] = {id = 266, name = 'Avatar of Storm', words = 'uteta res ven', type = 'Instant', level = 300, mana = 2200, soul = 0, maglevel = 0, icon = '', clientId = 151, group = {[3] = 2000}, needTarget = false, parameter = true, range = -1, exhaustion = 7200000, premium = true, vocations = {1, 5}, special = true, source = 0},
        ['Avatar of Nature'] = {id = 267, name = 'Avatar of Nature', words = 'uteta res dru', type = 'Instant', level = 300, mana = 2200, soul = 0, maglevel = 0, icon = '', clientId = 149, group = {[3] = 2000}, needTarget = false, parameter = true, range = -1, exhaustion = 7200000, premium = true, vocations = {2, 6}, special = true, source = 0},
        ['Divine Empowerment'] = {id = 268, name = 'Divine Empowerment', words = 'utevo grav san', type = 'Instant', level = 300, mana = 500, soul = 0, maglevel = 0, icon = '', clientId = 158, group = {[3] = 2000}, needTarget = false, parameter = false, range = 7, exhaustion = 32000, premium = true, vocations = {3, 7}, special = true, source = 0},
        -- 269 -> 272?
        ['Spirit Mend'] = { id = 273, name = 'Spirit Mend', words = 'exura gran tio', type = 'Instant', level = 80, mana = 210, soul = 0, maglevel = 0, icon = '', clientId = 161, group = { [2] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 1000, premium = true, vocations = {9, 10}, special = false, source = 0 },
        ['Virtue of Harmony'] = { id = 274, name = 'Virtue of Harmony', words = 'utori virtu', type = 'Instant', level = 20, mana = 210, soul = 0, maglevel = 0, icon = '', clientId = 162, group = { [3] = 2000 }, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {9, 10}, special = false, source = 0, },
        ['Virtue of Justice'] = { id = 275, name = 'Virtue of Justice', words = 'utito virtu', type = 'Instant', level = 20, mana = 210, soul = 0, maglevel = 0, icon = '', clientId = 163, group = { [3] = 2000 }, needTarget = false, parameter = false, range = -1, exhaustion = 10000, premium = false, vocations = {9, 10}, special = false, source = 0, }, 
        ['Virtue of Sustain'] = { id = 276, name = 'Virtue of Sustain', words = 'utura tio', type = 'Instant', level = 20, mana = 210, soul = 0, maglevel = 0, icon = '', clientId = 164, group = { [3] = 2000 }, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {9, 10}, special = false, source = 0, },
        ['Mentor Other'] = { id = 277, name = 'Mentor Other', words = 'uteta tio', type = 'Instant', level = 150, mana = 110, soul = 0, maglevel = 0, icon = '', clientId = 165, group = { [3] = 2000 }, needTarget = true, parameter = true, range = -1, exhaustion = 2000, premium = false, vocations = {9, 10}, special = false, source = 0, }, 
        ['Enlighten Party'] = { id = 278, name = 'Enlighten Party', words = 'utevo mas sio', type = 'Instant', level = 32, mana = 75, soul = 0, maglevel = 0, icon = '', clientId = 166, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 300000, premium = false, vocations = {9, 10}, special = false, source = 0, }, 
        ['Focus Harmony'] = { id = 279, name = 'Focus Harmony', words = 'utevo nia', type = 'Instant', level = 275, mana = 500, soul = 0, maglevel = 0, icon = '', clientId = 167, group = { [3] = 2000 }, needTarget = false, parameter = false, range = -1, exhaustion = 120000, premium = false, vocations = {9, 10}, special = false, source = 0, }, 
        ['Balanced Brawl'] = { id = 280, name = 'Balanced Brawl', words = 'exori mas res', type = 'Instant', level = 175, mana = 80, soul = 0, maglevel = 0, icon = '', clientId = 168, group = { [3] = 2000 }, needTarget = false, parameter = false, range = -1, exhaustion = 10000, premium = true, vocations = {9, 10}, special = false, source = 0, }, 
        ['Focus Serenity'] = { id = 281, name = 'Focus Serenity', words = 'utamo tio', type = 'Instant', level = 150, mana = 500, soul = 0, maglevel = 0, icon = '', clientId = 169, group = { [3] = 2000 }, needTarget = false, parameter = false, range = -1, exhaustion = 600000, premium = false, vocations = {9, 10}, special = false, source = 0, },
        ['Summon Monk Familiar'] = { id = 282, name = 'Monk Familiar', words = 'utevo gran res tio', type = 'Instant', level = 200, mana = 1500, soul = 0, maglevel = 0, icon = '', clientId = 170, group = { [3] = 2000 }, needTarget = false, parameter = false, range = -1, exhaustion = 0, premium = false, vocations = {9, 10}, special = false, source = 0, },
        ['Avatar of Balance'] = { id = 283, name = 'Avatar of Balance', words = 'uteta res tio', type = 'Instant', level = 300, mana = 1200, soul = 0, maglevel = 0, icon = '', clientId = 171, group = { [3] = 2000 }, needTarget = false, parameter = false, range = -1, exhaustion = 7200000, premium = false, vocations = {9, 10}, special = false, source = 0, },
        ['Swift Jab'] = { id = 284, name = 'Swift Jab', words = 'exori infir pug', type = 'Instant', level = 1, mana = 3, soul = 0, maglevel = 0, icon = '', clientId = 172, group = { [1] = 2000 }, needTarget = true, parameter = false, range = 1, exhaustion = 2000, premium = false, vocations = {9, 10}, special = false, source = 0, },
        ['Double Jab'] = { id = 285, name = 'Double Jab', words = 'exori pug', type = 'Instant', level = 14, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 173, group = { [1] = 2000 }, needTarget = true, parameter = false, range = 1, exhaustion = 4000, premium = false, vocations = {9, 10}, special = false, source = 0, }, 
        ['Forceful Uppercut'] = { id = 286, name = 'Forceful Uppercut', words = 'exori gran pug', type = 'Instant', level = 110, mana = 325, soul = 0, maglevel = 0, icon = '', clientId = 174, group = { [1] = 2000 }, needTarget = true, parameter = false, range = 1, exhaustion = 40000, premium = true, vocations = {9, 10}, special = false, source = 0, },
        ['Flurry of Blows'] = { id = 287, name = 'Flurry of Blows', words = 'exori mas pug', type = 'Instant', level = 35, mana = 110, soul = 0, maglevel = 0, icon = '', clientId = 175, group = { [1] = 2000 }, needTarget = false, parameter = false, range = -1, exhaustion = 4000, premium = true, vocations = {9, 10}, special = false, source = 0, },
        ['Chained Penance'] = { id = 288, name = 'Chained Penance', words = 'exori med pug', type = 'Instant', level = 70, mana = 180, soul = 0, maglevel = 0, icon = '', clientId = 176, group = { [1] = 2000 }, needTarget = false, parameter = false, range = -1, exhaustion = 4000, premium = true, vocations = {9, 10}, special = false, source = 0, },
        ['Greater Flurry of Blows'] = { id = 289, name = 'Greater Flurry of Blows', words = 'exori gran mas pug', type = 'Instant', level = 90, mana = 300, soul = 0, maglevel = 0, icon = '', clientId = 177, group = { [1] = 2000 }, needTarget = false, parameter = false, range = -1, exhaustion = 10000, premium = true, vocations = {9, 10}, special = false, source = 0, },
        ['Mystic Repulse'] = { id = 290, name = 'Mystic Repulse', words = 'exori amp pug', type = 'Instant', level = 30, mana = 150, soul = 0, maglevel = 0, icon = '', clientId = 178, group = { [1] = 2000 }, needTarget = true, parameter = false, range = 7, exhaustion = 14000, premium = true, vocations = {9, 10}, special = false, source = 0, },
        ['Tiger Clash'] = { id = 291, name = 'Tiger Clash', words = 'exori infir nia', type = 'Instant', level = 1, mana = 18, soul = 0, maglevel = 0, icon = '', clientId = 179, group = { [1] = 2000 }, needTarget = true, parameter = false, range = 1, exhaustion = 8000, premium = false, vocations = {9, 10}, special = false, source = 0, },
        ['Greater Tiger Clash'] = { id = 292, name = 'Greater Tiger Clash', words = 'exori nia', type = 'Instant', level = 18, mana = 50, soul = 0, maglevel = 0, icon = '', clientId = 180, group = { [1] = 2000 }, needTarget = true, parameter = false, range = 1, exhaustion = 8000, premium = true, vocations = {9, 10}, special = false, source = 0, },
        ['Devastating Knockout'] = { id = 293, name = 'Devastating Knockout', words = 'exori gran nia', type = 'Instant', level = 125, mana = 210, soul = 0, maglevel = 0, icon = '', clientId = 181, group = { [1] = 2000 }, needTarget = true, parameter = false, range = 1, exhaustion = 24000, premium = true, vocations = {9, 10}, special = false, source = 0, },
        ['Sweeping Takedown'] = { id = 294, name = 'Sweeping Takedown', words = 'exori mas nia', type = 'Instant', level = 60, mana = 195, soul = 0, maglevel = 0, icon = '', clientId = 182, group = { [1] = 2000 }, needTarget = false, parameter = false, range = -1, exhaustion = 8000, premium = true, vocations = {9, 10}, special = false, source = 0, },
        ['Spiritual Outburst'] = { id = 295, name = 'Spiritual Outburst', words = 'exori gran mas nia', type = 'Instant', level = 300, mana = 425, soul = 0, maglevel = 0, icon = '', clientId = 183, group = { [1] = 2000 }, needTarget = false, parameter = false, range = -1, exhaustion = 60000, premium = true, vocations = {9, 10}, special = false, source = 0, },
        ['Mass Spirit Mend'] = { id = 296, name = 'Mass Spirit Mend', words = 'exura mas nia', type = 'Instant', level = 150, mana = 250, soul = 0, maglevel = 0, icon = '', clientId = 184, group = { [2] = 2000 }, needTarget = false, parameter = false, range = -1, exhaustion = 8000, premium = true, vocations = {9, 10}, special = false, source = 0, },
        ['Restore Balance'] = { id = 297, name = 'Restore Balance', words = 'exura tio sio', type = 'Instant', level = 18, mana = 120, soul = 0, maglevel = 0, icon = '', clientId = 185, group = { [2] = 1000 }, needTarget = true, parameter = true, range = -1, exhaustion = 2000, premium = true, vocations = {9, 10}, special = false, source = 0, },
    }
}

-- OT-MMO: solo las habilidades de nuestras clases (server/scripts/clases/*.lua). Reemplaza la lista de Tibia.
-- id = id del hechizo en el servidor (cooldowns); clientId = posición en la tira de iconos propios.
-- vocations: ids promovidos que usa translateVocation (Guardian=Knight 4->8, Druida 2->6, Hechicero 1->5, Cazador=Paladin 3->7).
SpellInfo.Default = {
    ['Golpe Aturdidor'] = { id = 61, name = 'Golpe Aturdidor', words = 'golpe aturdidor', type = 'Instant', level = 1, mana = 15, soul = 0, maglevel = 0, icon = '', clientId = 0, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 1, exhaustion = 8000, premium = false, vocations = {4, 8}, special = false, source = 0 },
    ['Provocación'] = { id = 93, name = 'Provocación', words = 'provocar', type = 'Instant', level = 1, mana = 10, soul = 0, maglevel = 0, icon = '', clientId = 1, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 8000, premium = false, vocations = {4, 8}, special = false, source = 0 },
    ['Muro de Escudos'] = { id = 132, name = 'Muro de Escudos', words = 'muro de escudos', type = 'Instant', level = 1, mana = 20, soul = 0, maglevel = 0, icon = '', clientId = 2, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 20000, premium = false, vocations = {4, 8}, special = false, source = 0 },
    ['Curación Directa'] = { id = 84, name = 'Curación Directa', words = 'curar', type = 'Instant', level = 1, mana = 15, soul = 0, maglevel = 0, icon = '', clientId = 3, group = { [2] = 1000 }, needTarget = true, parameter = true, range = 4, exhaustion = 2000, premium = false, vocations = {2, 6}, special = false, source = 0 },
    ['Regeneración'] = { id = 160, name = 'Regeneración', words = 'regenerar', type = 'Instant', level = 1, mana = 25, soul = 0, maglevel = 0, icon = '', clientId = 4, group = { [2] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 10000, premium = false, vocations = {2, 6}, special = false, source = 0 },
    ['Raíces'] = { id = 113, name = 'Raíces', words = 'raices', type = 'Instant', level = 1, mana = 15, soul = 0, maglevel = 0, icon = '', clientId = 5, group = { [3] = 1000 }, needTarget = true, parameter = false, range = 4, exhaustion = 12000, premium = false, vocations = {2, 6}, special = false, source = 0 },
    ['Proyectil Arcano'] = { id = 88, name = 'Proyectil Arcano', words = 'proyectil arcano', type = 'Instant', level = 1, mana = 10, soul = 0, maglevel = 0, icon = '', clientId = 6, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 4, exhaustion = 2000, premium = false, vocations = {1, 5}, special = false, source = 0 },
    ['Nova de Hielo'] = { id = 118, name = 'Nova de Hielo', words = 'nova de hielo', type = 'Instant', level = 1, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 7, group = { [1] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 10000, premium = false, vocations = {1, 5}, special = false, source = 0 },
    ['Escudo Arcano'] = { id = 44, name = 'Escudo Arcano', words = 'escudo arcano', type = 'Instant', level = 1, mana = 25, soul = 0, maglevel = 0, icon = '', clientId = 8, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 30000, premium = false, vocations = {1, 5}, special = false, source = 0 },
    ['Disparo Certero'] = { id = 111, name = 'Disparo Certero', words = 'disparo certero', type = 'Instant', level = 1, mana = 10, soul = 0, maglevel = 0, icon = '', clientId = 9, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 6, exhaustion = 2000, premium = false, vocations = {3, 7}, special = false, source = 0 },
    ['Lluvia de Flechas'] = { id = 124, name = 'Lluvia de Flechas', words = 'lluvia de flechas', type = 'Instant', level = 1, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 10, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 6, exhaustion = 10000, premium = false, vocations = {3, 7}, special = false, source = 0 },
    ['Montar'] = { id = 212, name = 'Montar', words = 'montar', type = 'Instant', level = 10, mana = 0, soul = 0, maglevel = 0, icon = '', clientId = 23, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 1000, premium = false, vocations = {1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14}, special = false, source = 0 },
    ['Crear Flechas'] = { id = 211, name = 'Crear Flechas', words = 'crear flechas', type = 'Instant', level = 1, mana = 40, soul = 0, maglevel = 0, icon = '', clientId = 22, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {3, 7}, special = false, source = 0 },
    ['Llamar al Lobo'] = { id = 194, name = 'Llamar al Lobo', words = 'llamar lobo', type = 'Instant', level = 1, mana = 40, soul = 0, maglevel = 0, icon = '', clientId = 11, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 20000, premium = false, vocations = {3, 7}, special = false, source = 0 },
    -- Habilidades propias de las ramas de talentos (server/scripts/talentos/firmas.lua; se aprenden al elegir rama).
    ['Golpe de Escudo'] = { id = 201, name = 'Golpe de Escudo', words = 'golpe de escudo', type = 'Instant', level = 10, mana = 15, soul = 0, maglevel = 0, icon = '', clientId = 12, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 1, exhaustion = 6000, premium = false, vocations = {4, 8}, special = false, source = 0 },
    ['Tajo Sangriento'] = { id = 202, name = 'Tajo Sangriento', words = 'tajo sangriento', type = 'Instant', level = 10, mana = 15, soul = 0, maglevel = 0, icon = '', clientId = 13, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 1, exhaustion = 6000, premium = false, vocations = {4, 8}, special = false, source = 0 },
    ['Orden de Caza'] = { id = 203, name = 'Orden de Caza', words = 'orden de caza', type = 'Instant', level = 10, mana = 15, soul = 0, maglevel = 0, icon = '', clientId = 14, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 7, exhaustion = 6000, premium = false, vocations = {3, 7}, special = false, source = 0 },
    ['Tiro Tensado'] = { id = 204, name = 'Tiro Tensado', words = 'tiro tensado', type = 'Instant', level = 10, mana = 20, soul = 0, maglevel = 0, icon = '', clientId = 15, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 7, exhaustion = 8000, premium = false, vocations = {3, 7}, special = false, source = 0 },
    ['Floración'] = { id = 205, name = 'Floración', words = 'floracion', type = 'Instant', level = 10, mana = 20, soul = 0, maglevel = 0, icon = '', clientId = 16, group = { [2] = 1000 }, needTarget = false, parameter = true, range = 5, exhaustion = 4000, premium = false, vocations = {2, 6}, special = false, source = 0 },
    ['Corteza Protectora'] = { id = 206, name = 'Corteza Protectora', words = 'corteza protectora', type = 'Instant', level = 10, mana = 20, soul = 0, maglevel = 0, icon = '', clientId = 17, group = { [3] = 1000 }, needTarget = false, parameter = true, range = 5, exhaustion = 6000, premium = false, vocations = {2, 6}, special = false, source = 0 },
    ['Furia del Cielo'] = { id = 207, name = 'Furia del Cielo', words = 'furia del cielo', type = 'Instant', level = 10, mana = 20, soul = 0, maglevel = 0, icon = '', clientId = 18, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 5, exhaustion = 3000, premium = false, vocations = {2, 6}, special = false, source = 0 },
    ['Bola de Fuego'] = { id = 208, name = 'Bola de Fuego', words = 'bola de fuego', type = 'Instant', level = 10, mana = 20, soul = 0, maglevel = 0, icon = '', clientId = 19, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 5, exhaustion = 4000, premium = false, vocations = {1, 5}, special = false, source = 0 },
    ['Lanza de Escarcha'] = { id = 209, name = 'Lanza de Escarcha', words = 'lanza de escarcha', type = 'Instant', level = 10, mana = 20, soul = 0, maglevel = 0, icon = '', clientId = 20, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 5, exhaustion = 3000, premium = false, vocations = {1, 5}, special = false, source = 0 },
    ['Descarga Arcana'] = { id = 210, name = 'Descarga Arcana', words = 'descarga arcana', type = 'Instant', level = 10, mana = 15, soul = 0, maglevel = 0, icon = '', clientId = 21, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 5, exhaustion = 2000, premium = false, vocations = {1, 5}, special = false, source = 0 },
    -- OT-MMO: el Brujo (vocación 11; server/scripts/clases/brujo.lua). 213-215 son las firmas de sus ramas.
    ['Saeta de Ceniza'] = { id = 216, name = 'Saeta de Ceniza', words = 'saeta de ceniza', type = 'Instant', level = 1, mana = 15, soul = 0, maglevel = 0, icon = '', clientId = 24, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 5, exhaustion = 2000, premium = false, vocations = {11}, special = false, source = 0 },
    ['Marca de Ceniza'] = { id = 217, name = 'Marca de Ceniza', words = 'marca de ceniza', type = 'Instant', level = 1, mana = 20, soul = 0, maglevel = 0, icon = '', clientId = 25, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 5, exhaustion = 6000, premium = false, vocations = {11}, special = false, source = 0 },
    ['Beber Aliento'] = { id = 218, name = 'Beber Aliento', words = 'beber aliento', type = 'Instant', level = 1, mana = 20, soul = 0, maglevel = 0, icon = '', clientId = 26, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 4, exhaustion = 8000, premium = false, vocations = {11}, special = false, source = 0 },
    ['Tributo Gris'] = { id = 219, name = 'Tributo Gris', words = 'tributo gris', type = 'Instant', level = 1, mana = 0, soul = 0, maglevel = 0, icon = '', clientId = 27, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 15000, premium = false, vocations = {11}, special = false, source = 0 },
    ['Llamar al Tizón'] = { id = 220, name = 'Llamar al Tizón', words = 'llamar al tizon', type = 'Instant', level = 1, mana = 40, soul = 0, maglevel = 0, icon = '', clientId = 28, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 20000, premium = false, vocations = {11}, special = false, source = 0 },
    ['Visión del Pozo'] = { id = 221, name = 'Visión del Pozo', words = 'vision del pozo', type = 'Instant', level = 1, mana = 25, soul = 0, maglevel = 0, icon = '', clientId = 29, group = { [3] = 1000 }, needTarget = true, parameter = false, range = 4, exhaustion = 20000, premium = false, vocations = {11}, special = false, source = 0 },
    ['Peste Gris'] = { id = 213, name = 'Peste Gris', words = 'peste gris', type = 'Instant', level = 10, mana = 25, soul = 0, maglevel = 0, icon = '', clientId = 30, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 5, exhaustion = 8000, premium = false, vocations = {11}, special = false, source = 0 },
    ['Llamar al Carcelero'] = { id = 214, name = 'Llamar al Carcelero', words = 'llamar al carcelero', type = 'Instant', level = 10, mana = 50, soul = 0, maglevel = 0, icon = '', clientId = 31, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 30000, premium = false, vocations = {11}, special = false, source = 0 },
    ['Erupción del Pozo'] = { id = 215, name = 'Erupción del Pozo', words = 'erupcion del pozo', type = 'Instant', level = 10, mana = 35, soul = 0, maglevel = 0, icon = '', clientId = 32, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 5, exhaustion = 10000, premium = false, vocations = {11}, special = false, source = 0 },
    -- OT-MMO 23-oct: Guardián y Cazador de nivel 15-100 (maestro de clase; server/scripts/clases/maestro_precios.lua)
    -- y las ramas Centinela y Trampero (server/scripts/talentos/ramas_nuevas.lua). maestro = se compra con Corvo;
    -- rama = de rama de talentos; talento = activa del árbol (se gana con el punto); reemplaza = versión «Gran».
    ['Grito de Guerra'] = { id = 224, name = 'Grito de Guerra', words = 'grito de guerra', type = 'Instant', level = 15, mana = 25, soul = 0, maglevel = 0, icon = '', clientId = 33, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 15000, premium = false, vocations = {4, 8}, special = false, source = 0, maestro = true },
    ['Embestida'] = { id = 225, name = 'Embestida', words = 'embestida', type = 'Instant', level = 20, mana = 20, soul = 0, maglevel = 0, icon = '', clientId = 34, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 5, exhaustion = 15000, premium = false, vocations = {4, 8}, special = false, source = 0, maestro = true },
    ['Interponerse'] = { id = 226, name = 'Interponerse', words = 'interponerse', type = 'Instant', level = 25, mana = 20, soul = 0, maglevel = 0, icon = '', clientId = 35, group = { [3] = 1000 }, needTarget = true, parameter = true, range = 5, exhaustion = 25000, premium = false, vocations = {4, 8}, special = false, source = 0, maestro = true },
    ['Gran Golpe Aturdidor'] = { id = 227, name = 'Gran Golpe Aturdidor', words = 'gran golpe aturdidor', type = 'Instant', level = 30, mana = 20, soul = 0, maglevel = 0, icon = '', clientId = 36, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 1, exhaustion = 12000, premium = false, vocations = {4, 8}, special = false, source = 0, maestro = true, reemplaza = 'Golpe Aturdidor' },
    ['Cadena'] = { id = 228, name = 'Cadena', words = 'lanzar cadena', type = 'Instant', level = 40, mana = 25, soul = 0, maglevel = 0, icon = '', clientId = 37, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 6, exhaustion = 15000, premium = false, vocations = {4, 8}, special = false, source = 0, maestro = true },
    ['Pisotón'] = { id = 229, name = 'Pisotón', words = 'pisoton', type = 'Instant', level = 50, mana = 35, soul = 0, maglevel = 0, icon = '', clientId = 38, group = { [1] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 20000, premium = false, vocations = {4, 8}, special = false, source = 0, maestro = true },
    ['Desafío'] = { id = 230, name = 'Desafío', words = 'desafio', type = 'Instant', level = 60, mana = 40, soul = 0, maglevel = 0, icon = '', clientId = 39, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 45000, premium = false, vocations = {4, 8}, special = false, source = 0, maestro = true },
    ['Remolino de Cadenas'] = { id = 231, name = 'Remolino de Cadenas', words = 'remolino de cadenas', type = 'Instant', level = 80, mana = 50, soul = 0, maglevel = 0, icon = '', clientId = 40, group = { [1] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 40000, premium = false, vocations = {4, 8}, special = false, source = 0, maestro = true },
    ['Último Bastión'] = { id = 232, name = 'Último Bastión', words = 'ultimo bastion', type = 'Instant', level = 100, mana = 60, soul = 0, maglevel = 0, icon = '', clientId = 41, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 180000, premium = false, vocations = {4, 8}, special = false, source = 0, maestro = true },
    ['Salto Atrás'] = { id = 233, name = 'Salto Atrás', words = 'salto atras', type = 'Instant', level = 15, mana = 15, soul = 0, maglevel = 0, icon = '', clientId = 42, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 12000, premium = false, vocations = {3, 7}, special = false, source = 0, maestro = true },
    ['Marca del Cazador'] = { id = 234, name = 'Marca del Cazador', words = 'marca del cazador', type = 'Instant', level = 20, mana = 15, soul = 0, maglevel = 0, icon = '', clientId = 43, group = { [3] = 1000 }, needTarget = true, parameter = false, range = 7, exhaustion = 15000, premium = false, vocations = {3, 7}, special = false, source = 0, maestro = true },
    ['Disparo Conmocionante'] = { id = 235, name = 'Disparo Conmocionante', words = 'disparo conmocionante', type = 'Instant', level = 25, mana = 20, soul = 0, maglevel = 0, icon = '', clientId = 44, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 6, exhaustion = 10000, premium = false, vocations = {3, 7}, special = false, source = 0, maestro = true },
    ['Gran Disparo Certero'] = { id = 236, name = 'Gran Disparo Certero', words = 'gran disparo certero', type = 'Instant', level = 30, mana = 15, soul = 0, maglevel = 0, icon = '', clientId = 45, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 6, exhaustion = 2000, premium = false, vocations = {3, 7}, special = false, source = 0, maestro = true, reemplaza = 'Disparo Certero' },
    ['Disparo Múltiple'] = { id = 237, name = 'Disparo Múltiple', words = 'disparo multiple', type = 'Instant', level = 40, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 46, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 6, exhaustion = 8000, premium = false, vocations = {3, 7}, special = false, source = 0, maestro = true },
    ['Flecha Envenenada'] = { id = 238, name = 'Flecha Envenenada', words = 'flecha envenenada', type = 'Instant', level = 50, mana = 25, soul = 0, maglevel = 0, icon = '', clientId = 47, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 6, exhaustion = 10000, premium = false, vocations = {3, 7}, special = false, source = 0, maestro = true },
    ['Ojo de Halcón'] = { id = 239, name = 'Ojo de Halcón', words = 'ojo de halcon', type = 'Instant', level = 60, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 48, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 60000, premium = false, vocations = {3, 7}, special = false, source = 0, maestro = true },
    ['Andanada'] = { id = 240, name = 'Andanada', words = 'andanada', type = 'Instant', level = 80, mana = 50, soul = 0, maglevel = 0, icon = '', clientId = 49, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 6, exhaustion = 25000, premium = false, vocations = {3, 7}, special = false, source = 0, maestro = true },
    ['Flecha del Último Faro'] = { id = 241, name = 'Flecha del Último Faro', words = 'flecha del ultimo faro', type = 'Instant', level = 100, mana = 80, soul = 0, maglevel = 0, icon = '', clientId = 50, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 7, exhaustion = 120000, premium = false, vocations = {3, 7}, special = false, source = 0, maestro = true },
    ['Escudo Lanzado'] = { id = 222, name = 'Escudo Lanzado', words = 'escudo lanzado', type = 'Instant', level = 10, mana = 15, soul = 0, maglevel = 0, icon = '', clientId = 51, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 5, exhaustion = 8000, premium = false, vocations = {4, 8}, special = false, source = 0, rama = true },
    ['Trampa de Cepo'] = { id = 223, name = 'Trampa de Cepo', words = 'trampa de cepo', type = 'Instant', level = 10, mana = 15, soul = 0, maglevel = 0, icon = '', clientId = 52, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 10000, premium = false, vocations = {3, 7}, special = false, source = 0, rama = true },
    ['Muro de Contención'] = { id = 242, name = 'Muro de Contención', words = 'muro de contencion', type = 'Instant', level = 10, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 53, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 20000, premium = false, vocations = {4, 8}, special = false, source = 0, rama = true, talento = true },
    ['Grilletes'] = { id = 243, name = 'Grilletes', words = 'grilletes', type = 'Instant', level = 10, mana = 35, soul = 0, maglevel = 0, icon = '', clientId = 54, group = { [1] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 25000, premium = false, vocations = {4, 8}, special = false, source = 0, rama = true, talento = true },
    ['Zona Prohibida'] = { id = 244, name = 'Zona Prohibida', words = 'zona prohibida', type = 'Instant', level = 10, mana = 50, soul = 0, maglevel = 0, icon = '', clientId = 55, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 60000, premium = false, vocations = {4, 8}, special = false, source = 0, rama = true, talento = true },
    ['Trampa Explosiva'] = { id = 245, name = 'Trampa Explosiva', words = 'trampa explosiva', type = 'Instant', level = 10, mana = 25, soul = 0, maglevel = 0, icon = '', clientId = 56, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 12000, premium = false, vocations = {3, 7}, special = false, source = 0, rama = true, talento = true },
    ['Red'] = { id = 246, name = 'Red', words = 'lanzar red', type = 'Instant', level = 10, mana = 25, soul = 0, maglevel = 0, icon = '', clientId = 57, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 6, exhaustion = 15000, premium = false, vocations = {3, 7}, special = false, source = 0, rama = true, talento = true },
    ['Campo de Trampas'] = { id = 247, name = 'Campo de Trampas', words = 'campo de trampas', type = 'Instant', level = 10, mana = 50, soul = 0, maglevel = 0, icon = '', clientId = 58, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 45000, premium = false, vocations = {3, 7}, special = false, source = 0, rama = true, talento = true },
    -- OT-MMO 23-oct (tanda 2): Druida, Brujo y Hechicero de nivel 5-100 (maestro de clase: server/scripts/clases/
    -- maestro_precios.lua), la Prisa de las 5 clases (clases/prisa.lua), las activas de las ramas mágicas (filas 4/5/7)
    -- y Salva Implacable (Puntería, antes «Andanada»).
    ['Alimento Silvestre'] = { id = 248, name = 'Alimento Silvestre', words = 'alimento silvestre', type = 'Instant', level = 5, mana = 10, soul = 0, maglevel = 0, icon = '', clientId = 59, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {2, 6}, special = false, source = 0, maestro = true },
    ['Semilla de Vida'] = { id = 249, name = 'Semilla de Vida', words = 'semilla de vida', type = 'Instant', level = 15, mana = 25, soul = 0, maglevel = 0, icon = '', clientId = 60, group = { [2] = 1000 }, needTarget = false, parameter = true, range = 7, exhaustion = 15000, premium = false, vocations = {2, 6}, special = false, source = 0, maestro = true },
    ['Círculo de Sanación'] = { id = 250, name = 'Círculo de Sanación', words = 'circulo de sanacion', type = 'Instant', level = 20, mana = 40, soul = 0, maglevel = 0, icon = '', clientId = 61, group = { [2] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 10000, premium = false, vocations = {2, 6}, special = false, source = 0, maestro = true },
    ['Purificar'] = { id = 251, name = 'Purificar', words = 'purificar', type = 'Instant', level = 25, mana = 15, soul = 0, maglevel = 0, icon = '', clientId = 62, group = { [3] = 1000 }, needTarget = false, parameter = true, range = 7, exhaustion = 8000, premium = false, vocations = {2, 6}, special = false, source = 0, maestro = true },
    ['Gran Curación'] = { id = 252, name = 'Gran Curación', words = 'gran curacion', type = 'Instant', level = 30, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 63, group = { [2] = 1000 }, needTarget = true, parameter = true, range = 4, exhaustion = 2000, premium = false, vocations = {2, 6}, special = false, source = 0, maestro = true, reemplaza = 'Curación Directa' },
    ['Enlace Vital'] = { id = 253, name = 'Enlace Vital', words = 'enlace vital', type = 'Instant', level = 40, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 64, group = { [2] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 30000, premium = false, vocations = {2, 6}, special = false, source = 0, maestro = true },
    ['Brote'] = { id = 254, name = 'Brote', words = 'brote', type = 'Instant', level = 50, mana = 35, soul = 0, maglevel = 0, icon = '', clientId = 65, group = { [2] = 1000 }, needTarget = false, parameter = true, range = 7, exhaustion = 6000, premium = false, vocations = {2, 6}, special = false, source = 0, maestro = true },
    ['Revivir'] = { id = 255, name = 'Revivir', words = 'revivir', type = 'Instant', level = 60, mana = 60, soul = 0, maglevel = 0, icon = '', clientId = 66, group = { [3] = 1000 }, needTarget = false, parameter = true, range = -1, exhaustion = 600000, premium = false, vocations = {2, 6}, special = false, source = 0, maestro = true },
    ['Arboleda'] = { id = 256, name = 'Arboleda', words = 'arboleda', type = 'Instant', level = 70, mana = 50, soul = 0, maglevel = 0, icon = '', clientId = 67, group = { [2] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 30000, premium = false, vocations = {2, 6}, special = false, source = 0, maestro = true },
    ['Escudo de Savia'] = { id = 257, name = 'Escudo de Savia', words = 'escudo de savia', type = 'Instant', level = 80, mana = 40, soul = 0, maglevel = 0, icon = '', clientId = 68, group = { [3] = 1000 }, needTarget = false, parameter = true, range = 7, exhaustion = 20000, premium = false, vocations = {2, 6}, special = false, source = 0, maestro = true },
    ['Renacer'] = { id = 258, name = 'Renacer', words = 'renacer', type = 'Instant', level = 90, mana = 70, soul = 0, maglevel = 0, icon = '', clientId = 69, group = { [3] = 1000 }, needTarget = false, parameter = true, range = 7, exhaustion = 180000, premium = false, vocations = {2, 6}, special = false, source = 0, maestro = true },
    ['Bendición del Bosque'] = { id = 259, name = 'Bendición del Bosque', words = 'bendicion del bosque', type = 'Instant', level = 100, mana = 0, soul = 0, maglevel = 0, icon = '', clientId = 70, group = { [2] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 180000, premium = false, vocations = {2, 6}, special = false, source = 0, maestro = true },
    ['Maldición de Debilidad'] = { id = 260, name = 'Maldición de Debilidad', words = 'maldicion de debilidad', type = 'Instant', level = 15, mana = 20, soul = 0, maglevel = 0, icon = '', clientId = 71, group = { [3] = 1000 }, needTarget = true, parameter = false, range = 5, exhaustion = 15000, premium = false, vocations = {11}, special = false, source = 0, maestro = true },
    ['Miedo'] = { id = 261, name = 'Miedo', words = 'miedo', type = 'Instant', level = 20, mana = 25, soul = 0, maglevel = 0, icon = '', clientId = 72, group = { [3] = 1000 }, needTarget = true, parameter = false, range = 5, exhaustion = 25000, premium = false, vocations = {11}, special = false, source = 0, maestro = true },
    ['Ceniza Contagiosa'] = { id = 262, name = 'Ceniza Contagiosa', words = 'ceniza contagiosa', type = 'Instant', level = 25, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 73, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 5, exhaustion = 12000, premium = false, vocations = {11}, special = false, source = 0, maestro = true },
    ['Gran Saeta de Ceniza'] = { id = 263, name = 'Gran Saeta de Ceniza', words = 'gran saeta de ceniza', type = 'Instant', level = 30, mana = 22, soul = 0, maglevel = 0, icon = '', clientId = 74, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 5, exhaustion = 2000, premium = false, vocations = {11}, special = false, source = 0, maestro = true, reemplaza = 'Saeta de Ceniza' },
    ['Pacto de Sangre'] = { id = 264, name = 'Pacto de Sangre', words = 'pacto de sangre', type = 'Instant', level = 40, mana = 0, soul = 0, maglevel = 0, icon = '', clientId = 75, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 60000, premium = false, vocations = {11}, special = false, source = 0, maestro = true },
    ['Maldición de Lentitud'] = { id = 265, name = 'Maldición de Lentitud', words = 'maldicion de lentitud', type = 'Instant', level = 50, mana = 35, soul = 0, maglevel = 0, icon = '', clientId = 76, group = { [3] = 1000 }, needTarget = true, parameter = false, range = 5, exhaustion = 20000, premium = false, vocations = {11}, special = false, source = 0, maestro = true },
    ['Puerta del Pozo'] = { id = 266, name = 'Puerta del Pozo', words = 'puerta del pozo', type = 'Instant', level = 30, mana = 50, soul = 0, maglevel = 0, icon = '', clientId = 77, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 300000, premium = false, vocations = {11}, special = false, source = 0, maestro = true },
    ['Alma Encadenada'] = { id = 267, name = 'Alma Encadenada', words = 'alma encadenada', type = 'Instant', level = 70, mana = 40, soul = 0, maglevel = 0, icon = '', clientId = 78, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 5, exhaustion = 30000, premium = false, vocations = {11}, special = false, source = 0, maestro = true },
    ['Lluvia de Ceniza'] = { id = 268, name = 'Lluvia de Ceniza', words = 'lluvia de ceniza', type = 'Instant', level = 80, mana = 70, soul = 0, maglevel = 0, icon = '', clientId = 79, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 6, exhaustion = 25000, premium = false, vocations = {11}, special = false, source = 0, maestro = true },
    ['Drenaje Total'] = { id = 269, name = 'Drenaje Total', words = 'drenaje total', type = 'Instant', level = 90, mana = 60, soul = 0, maglevel = 0, icon = '', clientId = 80, group = { [1] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 45000, premium = false, vocations = {11}, special = false, source = 0, maestro = true },
    ['Despertar del Pozo'] = { id = 270, name = 'Despertar del Pozo', words = 'despertar del pozo', type = 'Instant', level = 100, mana = 0, soul = 0, maglevel = 0, icon = '', clientId = 81, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 180000, premium = false, vocations = {11}, special = false, source = 0, maestro = true },
    ['Luz Arcana'] = { id = 271, name = 'Luz Arcana', words = 'luz arcana', type = 'Instant', level = 5, mana = 10, soul = 0, maglevel = 0, icon = '', clientId = 82, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {1, 5}, special = false, source = 0, maestro = true },
    ['Chispa'] = { id = 272, name = 'Chispa', words = 'chispa', type = 'Instant', level = 8, mana = 8, soul = 0, maglevel = 0, icon = '', clientId = 83, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 5, exhaustion = 1000, premium = false, vocations = {1, 5}, special = false, source = 0, maestro = true },
    ['Muro de Fuego'] = { id = 273, name = 'Muro de Fuego', words = 'muro de fuego', type = 'Instant', level = 12, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 84, group = { [1] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 12000, premium = false, vocations = {1, 5}, special = false, source = 0, maestro = true },
    ['Parpadeo'] = { id = 274, name = 'Parpadeo', words = 'parpadeo', type = 'Instant', level = 15, mana = 20, soul = 0, maglevel = 0, icon = '', clientId = 85, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 15000, premium = false, vocations = {1, 5}, special = false, source = 0, maestro = true },
    ['Ralentizar'] = { id = 275, name = 'Ralentizar', words = 'ralentizar', type = 'Instant', level = 18, mana = 15, soul = 0, maglevel = 0, icon = '', clientId = 86, group = { [3] = 1000 }, needTarget = true, parameter = false, range = 6, exhaustion = 10000, premium = false, vocations = {1, 5}, special = false, source = 0, maestro = true },
    ['Esfera Inestable'] = { id = 276, name = 'Esfera Inestable', words = 'esfera inestable', type = 'Instant', level = 20, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 87, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 6, exhaustion = 10000, premium = false, vocations = {1, 5}, special = false, source = 0, maestro = true },
    ['Cadena de Rayos'] = { id = 277, name = 'Cadena de Rayos', words = 'cadena de rayos', type = 'Instant', level = 25, mana = 35, soul = 0, maglevel = 0, icon = '', clientId = 88, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 5, exhaustion = 10000, premium = false, vocations = {1, 5}, special = false, source = 0, maestro = true },
    ['Gran Proyectil Arcano'] = { id = 278, name = 'Gran Proyectil Arcano', words = 'gran proyectil arcano', type = 'Instant', level = 30, mana = 18, soul = 0, maglevel = 0, icon = '', clientId = 89, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 4, exhaustion = 2000, premium = false, vocations = {1, 5}, special = false, source = 0, maestro = true, reemplaza = 'Proyectil Arcano' },
    ['Silencio'] = { id = 279, name = 'Silencio', words = 'silencio', type = 'Instant', level = 35, mana = 25, soul = 0, maglevel = 0, icon = '', clientId = 90, group = { [3] = 1000 }, needTarget = true, parameter = false, range = 6, exhaustion = 25000, premium = false, vocations = {1, 5}, special = false, source = 0, maestro = true },
    ['Meteoro'] = { id = 280, name = 'Meteoro', words = 'meteoro', type = 'Instant', level = 40, mana = 60, soul = 0, maglevel = 0, icon = '', clientId = 91, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 6, exhaustion = 20000, premium = false, vocations = {1, 5}, special = false, source = 0, maestro = true },
    ['Polimorfia'] = { id = 281, name = 'Polimorfia', words = 'polimorfia', type = 'Instant', level = 45, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 92, group = { [3] = 1000 }, needTarget = true, parameter = false, range = 6, exhaustion = 30000, premium = false, vocations = {1, 5}, special = false, source = 0, maestro = true },
    ['Barrera de Maná'] = { id = 282, name = 'Barrera de Maná', words = 'barrera de mana', type = 'Instant', level = 50, mana = 40, soul = 0, maglevel = 0, icon = '', clientId = 93, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 60000, premium = false, vocations = {1, 5}, special = false, source = 0, maestro = true },
    ['Gran Nova de Hielo'] = { id = 283, name = 'Gran Nova de Hielo', words = 'gran nova de hielo', type = 'Instant', level = 60, mana = 45, soul = 0, maglevel = 0, icon = '', clientId = 94, group = { [1] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 12000, premium = false, vocations = {1, 5}, special = false, source = 0, maestro = true, reemplaza = 'Nova de Hielo' },
    ['Espejo'] = { id = 284, name = 'Espejo', words = 'espejo', type = 'Instant', level = 70, mana = 35, soul = 0, maglevel = 0, icon = '', clientId = 95, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 45000, premium = false, vocations = {1, 5}, special = false, source = 0, maestro = true },
    ['Tormenta Elemental'] = { id = 285, name = 'Tormenta Elemental', words = 'tormenta elemental', type = 'Instant', level = 80, mana = 80, soul = 0, maglevel = 0, icon = '', clientId = 96, group = { [1] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 30000, premium = false, vocations = {1, 5}, special = false, source = 0, maestro = true },
    ['Robo de Maná'] = { id = 286, name = 'Robo de Maná', words = 'robo de mana', type = 'Instant', level = 90, mana = 0, soul = 0, maglevel = 0, icon = '', clientId = 97, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 5, exhaustion = 30000, premium = false, vocations = {1, 5}, special = false, source = 0, maestro = true },
    ['Cataclismo'] = { id = 287, name = 'Cataclismo', words = 'cataclismo', type = 'Instant', level = 100, mana = 0, soul = 0, maglevel = 0, icon = '', clientId = 98, group = { [1] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 180000, premium = false, vocations = {1, 5}, special = false, source = 0, maestro = true },
    ['Prisa'] = { id = 288, name = 'Prisa', words = 'prisa', type = 'Instant', level = 20, mana = 40, soul = 0, maglevel = 0, icon = '', clientId = 99, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {4, 8}, special = false, source = 0, maestro = true },
    ['Paso del Ciervo'] = { id = 289, name = 'Paso del Ciervo', words = 'paso del ciervo', type = 'Instant', level = 20, mana = 60, soul = 0, maglevel = 0, icon = '', clientId = 100, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {2, 6}, special = false, source = 0, maestro = true },
    ['Salto del Ciervo'] = { id = 430, name = 'Salto del Ciervo', words = 'salto del ciervo', type = 'Instant', level = 15, mana = 20, soul = 0, maglevel = 0, icon = '', clientId = 100, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 25000, premium = false, vocations = {2, 6}, special = false, source = 0, maestro = true }, -- escape (PvP dinámico, 5-nov)
    ['Zancada del Pozo'] = { id = 290, name = 'Zancada del Pozo', words = 'zancada del pozo', type = 'Instant', level = 20, mana = 60, soul = 0, maglevel = 0, icon = '', clientId = 101, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {11}, special = false, source = 0, maestro = true },
    ['Paso Gris'] = { id = 431, name = 'Paso Gris', words = 'paso gris', type = 'Instant', level = 25, mana = 25, soul = 0, maglevel = 0, icon = '', clientId = 101, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 25000, premium = false, vocations = {11}, special = false, source = 0, maestro = true }, -- escape en combate (PvP dinámico, 6-nov)
    ['Prisa Arcana'] = { id = 291, name = 'Prisa Arcana', words = 'prisa arcana', type = 'Instant', level = 20, mana = 60, soul = 0, maglevel = 0, icon = '', clientId = 102, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {1, 5}, special = false, source = 0, maestro = true },
    ['Rocío'] = { id = 300, name = 'Rocío', words = 'rocio', type = 'Instant', level = 10, mana = 40, soul = 0, maglevel = 0, icon = '', clientId = 103, group = { [2] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 15000, premium = false, vocations = {2, 6}, special = false, source = 0, rama = true, talento = true },
    ['Sauce Llorón'] = { id = 301, name = 'Sauce Llorón', words = 'sauce lloron', type = 'Instant', level = 10, mana = 45, soul = 0, maglevel = 0, icon = '', clientId = 104, group = { [2] = 1000 }, needTarget = false, parameter = true, range = 5, exhaustion = 25000, premium = false, vocations = {2, 6}, special = false, source = 0, rama = true, talento = true },
    ['Primavera'] = { id = 302, name = 'Primavera', words = 'primavera', type = 'Instant', level = 10, mana = 70, soul = 0, maglevel = 0, icon = '', clientId = 105, group = { [2] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 120000, premium = false, vocations = {2, 6}, special = false, source = 0, rama = true, talento = true },
    ['Espinas'] = { id = 303, name = 'Espinas', words = 'espinas', type = 'Instant', level = 10, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 106, group = { [3] = 1000 }, needTarget = false, parameter = true, range = 5, exhaustion = 15000, premium = false, vocations = {2, 6}, special = false, source = 0, rama = true, talento = true },
    ['Piel de Roble'] = { id = 304, name = 'Piel de Roble', words = 'piel de roble', type = 'Instant', level = 10, mana = 40, soul = 0, maglevel = 0, icon = '', clientId = 107, group = { [3] = 1000 }, needTarget = false, parameter = true, range = 5, exhaustion = 30000, premium = false, vocations = {2, 6}, special = false, source = 0, rama = true, talento = true },
    ['Muralla Verde'] = { id = 305, name = 'Muralla Verde', words = 'muralla verde', type = 'Instant', level = 10, mana = 70, soul = 0, maglevel = 0, icon = '', clientId = 108, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 120000, premium = false, vocations = {2, 6}, special = false, source = 0, rama = true, talento = true },
    ['Rayo'] = { id = 306, name = 'Rayo', words = 'rayo', type = 'Instant', level = 10, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 109, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 5, exhaustion = 8000, premium = false, vocations = {2, 6}, special = false, source = 0, rama = true, talento = true },
    ['Granizo'] = { id = 307, name = 'Granizo', words = 'granizo', type = 'Instant', level = 10, mana = 40, soul = 0, maglevel = 0, icon = '', clientId = 110, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 5, exhaustion = 15000, premium = false, vocations = {2, 6}, special = false, source = 0, rama = true, talento = true },
    ['Huracán'] = { id = 308, name = 'Huracán', words = 'huracan', type = 'Instant', level = 10, mana = 70, soul = 0, maglevel = 0, icon = '', clientId = 111, group = { [1] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 90000, premium = false, vocations = {2, 6}, special = false, source = 0, rama = true, talento = true },
    ['Agonía'] = { id = 309, name = 'Agonía', words = 'agonia', type = 'Instant', level = 10, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 112, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 5, exhaustion = 12000, premium = false, vocations = {11}, special = false, source = 0, rama = true, talento = true },
    ['Plaga'] = { id = 310, name = 'Plaga', words = 'plaga', type = 'Instant', level = 10, mana = 40, soul = 0, maglevel = 0, icon = '', clientId = 113, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 5, exhaustion = 20000, premium = false, vocations = {11}, special = false, source = 0, rama = true, talento = true },
    ['Podredumbre'] = { id = 311, name = 'Podredumbre', words = 'podredumbre', type = 'Instant', level = 10, mana = 60, soul = 0, maglevel = 0, icon = '', clientId = 114, group = { [1] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 90000, premium = false, vocations = {11}, special = false, source = 0, rama = true, talento = true },
    ['Sacrificio del Siervo'] = { id = 312, name = 'Sacrificio del Siervo', words = 'sacrificio del siervo', type = 'Instant', level = 10, mana = 0, soul = 0, maglevel = 0, icon = '', clientId = 115, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 60000, premium = false, vocations = {11}, special = false, source = 0, rama = true, talento = true },
    ['Segundo Siervo'] = { id = 313, name = 'Segundo Siervo', words = 'segundo siervo', type = 'Instant', level = 10, mana = 50, soul = 0, maglevel = 0, icon = '', clientId = 116, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 90000, premium = false, vocations = {11}, special = false, source = 0, rama = true, talento = true },
    ['Furia del Siervo'] = { id = 314, name = 'Furia del Siervo', words = 'furia del siervo', type = 'Instant', level = 10, mana = 60, soul = 0, maglevel = 0, icon = '', clientId = 117, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 120000, premium = false, vocations = {11}, special = false, source = 0, rama = true, talento = true },
    ['Lengua de Brasa'] = { id = 315, name = 'Lengua de Brasa', words = 'lengua de brasa', type = 'Instant', level = 10, mana = 40, soul = 0, maglevel = 0, icon = '', clientId = 118, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 5, exhaustion = 18000, premium = false, vocations = {11}, special = false, source = 0, rama = true, talento = true },
    ['Suelo Ardiente'] = { id = 316, name = 'Suelo Ardiente', words = 'suelo ardiente', type = 'Instant', level = 10, mana = 45, soul = 0, maglevel = 0, icon = '', clientId = 119, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 5, exhaustion = 20000, premium = false, vocations = {11}, special = false, source = 0, rama = true, talento = true },
    ['Estallido de Brasa'] = { id = 317, name = 'Estallido de Brasa', words = 'estallido de brasa', type = 'Instant', level = 10, mana = 70, soul = 0, maglevel = 0, icon = '', clientId = 120, group = { [1] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 120000, premium = false, vocations = {11}, special = false, source = 0, rama = true, talento = true },
    ['Inflamar'] = { id = 318, name = 'Inflamar', words = 'inflamar', type = 'Instant', level = 10, mana = 25, soul = 0, maglevel = 0, icon = '', clientId = 121, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 5, exhaustion = 8000, premium = false, vocations = {1, 5}, special = false, source = 0, rama = true, talento = true },
    ['Combustión'] = { id = 319, name = 'Combustión', words = 'combustion', type = 'Instant', level = 10, mana = 40, soul = 0, maglevel = 0, icon = '', clientId = 122, group = { [1] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 15000, premium = false, vocations = {1, 5}, special = false, source = 0, rama = true, talento = true },
    ['Lluvia de Fuego'] = { id = 320, name = 'Lluvia de Fuego', words = 'lluvia de fuego', type = 'Instant', level = 10, mana = 80, soul = 0, maglevel = 0, icon = '', clientId = 123, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 6, exhaustion = 45000, premium = false, vocations = {1, 5}, special = false, source = 0, rama = true, talento = true },
    ['Prisión de Hielo'] = { id = 321, name = 'Prisión de Hielo', words = 'prision de hielo', type = 'Instant', level = 10, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 124, group = { [3] = 1000 }, needTarget = true, parameter = false, range = 5, exhaustion = 15000, premium = false, vocations = {1, 5}, special = false, source = 0, rama = true, talento = true },
    ['Ventisca'] = { id = 322, name = 'Ventisca', words = 'ventisca', type = 'Instant', level = 10, mana = 50, soul = 0, maglevel = 0, icon = '', clientId = 125, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 5, exhaustion = 25000, premium = false, vocations = {1, 5}, special = false, source = 0, rama = true, talento = true },
    ['Cometa de Hielo'] = { id = 323, name = 'Cometa de Hielo', words = 'cometa de hielo', type = 'Instant', level = 10, mana = 80, soul = 0, maglevel = 0, icon = '', clientId = 126, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 6, exhaustion = 60000, premium = false, vocations = {1, 5}, special = false, source = 0, rama = true, talento = true },
    ['Onda Arcana'] = { id = 324, name = 'Onda Arcana', words = 'onda arcana', type = 'Instant', level = 10, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 127, group = { [1] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 12000, premium = false, vocations = {1, 5}, special = false, source = 0, rama = true, talento = true },
    ['Distorsión'] = { id = 325, name = 'Distorsión', words = 'distorsion', type = 'Instant', level = 10, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 128, group = { [3] = 1000 }, needTarget = true, parameter = false, range = 5, exhaustion = 20000, premium = false, vocations = {1, 5}, special = false, source = 0, rama = true, talento = true },
    ['Singularidad'] = { id = 326, name = 'Singularidad', words = 'singularidad', type = 'Instant', level = 10, mana = 60, soul = 0, maglevel = 0, icon = '', clientId = 129, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 6, exhaustion = 60000, premium = false, vocations = {1, 5}, special = false, source = 0, rama = true, talento = true },
    ['Salva Implacable'] = { id = 327, name = 'Salva Implacable', words = 'salva implacable', type = 'Instant', level = 10, mana = 50, soul = 0, maglevel = 0, icon = '', clientId = 130, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 7, exhaustion = 60000, premium = false, vocations = {3, 7}, special = false, source = 0, rama = true, talento = true },
    -- OT-MMO 27-oct: activas del árbol de talentos que faltaban (Protector, Verdugo, Bestias y Puntería; servidor: clases/guardian.lua y clases/cazador.lua).
    ['Muralla Viva'] = { id = 328, name = 'Muralla Viva', words = 'muralla viva', type = 'Instant', level = 10, mana = 40, soul = 0, maglevel = 0, icon = '', clientId = 167, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 60000, premium = false, vocations = {4, 8}, special = false, source = 0, rama = true, talento = true },
    ['Bastión Inquebrantable'] = { id = 329, name = 'Bastión Inquebrantable', words = 'bastion inquebrantable', type = 'Instant', level = 10, mana = 60, soul = 0, maglevel = 0, icon = '', clientId = 168, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 180000, premium = false, vocations = {4, 8}, special = false, source = 0, rama = true, talento = true },
    ['Torbellino de Acero'] = { id = 330, name = 'Torbellino de Acero', words = 'torbellino de acero', type = 'Instant', level = 10, mana = 35, soul = 0, maglevel = 0, icon = '', clientId = 169, group = { [1] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 12000, premium = false, vocations = {4, 8}, special = false, source = 0, rama = true, talento = true },
    ['Golpe de Gracia'] = { id = 331, name = 'Golpe de Gracia', words = 'golpe de gracia', type = 'Instant', level = 10, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 170, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 1, exhaustion = 20000, premium = false, vocations = {4, 8}, special = false, source = 0, rama = true, talento = true },
    ['Llamada del Oso'] = { id = 332, name = 'Llamada del Oso', words = 'llamada del oso', type = 'Instant', level = 10, mana = 40, soul = 0, maglevel = 0, icon = '', clientId = 171, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 60000, premium = false, vocations = {3, 7}, special = false, source = 0, rama = true, talento = true },
    ['Estampida'] = { id = 333, name = 'Estampida', words = 'estampida', type = 'Instant', level = 10, mana = 60, soul = 0, maglevel = 0, icon = '', clientId = 172, group = { [1] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 90000, premium = false, vocations = {3, 7}, special = false, source = 0, rama = true, talento = true },
    ['Disparo Perforante'] = { id = 334, name = 'Disparo Perforante', words = 'disparo perforante', type = 'Instant', level = 10, mana = 35, soul = 0, maglevel = 0, icon = '', clientId = 173, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 8, exhaustion = 12000, premium = false, vocations = {3, 7}, special = false, source = 0, rama = true, talento = true },
    -- OT-MMO 27-oct: el Bardo (vocación 12; server/scripts/clases/bardo.lua). Sus hechizos son CANCIONES: también se tocan
    -- con Ctrl + flechas (modules/game_bardo; secuencia en el campo seq). 354-356 firmas de rama; 373-381 activas del árbol.
    ['Acorde Hiriente'] = { id = 350, name = 'Acorde Hiriente', words = 'acorde hiriente', type = 'Instant', level = 1, mana = 12, soul = 0, maglevel = 0, icon = '', clientId = 135, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 4, exhaustion = 2000, premium = false, vocations = {12}, special = false, source = 0, seq = 'URD' },
    ['Tonada de Ánimo'] = { id = 351, name = 'Tonada de Ánimo', words = 'tonada de animo', type = 'Instant', level = 1, mana = 20, soul = 0, maglevel = 0, icon = '', clientId = 136, group = { [2] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 6000, premium = false, vocations = {12}, special = false, source = 0, seq = 'DUU' },
    ['Marcha Ligera'] = { id = 352, name = 'Marcha Ligera', words = 'marcha ligera', type = 'Instant', level = 1, mana = 25, soul = 0, maglevel = 0, icon = '', clientId = 137, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 15000, premium = false, vocations = {12}, special = false, source = 0, seq = 'RRU' },
    ['Canción de Cuna'] = { id = 353, name = 'Canción de Cuna', words = 'cancion de cuna', type = 'Instant', level = 1, mana = 20, soul = 0, maglevel = 0, icon = '', clientId = 138, group = { [3] = 1000 }, needTarget = true, parameter = false, range = 4, exhaustion = 20000, premium = false, vocations = {12}, special = false, source = 0, seq = 'DLD' },
    ['Redoble'] = { id = 354, name = 'Redoble', words = 'redoble', type = 'Instant', level = 10, mana = 15, soul = 0, maglevel = 0, icon = '', clientId = 139, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 1, exhaustion = 6000, premium = false, vocations = {12}, special = false, source = 0, rama = true, seq = 'RRD' },
    ['Nota Quebrada'] = { id = 355, name = 'Nota Quebrada', words = 'nota quebrada', type = 'Instant', level = 10, mana = 20, soul = 0, maglevel = 0, icon = '', clientId = 140, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 5, exhaustion = 6000, premium = false, vocations = {12}, special = false, source = 0, rama = true, seq = 'LRU' },
    ['Himno de Alivio'] = { id = 356, name = 'Himno de Alivio', words = 'himno de alivio', type = 'Instant', level = 10, mana = 25, soul = 0, maglevel = 0, icon = '', clientId = 141, group = { [2] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 6000, premium = false, vocations = {12}, special = false, source = 0, rama = true, seq = 'DUR' },
    ['Nota de Luz'] = { id = 357, name = 'Nota de Luz', words = 'nota de luz', type = 'Instant', level = 5, mana = 10, soul = 0, maglevel = 0, icon = '', clientId = 142, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {12}, special = false, source = 0, maestro = true, seq = 'UDU' },
    ['Pulla'] = { id = 358, name = 'Pulla', words = 'pulla', type = 'Instant', level = 8, mana = 10, soul = 0, maglevel = 0, icon = '', clientId = 143, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 4, exhaustion = 10000, premium = false, vocations = {12}, special = false, source = 0, maestro = true, seq = 'LRL' },
    ['Coro de Guerra'] = { id = 359, name = 'Coro de Guerra', words = 'coro de guerra', type = 'Instant', level = 12, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 144, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 30000, premium = false, vocations = {12}, special = false, source = 0, maestro = true, seq = 'URUR' },
    ['Grito Agudo'] = { id = 360, name = 'Grito Agudo', words = 'grito agudo', type = 'Instant', level = 15, mana = 25, soul = 0, maglevel = 0, icon = '', clientId = 145, group = { [3] = 1000 }, needTarget = true, parameter = false, range = 4, exhaustion = 18000, premium = false, vocations = {12}, special = false, source = 0, maestro = true, seq = 'DDUU' },
    ['Balada de Valor'] = { id = 361, name = 'Balada de Valor', words = 'balada de valor', type = 'Instant', level = 20, mana = 40, soul = 0, maglevel = 0, icon = '', clientId = 146, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 40000, premium = false, vocations = {12}, special = false, source = 0, maestro = true, seq = 'ULURU' },
    ['Paso de Danza'] = { id = 362, name = 'Paso de Danza', words = 'paso de danza', type = 'Instant', level = 20, mana = 50, soul = 0, maglevel = 0, icon = '', clientId = 147, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {12}, special = false, source = 0, maestro = true },
    ['Estruendo'] = { id = 363, name = 'Estruendo', words = 'estruendo', type = 'Instant', level = 25, mana = 35, soul = 0, maglevel = 0, icon = '', clientId = 148, group = { [1] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 10000, premium = false, vocations = {12}, special = false, source = 0, maestro = true, seq = 'LDR' },
    ['Gran Acorde Hiriente'] = { id = 364, name = 'Gran Acorde Hiriente', words = 'gran acorde hiriente', type = 'Instant', level = 30, mana = 18, soul = 0, maglevel = 0, icon = '', clientId = 149, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 4, exhaustion = 2000, premium = false, vocations = {12}, special = false, source = 0, maestro = true, reemplaza = 'Acorde Hiriente', seq = 'URD' },
    ['Contrapunto'] = { id = 365, name = 'Contrapunto', words = 'contrapunto', type = 'Instant', level = 35, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 150, group = { [3] = 1000 }, needTarget = true, parameter = false, range = 5, exhaustion = 25000, premium = false, vocations = {12}, special = false, source = 0, maestro = true, seq = 'RLRL' },
    ['Réquiem'] = { id = 366, name = 'Réquiem', words = 'requiem', type = 'Instant', level = 40, mana = 60, soul = 0, maglevel = 0, icon = '', clientId = 151, group = { [1] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 25000, premium = false, vocations = {12}, special = false, source = 0, maestro = true, seq = 'DLDLD' },
    ['Canon'] = { id = 367, name = 'Canon', words = 'canon', type = 'Instant', level = 50, mana = 50, soul = 0, maglevel = 0, icon = '', clientId = 152, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 60000, premium = false, vocations = {12}, special = false, source = 0, maestro = true, seq = 'URDLU' },
    ['Oda a los Caídos'] = { id = 368, name = 'Oda a los Caídos', words = 'oda a los caidos', type = 'Instant', level = 60, mana = 60, soul = 0, maglevel = 0, icon = '', clientId = 153, group = { [2] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 600000, premium = false, vocations = {12}, special = false, source = 0, maestro = true, seq = 'DUDUD' },
    ['Fermata'] = { id = 369, name = 'Fermata', words = 'fermata', type = 'Instant', level = 70, mana = 60, soul = 0, maglevel = 0, icon = '', clientId = 154, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 45000, premium = false, vocations = {12}, special = false, source = 0, maestro = true, seq = 'LLRR' },
    ['Sinfonía de Batalla'] = { id = 370, name = 'Sinfonía de Batalla', words = 'sinfonia de batalla', type = 'Instant', level = 80, mana = 90, soul = 0, maglevel = 0, icon = '', clientId = 155, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 90000, premium = false, vocations = {12}, special = false, source = 0, maestro = true, seq = 'UURDD' },
    ['Lamento'] = { id = 371, name = 'Lamento', words = 'lamento', type = 'Instant', level = 90, mana = 70, soul = 0, maglevel = 0, icon = '', clientId = 156, group = { [1] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 30000, premium = false, vocations = {12}, special = false, source = 0, maestro = true, seq = 'LDDR' },
    ['Gran Final'] = { id = 372, name = 'Gran Final', words = 'gran final', type = 'Instant', level = 100, mana = 100, soul = 0, maglevel = 0, icon = '', clientId = 157, group = { [1] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 180000, premium = false, vocations = {12}, special = false, source = 0, maestro = true, seq = 'UDLRU' },
    ['Tambor de Guerra'] = { id = 373, name = 'Tambor de Guerra', words = 'tambor de guerra', type = 'Instant', level = 10, mana = 40, soul = 0, maglevel = 0, icon = '', clientId = 158, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 45000, premium = false, vocations = {12}, special = false, source = 0, rama = true, talento = true, seq = 'DDRR' },
    ['Golpe de Platillo'] = { id = 374, name = 'Golpe de Platillo', words = 'golpe de platillo', type = 'Instant', level = 10, mana = 35, soul = 0, maglevel = 0, icon = '', clientId = 159, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 1, exhaustion = 15000, premium = false, vocations = {12}, special = false, source = 0, rama = true, talento = true, seq = 'RDR' },
    ['Carga Épica'] = { id = 375, name = 'Carga Épica', words = 'carga epica', type = 'Instant', level = 10, mana = 60, soul = 0, maglevel = 0, icon = '', clientId = 160, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 5, exhaustion = 60000, premium = false, vocations = {12}, special = false, source = 0, rama = true, talento = true, seq = 'RRRU' },
    ['Chirrido'] = { id = 376, name = 'Chirrido', words = 'chirrido', type = 'Instant', level = 10, mana = 35, soul = 0, maglevel = 0, icon = '', clientId = 161, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 4, exhaustion = 12000, premium = false, vocations = {12}, special = false, source = 0, rama = true, talento = true, seq = 'UUL' },
    ['Grito Aturdidor'] = { id = 377, name = 'Grito Aturdidor', words = 'grito aturdidor', type = 'Instant', level = 10, mana = 45, soul = 0, maglevel = 0, icon = '', clientId = 162, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 30000, premium = false, vocations = {12}, special = false, source = 0, rama = true, talento = true, seq = 'DUD' },
    ['Crescendo'] = { id = 378, name = 'Crescendo', words = 'crescendo', type = 'Instant', level = 10, mana = 70, soul = 0, maglevel = 0, icon = '', clientId = 163, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 5, exhaustion = 45000, premium = false, vocations = {12}, special = false, source = 0, rama = true, talento = true, seq = 'LURD' },
    ['Nana Sanadora'] = { id = 379, name = 'Nana Sanadora', words = 'nana sanadora', type = 'Instant', level = 10, mana = 35, soul = 0, maglevel = 0, icon = '', clientId = 164, group = { [2] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 10000, premium = false, vocations = {12}, special = false, source = 0, rama = true, talento = true, seq = 'DLDR' },
    ['Coral'] = { id = 380, name = 'Coral', words = 'coral', type = 'Instant', level = 10, mana = 50, soul = 0, maglevel = 0, icon = '', clientId = 165, group = { [2] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 30000, premium = false, vocations = {12}, special = false, source = 0, rama = true, talento = true, seq = 'UDUD' },
    ['Aria de Renacer'] = { id = 381, name = 'Aria de Renacer', words = 'aria de renacer', type = 'Instant', level = 10, mana = 100, soul = 0, maglevel = 0, icon = '', clientId = 166, group = { [2] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 180000, premium = false, vocations = {12}, special = false, source = 0, rama = true, talento = true, seq = 'UUDRU' },
    -- OT-MMO 27-oct: el Gunslinger (vocación 13; server/scripts/clases/gunslinger.lua). Disparos con pólvora de ceniza:
    -- los que dicen «Gasta 1 bala» necesitan balas en la recámara (modules/game_gunslinger). 386-388 firmas; 405-413 activas.
    ['Disparo Rápido'] = { id = 382, name = 'Disparo Rápido', words = 'disparo rapido', type = 'Instant', level = 1, mana = 10, soul = 0, maglevel = 0, icon = '', clientId = 174, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 6, exhaustion = 2000, premium = false, vocations = {13}, special = false, source = 0 },
    ['Granada de Ceniza'] = { id = 383, name = 'Granada de Ceniza', words = 'granada de ceniza', type = 'Instant', level = 1, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 175, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 5, exhaustion = 10000, premium = false, vocations = {13}, special = false, source = 0 },
    ['Culatazo'] = { id = 384, name = 'Culatazo', words = 'culatazo', type = 'Instant', level = 1, mana = 15, soul = 0, maglevel = 0, icon = '', clientId = 176, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 1, exhaustion = 12000, premium = false, vocations = {13}, special = false, source = 0 },
    ['Recargar'] = { id = 385, name = 'Recargar', words = 'recargar', type = 'Instant', level = 1, mana = 0, soul = 0, maglevel = 0, icon = '', clientId = 177, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 0, premium = false, vocations = {13}, special = false, source = 0 },
    ['Doble Tiro'] = { id = 386, name = 'Doble Tiro', words = 'doble tiro', type = 'Instant', level = 10, mana = 15, soul = 0, maglevel = 0, icon = '', clientId = 178, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 5, exhaustion = 6000, premium = false, vocations = {13}, special = false, source = 0, rama = true },
    ['Disparo de Precisión'] = { id = 387, name = 'Disparo de Precisión', words = 'disparo de precision', type = 'Instant', level = 10, mana = 20, soul = 0, maglevel = 0, icon = '', clientId = 179, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 9, exhaustion = 8000, premium = false, vocations = {13}, special = false, source = 0, rama = true },
    ['Barrido'] = { id = 388, name = 'Barrido', words = 'barrido', type = 'Instant', level = 10, mana = 25, soul = 0, maglevel = 0, icon = '', clientId = 180, group = { [1] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 8000, premium = false, vocations = {13}, special = false, source = 0, rama = true },
    ['Bengala'] = { id = 389, name = 'Bengala', words = 'bengala', type = 'Instant', level = 5, mana = 10, soul = 0, maglevel = 0, icon = '', clientId = 181, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {13}, special = false, source = 0, maestro = true },
    ['Tiro al Pie'] = { id = 390, name = 'Tiro al Pie', words = 'tiro al pie', type = 'Instant', level = 8, mana = 15, soul = 0, maglevel = 0, icon = '', clientId = 182, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 6, exhaustion = 10000, premium = false, vocations = {13}, special = false, source = 0, maestro = true },
    ['Recarga Veloz'] = { id = 391, name = 'Recarga Veloz', words = 'recarga veloz', type = 'Instant', level = 12, mana = 20, soul = 0, maglevel = 0, icon = '', clientId = 183, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 30000, premium = false, vocations = {13}, special = false, source = 0, maestro = true },
    ['Voltereta'] = { id = 392, name = 'Voltereta', words = 'voltereta', type = 'Instant', level = 15, mana = 15, soul = 0, maglevel = 0, icon = '', clientId = 184, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 12000, premium = false, vocations = {13}, special = false, source = 0, maestro = true },
    ['Cartucho Incendiario'] = { id = 393, name = 'Cartucho Incendiario', words = 'cartucho incendiario', type = 'Instant', level = 20, mana = 25, soul = 0, maglevel = 0, icon = '', clientId = 185, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 30000, premium = false, vocations = {13}, special = false, source = 0, maestro = true },
    ['Carrera del Forajido'] = { id = 394, name = 'Carrera del Forajido', words = 'carrera del forajido', type = 'Instant', level = 20, mana = 20, soul = 0, maglevel = 0, icon = '', clientId = 186, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 15000, premium = false, vocations = {13}, special = false, source = 0, maestro = true },
    ['Abanico'] = { id = 395, name = 'Abanico', words = 'abanico', type = 'Instant', level = 25, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 187, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 5, exhaustion = 8000, premium = false, vocations = {13}, special = false, source = 0, maestro = true },
    ['Gran Disparo Rápido'] = { id = 396, name = 'Gran Disparo Rápido', words = 'gran disparo rapido', type = 'Instant', level = 30, mana = 15, soul = 0, maglevel = 0, icon = '', clientId = 188, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 6, exhaustion = 2000, premium = false, vocations = {13}, special = false, source = 0, maestro = true, reemplaza = 'Disparo Rápido' },
    ['Fuego de Supresión'] = { id = 397, name = 'Fuego de Supresión', words = 'fuego de supresion', type = 'Instant', level = 35, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 189, group = { [1] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 20000, premium = false, vocations = {13}, special = false, source = 0, maestro = true },
    ['Bomba de Humo'] = { id = 398, name = 'Bomba de Humo', words = 'bomba de humo', type = 'Instant', level = 40, mana = 40, soul = 0, maglevel = 0, icon = '', clientId = 190, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 30000, premium = false, vocations = {13}, special = false, source = 0, maestro = true },
    ['Bala de Ceniza'] = { id = 399, name = 'Bala de Ceniza', words = 'bala de ceniza', type = 'Instant', level = 50, mana = 35, soul = 0, maglevel = 0, icon = '', clientId = 191, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 6, exhaustion = 12000, premium = false, vocations = {13}, special = false, source = 0, maestro = true },
    ['Dinamita'] = { id = 400, name = 'Dinamita', words = 'dinamita', type = 'Instant', level = 60, mana = 60, soul = 0, maglevel = 0, icon = '', clientId = 192, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 5, exhaustion = 30000, premium = false, vocations = {13}, special = false, source = 0, maestro = true },
    ['Lluvia de Plomo'] = { id = 401, name = 'Lluvia de Plomo', words = 'lluvia de plomo', type = 'Instant', level = 70, mana = 60, soul = 0, maglevel = 0, icon = '', clientId = 193, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 6, exhaustion = 30000, premium = false, vocations = {13}, special = false, source = 0, maestro = true },
    ['Ojo de la Fundición'] = { id = 402, name = 'Ojo de la Fundición', words = 'ojo de la fundicion', type = 'Instant', level = 80, mana = 50, soul = 0, maglevel = 0, icon = '', clientId = 194, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 60000, premium = false, vocations = {13}, special = false, source = 0, maestro = true },
    ['Vaciar el Cargador'] = { id = 403, name = 'Vaciar el Cargador', words = 'vaciar el cargador', type = 'Instant', level = 90, mana = 40, soul = 0, maglevel = 0, icon = '', clientId = 195, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 6, exhaustion = 25000, premium = false, vocations = {13}, special = false, source = 0, maestro = true },
    ['Último Cartucho'] = { id = 404, name = 'Último Cartucho', words = 'ultimo cartucho', type = 'Instant', level = 100, mana = 100, soul = 0, maglevel = 0, icon = '', clientId = 196, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 9, exhaustion = 180000, premium = false, vocations = {13}, special = false, source = 0, maestro = true },
    ['Danza de Balas'] = { id = 405, name = 'Danza de Balas', words = 'danza de balas', type = 'Instant', level = 10, mana = 35, soul = 0, maglevel = 0, icon = '', clientId = 197, group = { [1] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 15000, premium = false, vocations = {13}, special = false, source = 0, rama = true, talento = true },
    ['Gatillo Rápido'] = { id = 406, name = 'Gatillo Rápido', words = 'gatillo rapido', type = 'Instant', level = 10, mana = 40, soul = 0, maglevel = 0, icon = '', clientId = 198, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 40000, premium = false, vocations = {13}, special = false, source = 0, rama = true, talento = true },
    ['Duelo al Sol'] = { id = 407, name = 'Duelo al Sol', words = 'duelo al sol', type = 'Instant', level = 10, mana = 60, soul = 0, maglevel = 0, icon = '', clientId = 199, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 5, exhaustion = 90000, premium = false, vocations = {13}, special = false, source = 0, rama = true, talento = true },
    ['Tiro a la Rodilla'] = { id = 408, name = 'Tiro a la Rodilla', words = 'tiro a la rodilla', type = 'Instant', level = 10, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 200, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 8, exhaustion = 20000, premium = false, vocations = {13}, special = false, source = 0, rama = true, talento = true },
    ['Posición de Tirador'] = { id = 409, name = 'Posición de Tirador', words = 'posicion de tirador', type = 'Instant', level = 10, mana = 40, soul = 0, maglevel = 0, icon = '', clientId = 201, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 45000, premium = false, vocations = {13}, special = false, source = 0, rama = true, talento = true },
    ['Bala del Faro'] = { id = 410, name = 'Bala del Faro', words = 'bala del faro', type = 'Instant', level = 10, mana = 70, soul = 0, maglevel = 0, icon = '', clientId = 202, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 9, exhaustion = 120000, premium = false, vocations = {13}, special = false, source = 0, rama = true, talento = true },
    ['Granada de Fragmentación'] = { id = 411, name = 'Granada de Fragmentación', words = 'granada de fragmentacion', type = 'Instant', level = 10, mana = 40, soul = 0, maglevel = 0, icon = '', clientId = 203, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 5, exhaustion = 18000, premium = false, vocations = {13}, special = false, source = 0, rama = true, talento = true },
    ['Cortina de Plomo'] = { id = 412, name = 'Cortina de Plomo', words = 'cortina de plomo', type = 'Instant', level = 10, mana = 50, soul = 0, maglevel = 0, icon = '', clientId = 204, group = { [1] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 40000, premium = false, vocations = {13}, special = false, source = 0, rama = true, talento = true },
    ['Tormenta de Plomo'] = { id = 413, name = 'Tormenta de Plomo', words = 'tormenta de plomo', type = 'Instant', level = 10, mana = 70, soul = 0, maglevel = 0, icon = '', clientId = 205, group = { [1] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 90000, premium = false, vocations = {13}, special = false, source = 0, rama = true, talento = true },
    -- OT-MMO 31-oct: el Cazador se separa del Gunslinger (server/scripts/clases/cazador.lua): trampas de clase y su
    -- «prisa» propia; la Prisa ya no es del Cazador. Íconos 206-208 (arte/iconos-habilidades/desde_tibia.py, CAZADOR31).
    ['Trampa de Lazo'] = { id = 414, name = 'Trampa de Lazo', words = 'trampa de lazo', type = 'Instant', level = 12, mana = 20, soul = 0, maglevel = 0, icon = '', clientId = 206, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 15000, premium = false, vocations = {3, 7}, special = false, source = 0, maestro = true },
    ['Trampa de Veneno'] = { id = 415, name = 'Trampa de Veneno', words = 'trampa de veneno', type = 'Instant', level = 35, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 207, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 18000, premium = false, vocations = {3, 7}, special = false, source = 0, maestro = true },
    ['Paso del Rastreador'] = { id = 416, name = 'Paso del Rastreador', words = 'paso del rastreador', type = 'Instant', level = 20, mana = 40, soul = 0, maglevel = 0, icon = '', clientId = 208, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {3, 7}, special = false, source = 0, maestro = true },
    -- OT-MMO 7-nov: el Monje del Eco (vocación 9, clientid 5; server/scripts/clases/monje.lua). Ids 440-474, íconos 209-243
    -- (arte/iconos-habilidades/desde_tibia.py, MONJE). monje/etapa: habilidad de rama que pide esa etapa del espíritu
    -- (misión de la Maestra Ione); el libro lo explica con modules/game_monje.
    ['Manifestar'] = { id = 440, name = 'Manifestar', words = 'manifestar', type = 'Instant', level = 1, mana = 0, soul = 0, maglevel = 0, icon = '', clientId = 209, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {9, 10}, special = false, source = 0 },
    ['Golpe de Palma'] = { id = 441, name = 'Golpe de Palma', words = 'golpe de palma', type = 'Instant', level = 1, mana = 10, soul = 0, maglevel = 0, icon = '', clientId = 210, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 1, exhaustion = 2000, premium = false, vocations = {9, 10}, special = false, source = 0 },
    ['Barrido de Pierna'] = { id = 442, name = 'Barrido de Pierna', words = 'barrido de pierna', type = 'Instant', level = 1, mana = 25, soul = 0, maglevel = 0, icon = '', clientId = 211, group = { [1] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 10000, premium = false, vocations = {9, 10}, special = false, source = 0 },
    ['Paso del Eco'] = { id = 443, name = 'Paso del Eco', words = 'paso del eco', type = 'Instant', level = 1, mana = 15, soul = 0, maglevel = 0, icon = '', clientId = 212, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 12000, premium = false, vocations = {9, 10}, special = false, source = 0 },
    ['Golpe al Plexo'] = { id = 444, name = 'Golpe al Plexo', words = 'golpe al plexo', type = 'Instant', level = 8, mana = 15, soul = 0, maglevel = 0, icon = '', clientId = 213, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 1, exhaustion = 10000, premium = false, vocations = {9, 10}, special = false, source = 0, maestro = true },
    ['Palma Serena'] = { id = 445, name = 'Palma Serena', words = 'palma serena', type = 'Instant', level = 12, mana = 20, soul = 0, maglevel = 0, icon = '', clientId = 214, group = { [2] = 1000 }, needTarget = false, parameter = true, range = 1, exhaustion = 4000, premium = false, vocations = {9, 10}, special = false, source = 0, maestro = true },
    ['Piel de Piedra'] = { id = 446, name = 'Piel de Piedra', words = 'piel de piedra', type = 'Instant', level = 15, mana = 25, soul = 0, maglevel = 0, icon = '', clientId = 215, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 30000, premium = false, vocations = {9, 10}, special = false, source = 0, maestro = true },
    ['Paso Ligero'] = { id = 447, name = 'Paso Ligero', words = 'paso ligero', type = 'Instant', level = 20, mana = 20, soul = 0, maglevel = 0, icon = '', clientId = 216, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 30000, premium = false, vocations = {9, 10}, special = false, source = 0, maestro = true },
    ['Eco Doble'] = { id = 448, name = 'Eco Doble', words = 'eco doble', type = 'Instant', level = 20, mana = 0, soul = 0, maglevel = 0, icon = '', clientId = 217, group = { [1] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 10000, premium = false, vocations = {9, 10}, special = false, source = 0, maestro = true },
    ['Respiración Honda'] = { id = 449, name = 'Respiración Honda', words = 'respiracion honda', type = 'Instant', level = 25, mana = 0, soul = 0, maglevel = 0, icon = '', clientId = 218, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 30000, premium = false, vocations = {9, 10}, special = false, source = 0, maestro = true },
    ['Gran Golpe de Palma'] = { id = 450, name = 'Gran Golpe de Palma', words = 'gran golpe de palma', type = 'Instant', level = 30, mana = 15, soul = 0, maglevel = 0, icon = '', clientId = 219, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 1, exhaustion = 2000, premium = false, vocations = {9, 10}, special = false, source = 0, maestro = true, reemplaza = 'Golpe de Palma' },
    ['Grito del Eco'] = { id = 451, name = 'Grito del Eco', words = 'grito del eco', type = 'Instant', level = 40, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 220, group = { [1] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 25000, premium = false, vocations = {9, 10}, special = false, source = 0, maestro = true },
    ['Gran Palma Serena'] = { id = 452, name = 'Gran Palma Serena', words = 'gran palma serena', type = 'Instant', level = 45, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 221, group = { [2] = 1000 }, needTarget = false, parameter = true, range = 1, exhaustion = 4000, premium = false, vocations = {9, 10}, special = false, source = 0, maestro = true, reemplaza = 'Palma Serena' },
    ['Ráfaga de Cien Puños'] = { id = 453, name = 'Ráfaga de Cien Puños', words = 'rafaga de cien punos', type = 'Instant', level = 50, mana = 50, soul = 0, maglevel = 0, icon = '', clientId = 222, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 1, exhaustion = 25000, premium = false, vocations = {9, 10}, special = false, source = 0, maestro = true },
    ['Eco Protector'] = { id = 454, name = 'Eco Protector', words = 'eco protector', type = 'Instant', level = 60, mana = 0, soul = 0, maglevel = 0, icon = '', clientId = 223, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 120000, premium = false, vocations = {9, 10}, special = false, source = 0, maestro = true },
    ['Espíritu Firme'] = { id = 455, name = 'Espíritu Firme', words = 'espiritu firme', type = 'Instant', level = 70, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 224, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 90000, premium = false, vocations = {9, 10}, special = false, source = 0, maestro = true },
    ['Golpe del Recuerdo'] = { id = 456, name = 'Golpe del Recuerdo', words = 'golpe del recuerdo', type = 'Instant', level = 80, mana = 60, soul = 0, maglevel = 0, icon = '', clientId = 225, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 1, exhaustion = 30000, premium = false, vocations = {9, 10}, special = false, source = 0, maestro = true },
    ['Ráfaga del Reflejo'] = { id = 457, name = 'Ráfaga del Reflejo', words = 'rafaga del reflejo', type = 'Instant', level = 10, mana = 15, soul = 0, maglevel = 0, icon = '', clientId = 226, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 1, exhaustion = 6000, premium = false, vocations = {9, 10}, special = false, source = 0, rama = true },
    ['Puño Lanzado'] = { id = 458, name = 'Puño Lanzado', words = 'puno lanzado', type = 'Instant', level = 30, mana = 20, soul = 0, maglevel = 0, icon = '', clientId = 227, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 3, exhaustion = 10000, premium = false, vocations = {9, 10}, special = false, source = 0, rama = true, monje = 'ira', etapa = 2 },
    ['Tormenta de Nudillos'] = { id = 459, name = 'Tormenta de Nudillos', words = 'tormenta de nudillos', type = 'Instant', level = 10, mana = 35, soul = 0, maglevel = 0, icon = '', clientId = 228, group = { [1] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 15000, premium = false, vocations = {9, 10}, special = false, source = 0, rama = true, talento = true },
    ['Cólera del Eco'] = { id = 460, name = 'Cólera del Eco', words = 'colera del eco', type = 'Instant', level = 10, mana = 40, soul = 0, maglevel = 0, icon = '', clientId = 229, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 45000, premium = false, vocations = {9, 10}, special = false, source = 0, rama = true, talento = true },
    ['Cien Brazos'] = { id = 461, name = 'Cien Brazos', words = 'cien brazos', type = 'Instant', level = 10, mana = 60, soul = 0, maglevel = 0, icon = '', clientId = 230, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 1, exhaustion = 90000, premium = false, vocations = {9, 10}, special = false, source = 0, rama = true, talento = true, monje = 'ira', etapa = 3 },
    ['Golpe del Primer Recuerdo'] = { id = 462, name = 'Golpe del Primer Recuerdo', words = 'golpe del primer recuerdo', type = 'Instant', level = 90, mana = 0, soul = 0, maglevel = 0, icon = '', clientId = 231, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 1, exhaustion = 120000, premium = false, vocations = {9, 10}, special = false, source = 0, rama = true, monje = 'ira', etapa = 4 },
    ['Esquirla del Eco'] = { id = 463, name = 'Esquirla del Eco', words = 'esquirla del eco', type = 'Instant', level = 10, mana = 15, soul = 0, maglevel = 0, icon = '', clientId = 232, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 5, exhaustion = 4000, premium = false, vocations = {9, 10}, special = false, source = 0, rama = true },
    ['Embestida del Reflejo'] = { id = 464, name = 'Embestida del Reflejo', words = 'embestida del reflejo', type = 'Instant', level = 30, mana = 20, soul = 0, maglevel = 0, icon = '', clientId = 233, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 3, exhaustion = 10000, premium = false, vocations = {9, 10}, special = false, source = 0, rama = true, monje = 'alcance', etapa = 2 },
    ['Lluvia de Escombros'] = { id = 465, name = 'Lluvia de Escombros', words = 'lluvia de escombros', type = 'Instant', level = 10, mana = 35, soul = 0, maglevel = 0, icon = '', clientId = 234, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 5, exhaustion = 15000, premium = false, vocations = {9, 10}, special = false, source = 0, rama = true, talento = true },
    ['Órbita de Piedras'] = { id = 466, name = 'Órbita de Piedras', words = 'orbita de piedras', type = 'Instant', level = 10, mana = 40, soul = 0, maglevel = 0, icon = '', clientId = 235, group = { [1] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 40000, premium = false, vocations = {9, 10}, special = false, source = 0, rama = true, talento = true },
    ['Marea de Objetos'] = { id = 467, name = 'Marea de Objetos', words = 'marea de objetos', type = 'Instant', level = 10, mana = 60, soul = 0, maglevel = 0, icon = '', clientId = 236, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 6, exhaustion = 90000, premium = false, vocations = {9, 10}, special = false, source = 0, rama = true, talento = true, monje = 'alcance', etapa = 3 },
    ['Lanza del Recuerdo'] = { id = 468, name = 'Lanza del Recuerdo', words = 'lanza del recuerdo', type = 'Instant', level = 90, mana = 0, soul = 0, maglevel = 0, icon = '', clientId = 237, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 8, exhaustion = 120000, premium = false, vocations = {9, 10}, special = false, source = 0, rama = true, monje = 'alcance', etapa = 4 },
    ['Mano del Reflejo'] = { id = 469, name = 'Mano del Reflejo', words = 'mano del reflejo', type = 'Instant', level = 10, mana = 20, soul = 0, maglevel = 0, icon = '', clientId = 238, group = { [2] = 1000 }, needTarget = false, parameter = true, range = 5, exhaustion = 2000, premium = false, vocations = {9, 10}, special = false, source = 0, rama = true },
    ['Cubrir'] = { id = 470, name = 'Cubrir', words = 'cubrir', type = 'Instant', level = 30, mana = 25, soul = 0, maglevel = 0, icon = '', clientId = 239, group = { [3] = 1000 }, needTarget = false, parameter = true, range = 3, exhaustion = 15000, premium = false, vocations = {9, 10}, special = false, source = 0, rama = true, monje = 'amparo_eco', etapa = 2 },
    ['Escudo del Eco'] = { id = 471, name = 'Escudo del Eco', words = 'escudo del eco', type = 'Instant', level = 10, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 240, group = { [3] = 1000 }, needTarget = false, parameter = true, range = 5, exhaustion = 12000, premium = false, vocations = {9, 10}, special = false, source = 0, rama = true, talento = true },
    ['Coro de Ecos'] = { id = 472, name = 'Coro de Ecos', words = 'coro de ecos', type = 'Instant', level = 10, mana = 45, soul = 0, maglevel = 0, icon = '', clientId = 241, group = { [2] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 20000, premium = false, vocations = {9, 10}, special = false, source = 0, rama = true, talento = true },
    ['Alas del Djinn'] = { id = 473, name = 'Alas del Djinn', words = 'alas del djinn', type = 'Instant', level = 10, mana = 70, soul = 0, maglevel = 0, icon = '', clientId = 242, group = { [2] = 1000 }, needTarget = false, parameter = true, range = 4, exhaustion = 120000, premium = false, vocations = {9, 10}, special = false, source = 0, rama = true, talento = true, monje = 'amparo_eco', etapa = 3 },
    ['Recuerdo Entero'] = { id = 474, name = 'Recuerdo Entero', words = 'recuerdo entero', type = 'Instant', level = 90, mana = 0, soul = 0, maglevel = 0, icon = '', clientId = 243, group = { [2] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 180000, premium = false, vocations = {9, 10}, special = false, source = 0, rama = true, monje = 'amparo_eco', etapa = 4 },
    -- OT-MMO 13-nov: el Velador de la Llama (vocación 14, clientid 9; server/scripts/clases/velador.lua). Faroles,
    -- Llama y reparto. Íconos 244-274 (arte/iconos-habilidades/desde_tibia.py, VELADOR).
    ['Encender Farol'] = { id = 480, name = 'Encender Farol', words = 'encender farol', type = 'Instant', level = 1, mana = 25, soul = 0, maglevel = 0, icon = '', clientId = 244, group = { [3] = 1000 }, needTarget = false, parameter = true, range = 4, exhaustion = 4000, premium = false, vocations = {14}, special = false, source = 0 },
    ['Candela'] = { id = 481, name = 'Candela', words = 'candela', type = 'Instant', level = 1, mana = 15, soul = 0, maglevel = 0, icon = '', clientId = 245, group = { [2] = 1000 }, needTarget = false, parameter = true, range = 7, exhaustion = 2000, premium = false, vocations = {14}, special = false, source = 0 },
    ['Destello'] = { id = 482, name = 'Destello', words = 'destello', type = 'Instant', level = 1, mana = 10, soul = 0, maglevel = 0, icon = '', clientId = 246, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 4, exhaustion = 2000, premium = false, vocations = {14}, special = false, source = 0 },
    ['Avivar'] = { id = 483, name = 'Avivar', words = 'avivar', type = 'Instant', level = 5, mana = 10, soul = 0, maglevel = 0, icon = '', clientId = 247, group = { [2] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 3000, premium = false, vocations = {14}, special = false, source = 0 },
    ['Farol de Mano'] = { id = 484, name = 'Farol de Mano', words = 'farol de mano', type = 'Instant', level = 8, mana = 10, soul = 0, maglevel = 0, icon = '', clientId = 248, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {14}, special = false, source = 0, maestro = true },
    ['Llamar al Farol'] = { id = 485, name = 'Llamar al Farol', words = 'llamar al farol', type = 'Instant', level = 12, mana = 10, soul = 0, maglevel = 0, icon = '', clientId = 249, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 8000, premium = false, vocations = {14}, special = false, source = 0, maestro = true },
    ['Paso de Luz'] = { id = 486, name = 'Paso de Luz', words = 'paso de luz', type = 'Instant', level = 15, mana = 25, soul = 0, maglevel = 0, icon = '', clientId = 250, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 20000, premium = false, vocations = {14}, special = false, source = 0, maestro = true },
    ['Carga Compartida'] = { id = 487, name = 'Carga Compartida', words = 'carga compartida', type = 'Instant', level = 20, mana = 40, soul = 0, maglevel = 0, icon = '', clientId = 251, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 30000, premium = false, vocations = {14}, special = false, source = 0, maestro = true },
    ['Paso de Ronda'] = { id = 488, name = 'Paso de Ronda', words = 'paso de ronda', type = 'Instant', level = 20, mana = 40, soul = 0, maglevel = 0, icon = '', clientId = 252, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {14}, special = false, source = 0, maestro = true },
    ['Quemar la Ceniza'] = { id = 489, name = 'Quemar la Ceniza', words = 'quemar la ceniza', type = 'Instant', level = 25, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 253, group = { [2] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 15000, premium = false, vocations = {14}, special = false, source = 0, maestro = true },
    ['Gran Candela'] = { id = 490, name = 'Gran Candela', words = 'gran candela', type = 'Instant', level = 30, mana = 22, soul = 0, maglevel = 0, icon = '', clientId = 254, group = { [2] = 1000 }, needTarget = false, parameter = true, range = 7, exhaustion = 2000, premium = false, vocations = {14}, special = false, source = 0, maestro = true, reemplaza = 'Candela' },
    ['Farol Prendido'] = { id = 491, name = 'Farol Prendido', words = 'farol prendido', type = 'Instant', level = 35, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 255, group = { [3] = 1000 }, needTarget = false, parameter = true, range = 5, exhaustion = 25000, premium = false, vocations = {14}, special = false, source = 0, maestro = true },
    ['Rescoldo'] = { id = 492, name = 'Rescoldo', words = 'rescoldo', type = 'Instant', level = 40, mana = 20, soul = 0, maglevel = 0, icon = '', clientId = 256, group = { [2] = 1000 }, needTarget = false, parameter = true, range = 7, exhaustion = 15000, premium = false, vocations = {14}, special = false, source = 0, maestro = true },
    ['Hilo de Luz'] = { id = 493, name = 'Hilo de Luz', words = 'hilo de luz', type = 'Instant', level = 50, mana = 35, soul = 0, maglevel = 0, icon = '', clientId = 257, group = { [1] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 12000, premium = false, vocations = {14}, special = false, source = 0, maestro = true },
    ['Faro de Regreso'] = { id = 494, name = 'Faro de Regreso', words = 'faro de regreso', type = 'Instant', level = 60, mana = 50, soul = 0, maglevel = 0, icon = '', clientId = 258, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 120000, premium = false, vocations = {14}, special = false, source = 0, maestro = true },
    ['Ronda del Farero'] = { id = 495, name = 'Ronda del Farero', words = 'ronda del farero', type = 'Instant', level = 70, mana = 60, soul = 0, maglevel = 0, icon = '', clientId = 259, group = { [2] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 60000, premium = false, vocations = {14}, special = false, source = 0, maestro = true },
    ['Contraluz'] = { id = 496, name = 'Contraluz', words = 'contraluz', type = 'Instant', level = 80, mana = 40, soul = 0, maglevel = 0, icon = '', clientId = 260, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 30000, premium = false, vocations = {14}, special = false, source = 0, maestro = true },
    ['Noche sin Ceniza'] = { id = 497, name = 'Noche sin Ceniza', words = 'noche sin ceniza', type = 'Instant', level = 90, mana = 70, soul = 0, maglevel = 0, icon = '', clientId = 261, group = { [1] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 40000, premium = false, vocations = {14}, special = false, source = 0, maestro = true },
    ['Faro de Vigilia'] = { id = 498, name = 'Faro de Vigilia', words = 'faro de vigilia', type = 'Instant', level = 100, mana = 100, soul = 0, maglevel = 0, icon = '', clientId = 262, group = { [2] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 180000, premium = false, vocations = {14}, special = false, source = 0, maestro = true },
    ['Luz Sostenida'] = { id = 499, name = 'Luz Sostenida', words = 'luz sostenida', type = 'Instant', level = 10, mana = 20, soul = 0, maglevel = 0, icon = '', clientId = 263, group = { [2] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 6000, premium = false, vocations = {14}, special = false, source = 0, rama = true },
    ['Constelación'] = { id = 500, name = 'Constelación', words = 'constelacion', type = 'Instant', level = 10, mana = 35, soul = 0, maglevel = 0, icon = '', clientId = 264, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 20000, premium = false, vocations = {14}, special = false, source = 0, rama = true },
    ['Cometa del Faro'] = { id = 501, name = 'Cometa del Faro', words = 'cometa del faro', type = 'Instant', level = 10, mana = 20, soul = 0, maglevel = 0, icon = '', clientId = 265, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 5, exhaustion = 6000, premium = false, vocations = {14}, special = false, source = 0, rama = true },
    ['Lluvia de Pavesas'] = { id = 502, name = 'Lluvia de Pavesas', words = 'lluvia de pavesas', type = 'Instant', level = 10, mana = 55, soul = 0, maglevel = 0, icon = '', clientId = 266, group = { [2] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 30000, premium = false, vocations = {14}, special = false, source = 0, rama = true, talento = true },
    ['Haz Curativo'] = { id = 503, name = 'Haz Curativo', words = 'haz curativo', type = 'Instant', level = 10, mana = 35, soul = 0, maglevel = 0, icon = '', clientId = 267, group = { [2] = 1000 }, needTarget = false, parameter = true, range = 9, exhaustion = 10000, premium = false, vocations = {14}, special = false, source = 0, rama = true, talento = true },
    ['Noche de los Nueve Fuegos'] = { id = 504, name = 'Noche de los Nueve Fuegos', words = 'noche de los nueve fuegos', type = 'Instant', level = 10, mana = 80, soul = 0, maglevel = 0, icon = '', clientId = 268, group = { [2] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 120000, premium = false, vocations = {14}, special = false, source = 0, rama = true, talento = true },
    ['Turno de Guardia'] = { id = 505, name = 'Turno de Guardia', words = 'turno de guardia', type = 'Instant', level = 10, mana = 40, soul = 0, maglevel = 0, icon = '', clientId = 269, group = { [3] = 1000 }, needTarget = false, parameter = true, range = 7, exhaustion = 25000, premium = false, vocations = {14}, special = false, source = 0, rama = true, talento = true },
    ['Absolver'] = { id = 506, name = 'Absolver', words = 'absolver', type = 'Instant', level = 10, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 270, group = { [3] = 1000 }, needTarget = false, parameter = true, range = 7, exhaustion = 20000, premium = false, vocations = {14}, special = false, source = 0, rama = true, talento = true },
    ['Pacto Voluntario'] = { id = 507, name = 'Pacto Voluntario', words = 'pacto voluntario', type = 'Instant', level = 10, mana = 90, soul = 0, maglevel = 0, icon = '', clientId = 271, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 150000, premium = false, vocations = {14}, special = false, source = 0, rama = true, talento = true },
    ['Sentencia'] = { id = 508, name = 'Sentencia', words = 'sentencia', type = 'Instant', level = 10, mana = 20, soul = 0, maglevel = 0, icon = '', clientId = 272, group = { [1] = 1000 }, needTarget = true, parameter = false, range = 5, exhaustion = 8000, premium = false, vocations = {14}, special = false, source = 0, rama = true, talento = true },
    ['Faro Ardiente'] = { id = 509, name = 'Faro Ardiente', words = 'faro ardiente', type = 'Instant', level = 10, mana = 45, soul = 0, maglevel = 0, icon = '', clientId = 273, group = { [1] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 25000, premium = false, vocations = {14}, special = false, source = 0, rama = true, talento = true },
    ['Amanecer'] = { id = 510, name = 'Amanecer', words = 'amanecer', type = 'Instant', level = 10, mana = 90, soul = 0, maglevel = 0, icon = '', clientId = 274, group = { [1] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 120000, premium = false, vocations = {14}, special = false, source = 0, rama = true, talento = true },
    -- OT-MMO 4-nov: utilidad (server/scripts/clases/utilidad.lua): luces, Torbellino y Rastrear. Iconos prestados.
    ['Antorcha'] = { id = 417, name = 'Antorcha', words = 'antorcha', type = 'Instant', level = 5, mana = 10, soul = 0, maglevel = 0, icon = '', clientId = 181, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {4, 8}, special = false, source = 0, maestro = true },
    ['Yesca'] = { id = 418, name = 'Yesca', words = 'yesca', type = 'Instant', level = 5, mana = 10, soul = 0, maglevel = 0, icon = '', clientId = 181, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {3, 7}, special = false, source = 0, maestro = true },
    ['Luz del Bosque'] = { id = 419, name = 'Luz del Bosque', words = 'luz del bosque', type = 'Instant', level = 5, mana = 10, soul = 0, maglevel = 0, icon = '', clientId = 82, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {2, 6}, special = false, source = 0, maestro = true },
    ['Fuego Fatuo'] = { id = 420, name = 'Fuego Fatuo', words = 'fuego fatuo', type = 'Instant', level = 5, mana = 10, soul = 0, maglevel = 0, icon = '', clientId = 82, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {11}, special = false, source = 0, maestro = true },
    ['Luz Interior'] = { id = 423, name = 'Luz Interior', words = 'luz interior', type = 'Instant', level = 5, mana = 10, soul = 0, maglevel = 0, icon = '', clientId = 181, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 2000, premium = false, vocations = {9, 10}, special = false, source = 0, maestro = true }, -- Monje del Eco (8-nov)
    ['Torbellino'] = { id = 421, name = 'Torbellino', words = 'torbellino', type = 'Instant', level = 15, mana = 60, soul = 0, maglevel = 0, icon = '', clientId = 100, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 60000, premium = false, vocations = {1, 5, 2, 6, 11, 12}, special = false, source = 0, maestro = true },
    ['Rastrear'] = { id = 422, name = 'Rastrear', words = 'rastrear', type = 'Instant', level = 12, mana = 30, soul = 0, maglevel = 0, icon = '', clientId = 208, group = { [3] = 1000 }, needTarget = false, parameter = true, range = -1, exhaustion = 120000, premium = false, vocations = {3, 7}, special = false, source = 0, maestro = true },
    -- OT-MMO 25-oct: activas raciales (server/scripts/razas/razas.lua; espera Razas.ESPERA). raza = solo esa raza las
    -- ve en el libro (la raza llega por el opcode 115 «Z|raza», game_talentos). Todas las clases.
    ['Voluntad de Vigilia'] = { id = 340, name = 'Voluntad de Vigilia', words = 'voluntad de vigilia', type = 'Instant', level = 1, mana = 0, soul = 0, maglevel = 0, icon = '', clientId = 131, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 120000, premium = false, vocations = {1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14}, special = false, source = 0, raza = 'humano' },
    ['Furia de Hondahierro'] = { id = 341, name = 'Furia de Hondahierro', words = 'furia de hondahierro', type = 'Instant', level = 1, mana = 0, soul = 0, maglevel = 0, icon = '', clientId = 132, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 120000, premium = false, vocations = {1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14}, special = false, source = 0, raza = 'orco' },
    ['Don de la Raíz'] = { id = 343, name = 'Don de la Raíz', words = 'don de la raiz', type = 'Instant', level = 1, mana = 0, soul = 0, maglevel = 0, icon = '', clientId = 133, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 120000, premium = false, vocations = {1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14}, special = false, source = 0, raza = 'elfo' },
    ['Forma de Piedra'] = { id = 342, name = 'Forma de Piedra', words = 'forma de piedra', type = 'Instant', level = 1, mana = 0, soul = 0, maglevel = 0, icon = '', clientId = 134, group = { [3] = 1000 }, needTarget = false, parameter = false, range = -1, exhaustion = 120000, premium = false, vocations = {1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14}, special = false, source = 0, raza = 'enano' },
}

VocationNames = {
    [0] = 'None',
    [1] = 'Sorcerer',
    [2] = 'Druid',
    [3] = 'Paladin',
    [4] = 'Knight',
    [5] = 'Master Sorcerer',
    [6] = 'Elder Druid',
    [7] = 'Royal Paladin',
    [8] = 'Elite Knight',
    [9] = 'Monk',
    [10] = 'Exalted Monk'
}

SpellGroups = {
    [1] = 'Attack',
    [2] = 'Healing',
    [3] = 'Support',
    [4] = 'Special',
    [5] = 'Conjure',
    [6] = 'Crippling',
    [7] = 'Focus',
    [8] = 'UltimateStrikes',
    [9] = 'GreatBeams',
    [10] = 'BurstsOfNature',
    [11] = 'Virtue'
}

SpellRunesData = {
    [3148] = {id = 30, group = 3, name = 'destroy field rune', exhaustion = 2000},
    [3149] = {id = 55, group = 1, name = 'energybomb rune', exhaustion = 2000},
    [3152] = {id = 4, group = 2, name = 'intense healing rune', exhaustion = 1000},
    [3153] = {id = 31, group = 2, name = 'antidote rune', exhaustion = 1000},
    [3155] = {id = 21, group = 1, name = 'sudden death rune', exhaustion = 2000},
    [3156] = {id = 94, group = 1, name = 'Wild Growth Rune', exhaustion = 2000},
    [3158] = {id = 114, group = 1, name = 'icicle rune', exhaustion = 2000},
    [3160] = {id = 5, group = 2, name = 'ultimate healing rune', exhaustion = 1000},
    [3161] = {id = 115, group = 1, name = 'avalanche rune', exhaustion = 2000},
    [3164] = {id = 27, group = 1, name = 'energy field rune', exhaustion = 2000},
    [3165] = {id = 54, group = 3, name = 'paralyze rune', exhaustion = 6000},
    [3166] = {id = 33, group = 1, name = 'energy wall rune', exhaustion = 2000},
    [3172] = {id = 26, group = 1, name = 'poison field rune', exhaustion = 2000},
    [3173] = {id = 91, group = 1, name = 'poison bomb rune', exhaustion = 2000},
    [3174] = {id = 7, group = 1, name = 'light magic missile rune', exhaustion = 2000},
    [3175] = {id = 116, group = 1, name = 'stone shower rune', exhaustion = 2000},
    [3176] = {id = 32, group = 1, name = 'poison wall rune', exhaustion = 2000},
    [3177] = {id = 12, group = 3, name = 'convince creature rune', exhaustion = 2000},
    [3178] = {id = 14, group = 3, name = 'chameleon rune', exhaustion = 2000},
    [3179] = {id = 77, group = 1, name = 'stalagmite rune', exhaustion = 2000},
    [3180] = {id = 86, group = 1, name = 'Magic Wall Rune', exhaustion = 2000},
    [3182] = {id = 130, group = 1, name = 'holy missile rune', exhaustion = 2000},
    [3188] = {id = 25, group = 1, name = 'fire field rune', exhaustion = 2000},
    [3189] = {id = 15, group = 1, name = 'fireball rune', exhaustion = 2000},
    [3190] = {id = 28, group = 1, name = 'fire wall rune', exhaustion = 2000},
    [3191] = {id = 16, group = 1, name = 'great fireball rune', exhaustion = 2000},
    [3192] = {id = 17, group = 1, name = 'firebomb rune', exhaustion = 2000},
    [3195] = {id = 50, group = 1, name = 'soulfire rune', exhaustion = 2000},
    [3197] = {id = 78, group = 3, name = 'desintegrate rune', exhaustion = 2000},
    [3198] = {id = 8, group = 1, name = 'heavy magic missile rune', exhaustion = 2000},
    [3200] = {id = 18, group = 1, name = 'explosion rune', exhaustion = 2000},
    [3202] = {id = 117, group = 1, name = 'thunderstorm rune', exhaustion = 2000},
    [3203] = {id = 83, group = 3, name = 'animate dead rune', exhaustion = 2000},
    [17512] = {id = 7, group = 1, name = 'lightest magic missile rune', exhaustion = 2000},
    [21351] = {id = 116, group = 1, name = 'light stone shower rune', exhaustion = 2000},
    [21352] = {id = 7, group = 1, name = 'lightest missile rune', exhaustion = 2000}
}

Spells = {}

function Spells.getSpellList()
    local spells = {}
    for k, spell in pairs(SpellInfo["Default"]) do
        table.insert(spells, spell)
    end
    return spells
end

function Spells.getSpellByName(name)
    return SpellInfo[Spells.getSpellProfileByName(name)][name]
end

function Spells.getSpellByWords(words)
    local words = words:lower():trim()
    for profile, data in pairs(SpellInfo) do
        for k, spell in pairs(data) do
            if spell.words == words then
                return spell, profile, k
            end
        end
    end
    return nil
end

function Spells.getSpellByIcon(iconId)
    for profile, data in pairs(SpellInfo) do
        for k, spell in pairs(data) do
            if spell.id == iconId then
                return spell, profile, k
            end
        end
    end
    return nil
end

function Spells.getSpellByClientId(clientId)
    for profile, data in pairs(SpellInfo) do
        for k, spell in pairs(data) do
            if spell.clientId == clientId then
                return spell, profile, k
            end
        end
    end
    return nil
end

function Spells.getSpellIconIds()
    local ids = {}
    for profile, data in pairs(SpellInfo) do
        for k, spell in pairs(data) do
            table.insert(ids, spell.id)
        end
    end
    return ids
end

function Spells.getSpellProfileById(id)
    for profile, data in pairs(SpellInfo) do
        for k, spell in pairs(data) do
            if spell.id == id then
                return profile
            end
        end
    end
    return nil
end

function Spells.getSpellProfileByWords(words)
    for profile, data in pairs(SpellInfo) do
        for k, spell in pairs(data) do
            if spell.words == words then
                return profile
            end
        end
    end
    return nil
end

function Spells.getSpellDataByWords(words)
    for profile, data in pairs(SpellInfo) do
        for k, spell in pairs(data) do
            if spell.words == words then
                return spell
            end
        end
    end
    return nil
end

function Spells.getSpellDataByParamWords(words)
    for profile, data in pairs(SpellInfo) do
        for k, spell in pairs(data) do
            local inputWords = words:lower()
            local spellWords = spell.words:lower()
            local quoteStartIndex = inputWords:find('%"')

            if not spell.parameter then
                if inputWords == spellWords then
                    return spell, nil
                end
            else
                if quoteStartIndex then
                    local spellPart = inputWords:sub(1, quoteStartIndex - 1):match("^%s*(.-)%s*$")
                    local parameter = inputWords:sub(quoteStartIndex + 1)
                    if spellPart == spellWords then
                        return spell, parameter
                    end
                else
                    if inputWords == spellWords then
                        return spell, nil
                    end
                end
            end
        end
    end
    return nil, nil
end

function Spells.getSpellFormatedName(words)
    for profile, data in pairs(SpellInfo) do
        for k, spell in pairs(data) do
            local inputWords = words:lower()
            local spellWords = spell.words:lower()

            if not spell.parameter then
                if inputWords == spellWords then
                    return spellWords
                end
            else
                if string.sub(inputWords, 1, string.len(spellWords)) == spellWords then
                    local extraText = string.sub(inputWords, string.len(spellWords) + 1)
                    if extraText ~= "" then
                        if string.sub(extraText, 1, 1) == " " then
                            local firstChar = string.sub(extraText, 2, 2)
                            if firstChar == '"' then
                                local fomated = extraText:gsub('"', '')
                                fomated = "\"" .. string.sub(fomated, 2) .. "\""
                                return spellWords .. " " .. fomated
                            else
                                return spellWords .. extraText
                            end
                        end
                    else
                        return spellWords
                    end
                end
            end
        end
    end
    return words
end

function Spells.getSpellNameByWords(words)
    for profile, data in pairs(SpellInfo) do
        for k, spell in pairs(data) do
            if spell.words == words then
                return k
            end
        end
    end
    return nil
end

function Spells.getSpellDataById(spellId)
    for _, data in pairs(SpellInfo) do
        for k, spell in pairs(data) do
            if spell.id == spellId then
                return spell
            end
        end
    end
    return nil
end

function Spells.getRuneSpellByItem(itemId)
    local data = SpellRunesData[itemId]
    if data then
        return data
    end
    return nil
end

function Spells.isRuneSpell(spellId)
    for _, data in pairs(SpellRunesData) do
        if data.id == spellId then
            return true
        end
    end
    return false
end

function Spells.getSpellProfileByName(spellName)
    for profile, data in pairs(SpellInfo) do
        if table.findbykey(data, spellName:trim(), true) then
            return profile
        end
    end
    return nil
end

function Spells.getSpellsByVocationId(vocId)
    local spells = {}
    for profile, data in pairs(SpellInfo) do
        for k, spell in pairs(data) do
            if table.contains(spell.vocations, vocId) then
                table.insert(spells, spell)
            end
        end
    end
    return spells
end

function Spells.filterSpellsByGroups(spells, groups)
    local filtered = {}
    for v, spell in pairs(spells) do
        local spellGroups = Spells.getGroupIds(spell)
        if table.equals(spellGroups, groups) then
            table.insert(filtered, spell)
        end
    end
    return filtered
end

function Spells.getCooldownByGroup(spellData, groupId)
    local keys = {}
    for k in pairs(spellData.group) do
        table.insert(keys, k)
    end
    table.sort(keys)
    local index = 1
    for _, k in ipairs(keys) do
        if index == 1 and k == groupId then
            return spellData.group[k]
        end
        index = index + 1
    end
    return nil
end

function Spells.getCooldownBySecondaryGroup(spellData, groupId)
    local keys = {}
    for k in pairs(spellData.group) do
        table.insert(keys, k)
    end
    table.sort(keys)
    local index = 1
    for _, k in ipairs(keys) do
        if index == 2 and k == groupId then
            return spellData.group[k]
        end
        index = index + 1
    end
    return nil
end

function Spells.getGroupIds(spell)
    local groups = {}
    for k, _ in pairs(spell.group) do
        table.insert(groups, k)
    end
    return groups
end

function Spells.getPrimaryGroup(spell)
    local indexes = {}
    for k in pairs(spell.group) do
        table.insert(indexes, k)
    end
    table.sort(indexes)
    return indexes[1] or -1
end

function Spells.getIconFileByProfile(profile)
    return SpelllistSettings[profile]['iconFile']
end

function Spells.getImageClip(indexClip, profile)
    if profile == nil then
        profile = "Default"
    end
    return indexClip * SpelllistSettings[profile].iconSize.width .. " 0 " .. SpelllistSettings[profile].iconSize.width .. " " .. SpelllistSettings[profile].iconSize.height
end

function Spells.getImageClipCooldown(indexClip, profile)
    if profile == nil then
        profile = "Default"
    end
    return indexClip * SpelllistSettings[profile].iconSizeCooldown.width .. " 0 " .. SpelllistSettings[profile].iconSizeCooldown.width .. " " .. SpelllistSettings[profile].iconSizeCooldown.height
end
