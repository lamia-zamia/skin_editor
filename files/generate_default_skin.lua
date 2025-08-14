local encoder = dofile_once("mods/skin_editor/files/encoder.lua") ---@type encoder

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

local image, w, h = ModImageMakeEditable("mods/skin_editor/player_default.png", 0, 0)
print("width: " .. w)
print("height: " .. h)

local img = {}
for y = 0, h do
	img[y] = {}
	for x = 0, w do
		local pixel = ModImageGetPixel(image, x, y)
		local r, g, b, a = color_abgr_split(pixel)
		img[y][x] = { r / 255, g / 255, b / 255, a / 255 }
	end
end

local data = encoder.save_image_binary(img)
local base64 = encoder.base64_encode(data)

ModTextFileSetContent("mods/skin_editor/vfs/default.txt", base64)

local debug_first_pixel = false
if debug_first_pixel then
	local debased_data = encoder.base64_decode(base64)
	local unpacked_data = encoder.load_image_binary(debased_data)

	print("\n\n\n")
	-- print(img[0][0][1])
	for _, px in ipairs(img[0][0]) do
		print(px)
	end
	-- print(unpacked_data[0][0][1])
	for _, px in ipairs(unpacked_data[0][0]) do
		print(px)
	end
	print("\n\n\n")
end
