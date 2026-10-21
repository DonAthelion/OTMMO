/**
 * Canary - A free and open-source MMORPG server emulator
 * Copyright (©) 2019–present OpenTibiaBR <opentibiabr@outlook.com>
 * Repository: https://github.com/opentibiabr/canary
 * License: https://github.com/opentibiabr/canary/blob/main/LICENSE
 * Contributors: https://github.com/opentibiabr/canary/graphs/contributors
 * Website: https://docs.opentibiabr.com/
 */

#pragma once

static constexpr int32_t MAP_MAX_CLIENT_VIEW_PORT_X = 15; // OT-MMO: vista más amplia (era 8; el cliente usa viewport 15 9 en data/setup.otml)
static constexpr int32_t MAP_MAX_CLIENT_VIEW_PORT_Y = 9; // OT-MMO: era 6
static constexpr int32_t MAP_MAX_VIEW_PORT_X = MAP_MAX_CLIENT_VIEW_PORT_X + 3; // min value: maxClientViewportX + 1
static constexpr int32_t MAP_MAX_VIEW_PORT_Y = MAP_MAX_CLIENT_VIEW_PORT_Y + 5; // min value: maxClientViewportY + 1
// OT-MMO: los monstruos siguen viendo como en Tibia (8+3 y 6+5); si usaran la vista ampliada, se lanzan desde 18 casillas.
static constexpr int32_t MAP_MONSTER_VIEW_PORT_X = 11;
static constexpr int32_t MAP_MONSTER_VIEW_PORT_Y = 11;

static constexpr int8_t MAP_MAX_LAYERS = 16;
static constexpr int8_t MAP_INIT_SURFACE_LAYER = 7; // (MAP_MAX_LAYERS / 2) -1
static constexpr int8_t MAP_LAYER_VIEW_LIMIT = 2;

// SECTOR_SIZE must be power of 2 value
// The bigger the SECTOR_SIZE is the less hash map collision there should be but it'll consume more memory
static constexpr int32_t SECTOR_SIZE = 16;
static constexpr int32_t SECTOR_MASK = SECTOR_SIZE - 1;
