-- dofile_once("mods/skin_editor/files/generate_default_skin.lua")

local encoder = dofile_once("mods/skin_editor/files/encoder.lua") ---@type encoder
local pixels = dofile_once("mods/skin_editor/files/pixels.lua") ---@type pixels

local function color_abgr_split(abgr_int)
	local r = bit.band(abgr_int, 0x000000FF)
	local g = bit.band(abgr_int, 0x0000FF00)
	local b = bit.band(abgr_int, 0x00FF0000)
	local a = bit.band(abgr_int, 0xFF000000)

	g = bit.rshift(g, 8)
	b = bit.rshift(b, 16)
	a = bit.rshift(a, 24)

	return r, g, b, a
end

local function color_abgr_merge(r, g, b, a)
	r = r * 255
	g = g * 255
	b = b * 255
	a = a * 255

	r = bit.band(r, 0x000000FF)
	g = bit.band(g, 0x000000FF)
	b = bit.band(b, 0x000000FF)
	a = bit.band(a, 0x000000FF)

	g = bit.lshift(g, 8)
	b = bit.lshift(b, 16)
	a = bit.lshift(a, 24)

	return bit.bor(r, g, b, a)
end

local target_image, player_width, player_height = ModImageMakeEditable("data/enemies_gfx/player.png", 0, 0)
local uv_player, uv_width, uv_height = ModImageMakeEditable("mods/skin_editor/files/player.png", 0, 0)

if player_width ~= uv_width or player_height ~= uv_height then
	GamePrint("Player skin size mismatch, skin editor does nothing")
	return
end

local arm_target_image, arm_player_width, arm_player_height = ModImageMakeEditable("data/enemies_gfx/player_arm.png", 0, 0)
local arm_uv_player, arm_uv_width, arm_uv_height = ModImageMakeEditable("mods/skin_editor/files/player_arm.png", 0, 0)
if arm_player_width ~= arm_uv_width or arm_player_height ~= arm_uv_height then
	GamePrint("Player skin size mismatch, skin editor does nothing")
	return
end

local skin_base64 = ModSettingGet("skin_editor.current_skin")
local skin_binary = encoder.base64_decode(skin_base64) ---@diagnostic disable-line: param-type-mismatch
local skin_pixels = encoder.load_image_binary(skin_binary)

local g_boundary = #skin_pixels
local r_boundary = #skin_pixels[1]

for y = 0, uv_height do
	for x = 0, uv_width do
		local color = ModImageGetPixel(uv_player, x, y)
		local r, g, _, a = color_abgr_split(color)
		if a > 0 and r <= r_boundary and g <= g_boundary then
			local target_pixel = pixels.get_pixel(skin_pixels, r, g)
			local target_color = color_abgr_merge(target_pixel.r, target_pixel.g, target_pixel.b, 1)
			ModImageSetPixel(target_image, x, y, target_color)
		end
	end
end

for y = 0, arm_uv_height do
	for x = 0, arm_uv_width do
		local color = ModImageGetPixel(arm_uv_player, x, y)
		local r, g, _, a = color_abgr_split(color)
		if a > 0 and r <= r_boundary and g <= g_boundary then
			local target_pixel = pixels.get_pixel(skin_pixels, r, g)
			local target_color = color_abgr_merge(target_pixel.r, target_pixel.g, target_pixel.b, 1)
			ModImageSetPixel(arm_target_image, x, y, target_color)
		end
	end
end

local cape_color = pixels.get_pixel(skin_pixels, 0, 0)
local cape_edge_color = pixels.get_pixel(skin_pixels, 0, 1)

---Cape
---@param player_id entity_id
function OnPlayerSpawned(player_id)
	if GameHasFlagRun("skin_editor_applied") then return end
	GameAddFlagRun("skin_editor_applied")
	for _, child in ipairs(EntityGetAllChildren(player_id) or {}) do
		local name = EntityGetName(child)
		if name == "cape" then
			local cape_verlet = EntityGetFirstComponent(child, "VerletPhysicsComponent")
			if not cape_verlet then return end
			ComponentSetValue2(cape_verlet, "cloth_color", color_abgr_merge(cape_color.r, cape_color.g, cape_color.b, 1))
			ComponentSetValue2(cape_verlet, "cloth_color_edge", color_abgr_merge(cape_edge_color.r, cape_edge_color.g, cape_edge_color.b, 1))
			return
		end
	end
end
