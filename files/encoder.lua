local const = {
	sprite = {
		width = 12,
		height = 20,
	},
	encoder = {
		base64_chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/",
	},
}

---@class encoder
---@field base64_encode fun(binary: pixels_binary): pixels_base64 encodes binary data to base64
---@field base64_decode fun(str: pixels_base64): pixels_binary decodes base64 into binary data
---@field save_image_binary fun(pixels: pixels_data_y): pixels_binary converts pixels table into binary data
---@field load_image_binary fun(binary: pixels_binary): pixels_data_y reads binary data and converts to pixels table
local encoder = {
	base64_encode = function(data)
		local b = const.encoder.base64_chars
		return (
			(data:gsub(".", function(x)
				local r, bits = "", x:byte()
				for i = 8, 1, -1 do
					r = r .. (bits % 2 ^ i - bits % 2 ^ (i - 1) > 0 and "1" or "0")
				end
				return r
			end) .. "0000"):gsub("%d%d%d?%d?%d?%d?", function(x)
				if #x < 6 then return "" end
				local c = 0
				for i = 1, 6 do
					c = c + (x:sub(i, i) == "1" and 2 ^ (6 - i) or 0)
				end
				return b:sub(c + 1, c + 1)
			end) .. ({ "", "==", "=" })[#data % 3 + 1]
		)
	end,
	base64_decode = function(data)
		local b = const.encoder.base64_chars
		data = data:gsub("[^" .. b .. "=]", "")
		return (
			data:gsub(".", function(x)
				if x == "=" then return "" end
				local r, f = "", (b:find(x) - 1)
				for i = 6, 1, -1 do
					r = r .. (f % 2 ^ i - f % 2 ^ (i - 1) > 0 and "1" or "0")
				end
				return r
			end):gsub("%d%d%d%d%d%d%d%d", function(x)
				local c = 0
				for i = 1, 8 do
					c = c + (x:sub(i, i) == "1" and 2 ^ (8 - i) or 0)
				end
				return string.char(c)
			end)
		)
	end,
	save_image_binary = function(pixels)
		-- local width =
		local data = {}
		local mask_bytes = {}
		local mask_byte, bit_pos = 0, 7
		local mask_index = 1

		for y = 0, const.sprite.height do
			for x = 0, const.sprite.width do
				local px = pixels[y][x]
				-- RGB
				data[#data + 1] = string.char(math.floor(px[1] * 255 + 0.5))
				data[#data + 1] = string.char(math.floor(px[2] * 255 + 0.5))
				data[#data + 1] = string.char(math.floor(px[3] * 255 + 0.5))

				-- Alpha mask
				local opaque = (px[4] or 1) > 0.5
				if opaque then mask_byte = bit.bor(mask_byte, bit.lshift(1, bit_pos)) end

				bit_pos = bit_pos - 1
				if bit_pos < 0 then
					mask_bytes[mask_index] = string.char(mask_byte)
					mask_index = mask_index + 1
					mask_byte, bit_pos = 0, 7
				end
			end
		end

		-- flush remaining mask bits if width*height not divisible by 8
		if bit_pos ~= 7 then mask_bytes[mask_index] = string.char(mask_byte) end

		return table.concat(mask_bytes) .. table.concat(data)
	end,
	load_image_binary = function(content)
		local width = const.sprite.width
		local height = const.sprite.height
		local pixels = {}
		local total_pixels = (width + 1) * (height + 1)
		local mask_bytes_count = math.ceil(total_pixels / 8)

		local mask_bytes = { string.byte(content, 1, mask_bytes_count) }
		local rgb_data_offset = mask_bytes_count + 1

		local i = rgb_data_offset
		local mask_index, bit_pos = 1, 7

		for y = 0, height do
			pixels[y] = {}
			for x = 0, width do
				local mask_byte = mask_bytes[mask_index]
				local opaque = bit.band(bit.rshift(mask_byte, bit_pos), 1) == 1

				local r = string.byte(content, i) / 255
				i = i + 1
				local g = string.byte(content, i) / 255
				i = i + 1
				local b = string.byte(content, i) / 255
				i = i + 1

				pixels[y][x] = { r, g, b, opaque and 1 or 0 }

				bit_pos = bit_pos - 1
				if bit_pos < 0 then
					bit_pos = 7
					mask_index = mask_index + 1
				end
			end
		end

		return pixels
	end,
}

return encoder
