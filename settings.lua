dofile("data/scripts/lib/mod_settings.lua")

local mod_id = "skin_editor"

local const = {
	sprite = {
		width = 12,
		height = 20,
		multiplier = 6,
		default_png = "gAQ4A8AeAPAHgDwD8B+BegvQXoDwD8B+B/g/w/8f+AAAAACab5uab5v///////////////////////////////////////8AAAB2VH92VH8AAAAAAAAAAACbb5qbb5qbb5r///////////////8AAAB2VH92VH8AAAAAAACbb5qbb5onISUnISUnISX///////////8AAAB2VH92VH8AAAAAAACbb5onISUnISUnISUnISX///////////8AAAD///////8AAAAAAAB/VHYnISUnISUnISUnISX///////////8AAAD///////8AAAAAAAB/VHZ/VHZ/VHZ/VHYnISX///////////8AAAD///////8AAAAAAACbb5qbb5p/VHabb5onISX///////////8AAAD///////8AAACbb5qbb5p/VHZ/VHZ/VHZZQ1RZQ1T///////8AAAD///////8AAAB/VHabb5qbb5p/VHabb5pZQ1RZQ1T///////8AAAD///////+bb5oAAACbb5qbb5p/VHabb5qbb5pZQ1T///////8AAAD///////+bb5oAAACbb5qbb5p/VHabb5qbb5pZQ1T///////8AAAD////////w5JsAAADRmz3Rmz3Rmz3Rmz3Rmz3bwGf///////8AAAD///////////////+bb5qbb5p/VHabb5qbb5qbb5r///////8AAAD///////////+bb5qbb5qbb5p/VHabb5qbb5qbb5r///////8AAAD///////////+bb5qbb5qbb5p/VHabb5qbb5qbb5r///////8AAAD///////+bb5qbb5qbb5qbb5p/VHabb5qbb5qbb5qbb5r///8AAAD///////+bb5qbb5qbb5p/VHZ/VHZ/VHabb5qbb5qbb5r///8AAAD///+bb5qbb5p/VHZ/VHYnISUnISUnISV/VHabb5qbb5r///8AAAD///+bb5p/VHYnISUnISUnISUnISUnISUnISV/VHabb5r///8AAAD///////////////////////////////////////////////8AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=",
	},
	gui_options = {
		no_layouting = 15,
		non_interactive = 2,
		layout_NextSameLine = 14,
	},
	pixel = "data/debug/whitebox.png",
	encoder = {
		base64_chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/",
	},
	keycodes = {
		Mouse_left = 1,
		Mouse_right = 2,
		Key_RIGHT = 79,
		Key_LEFT = 80,
		Mouse_wheel_up = 4,
		Mouse_wheel_down = 5,
	},
}

if not ModSettingGet("skin_editor.current_skin") then ModSettingSet("skin_editor.current_skin", const.sprite.default_png) end

---@type encoder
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

---@class preset
---@field name string preset name
---@field base64 string preset base64

---Returns presets csv
---@param presets preset[]
---@return string
local function save_presets(presets)
	local lines = {}
	for _, preset in ipairs(presets) do
		lines[#lines + 1] = preset.name .. ";" .. preset.base64
	end
	return table.concat(lines, "\n")
end

---Parses presets csv and returns presets
---@param data_string any
---@return preset[]
local function load_presets(data_string)
	local presets = {}
	if type(data_string) ~= "string" then return presets end
	for line in data_string:gmatch("[^\r\n]+") do
		local sep = ";"
		local sep_start, sep_end = line:find(sep, 1, true)
		if sep_start then
			local name = line:sub(1, sep_start - 1)
			local base64 = line:sub(sep_end + 1)
			presets[#presets + 1] = {
				name = name,
				base64 = base64,
			}
		end
	end
	return presets
end

---Converts base64 string to pixels png
---@param base64 string
---@return pixels_data_y
local function base64_to_pixels(base64)
	local binary = encoder.base64_decode(base64)
	return encoder.load_image_binary(binary)
end

---Returns current skin
---@return pixels_data_y
local function load_current_skin()
	local base64 = ModSettingGet("skin_editor.current_skin")
	if type(base64) ~= "string" then base64 = const.sprite.default_png end
	return base64_to_pixels(base64)
end

---Converts pixels png into base64 string
---@param pixels pixels_data_y
---@return string
local function pixels_to_base64(pixels)
	local binary = encoder.save_image_binary(pixels)
	return encoder.base64_encode(binary)
end

local skins = {
	default = base64_to_pixels(const.sprite.default_png),
	current = load_current_skin(),
	presets = load_presets(ModSettingGet("skin_editor.presets")),
}

---@type pixels
local pixels = {
	get_pixel = function(image, x, y)
		local pixel = image[y][x]
		return { r = pixel[1], g = pixel[2], b = pixel[3], a = pixel[4] }
	end,
	set_pixel = function(image, x, y, colors)
		local pixel = image[y][x]
		pixel[1] = colors.r
		pixel[2] = colors.g
		pixel[3] = colors.b
	end,
}

---Iterates through every pixels
---@param skin pixels_data_y
---@return fun():number?,number?,pixels_colors?
local function every_pixels(skin)
	local x, y = 0, 0
	local height = const.sprite.height
	local width = const.sprite.width

	return function()
		local pixel, current_x, current_y

		while y <= height do
			pixel = pixels.get_pixel(skin, x, y)
			current_x, current_y = x, y

			-- advance coordinates
			x = x + 1
			if x > width then
				x = 0
				y = y + 1
			end

			-- skip transparent pixels
			if pixel and pixel.a > 0 then return current_x, current_y, pixel end
		end

		return nil
	end
end

---@class colors
---@field rgb {r:number,g:number,b:number}
---@field hsl {h:number,s:number,l:number}
---@field hsl_to_rgb fun(h:number,s:number,l:number):number,number,number
---@field rgb_to_hsl fun(r:number,g:number,b:number):number,number,number
---@field rgb_to_hex fun(r:number,g:number,b:number):string
local colors = {
	rgb = {
		r = 0.6078,
		g = 0.435,
		b = 0.6039,
	},
	hsl = {
		h = 0.836,
		s = 0.18,
		l = 0.522,
	},
	hsl_to_rgb = function(h, s, l)
		local r, g, b

		local function hue2rgb(p, q, t)
			if t < 0 then t = t + 1 end
			if t > 1 then t = t - 1 end
			if t < 1 / 6 then return p + (q - p) * 6 * t end
			if t < 1 / 2 then return q end
			if t < 2 / 3 then return p + (q - p) * (2 / 3 - t) * 6 end
			return p
		end

		if s == 0 then
			r, g, b = l, l, l -- achromatic
		else
			local q = l < 0.5 and l * (1 + s) or l + s - l * s
			local p = 2 * l - q
			r = hue2rgb(p, q, h + 1 / 3)
			g = hue2rgb(p, q, h)
			b = hue2rgb(p, q, h - 1 / 3)
		end

		return r, g, b
	end,
	rgb_to_hsl = function(r, g, b)
		-- r, g, b are expected in [0, 1] range
		local max = math.max(r, g, b)
		local min = math.min(r, g, b)
		local h, s, l

		l = (max + min) / 2

		if max == min then
			-- achromatic case (gray)
			h = 0
			s = 0
		else
			local d = max - min
			if l > 0.5 then
				s = d / (2 - max - min)
			else
				s = d / (max + min)
			end

			if max == r then
				h = (g - b) / d
				if g < b then h = h + 6 end
			elseif max == g then
				h = (b - r) / d + 2
			else -- max == b
				h = (r - g) / d + 4
			end

			h = h / 6
		end

		return h, s, l
	end,
	rgb_to_hex = function(r, g, b)
		local R = math.floor((r * 255) + 0.5)
		local G = math.floor((g * 255) + 0.5)
		local B = math.floor((b * 255) + 0.5)
		return string.format("%02X%02X%02X", R, G, B)
	end,
}

local tool_list = { "Pencil", "Bucket", "Replace", "Eraser", "Picker" }
local tools = {
	Pencil = function(x, y)
		pixels.set_pixel(skins.current, x, y, colors.rgb)
	end,
	Eraser = function(x, y)
		local pixel = pixels.get_pixel(skins.default, x, y)
		pixels.set_pixel(skins.current, x, y, pixel)
	end,
	Picker = function(x, y)
		local pixel = pixels.get_pixel(skins.current, x, y)
		colors.rgb = {
			r = pixel.r,
			g = pixel.g,
			b = pixel.b,
		}
		local h, s, l = colors.rgb_to_hsl(pixel.r, pixel.g, pixel.b)
		colors.hsl = {
			h = h,
			s = s,
			l = l,
		}
	end,
	Bucket = function(x, y)
		local target = pixels.get_pixel(skins.current, x, y)
		local replacement = colors.rgb

		local function same_color(a, b)
			return a.r == b.r and a.g == b.g and a.b == b.b
		end

		-- If target color is same as replacement, skip
		if same_color(target, replacement) then return end

		-- Queue for flood fill
		local queue = { x, y }
		local qstart = 1

		while qstart <= #queue do
			local px, py = queue[qstart], queue[qstart + 1]
			qstart = qstart + 2

			local current = pixels.get_pixel(skins.current, px, py)
			if current and same_color(current, target) then
				pixels.set_pixel(skins.current, px, py, replacement)

				-- Push neighbors (bounds checked)
				if px > 0 then
					queue[#queue + 1] = px - 1
					queue[#queue + 1] = py
				end
				if px < const.sprite.width then
					queue[#queue + 1] = px + 1
					queue[#queue + 1] = py
				end
				if py > 0 then
					queue[#queue + 1] = px
					queue[#queue + 1] = py - 1
				end
				if py < const.sprite.height then
					queue[#queue + 1] = px
					queue[#queue + 1] = py + 1
				end
			end
		end
	end,
	Replace = function(x, y)
		local target = pixels.get_pixel(skins.current, x, y)
		local function same_color(a, b)
			return a.r == b.r and a.g == b.g and a.b == b.b
		end

		for image_x, image_y, pixel in every_pixels(skins.current) do
			if same_color(target, pixel) then pixels.set_pixel(skins.current, image_x, image_y, colors.rgb) end
		end
	end,
}
local selected_tool = "Pencil"

local gui_id = 1000
local drawer = {
	gui = GuiCreate(),
	z = -5000,
	id = function()
		gui_id = gui_id + 1
		return gui_id
	end,
}

---Draws single pixel
---@param x number
---@param y number
---@param scale_x number
---@param scale_y number
---@param alpha number?
function drawer:draw_pixel(x, y, scale_x, scale_y, alpha)
	alpha = alpha or 1
	GuiOptionsAddForNextWidget(drawer.gui, const.gui_options.non_interactive)
	GuiImage(self.gui, self.id(), x, y, const.pixel, alpha, 0.05 * scale_x, 0.05 * scale_y)
end

---Draws 9piece
---@param x number
---@param y number
---@param width number
---@param height number
---@param alpha number?
---@return boolean
function drawer:draw_nine_piece(x, y, width, height, alpha)
	alpha = alpha or 0
	GuiOptionsAddForNextWidget(drawer.gui, const.gui_options.non_interactive)
	GuiImageNinePiece(self.gui, self.id(), x, y, width, height, alpha)
	local _, _, hovered = GuiGetPreviousWidgetInfo(self.gui)
	return hovered
end

---Draws border
---@param x number
---@param y number
function drawer:draw_border(x, y)
	GuiZSet(drawer.gui, drawer.z - 1)
	local mult = const.sprite.multiplier
	self:draw_pixel(x, y - 1, mult, 1) -- top
	self:draw_pixel(x + mult, y, 1, mult) -- right
	self:draw_pixel(x - 1, y, 1, mult) -- left
	self:draw_pixel(x, y + mult, mult, 1) -- bottom
	GuiZSet(drawer.gui, drawer.z)
end

---Draws mina sprite
---@param x number
---@param y number
local function draw_sprite(x, y)
	local mult = const.sprite.multiplier
	local width = const.sprite.width
	local height = const.sprite.height
	GuiZSetForNextWidget(drawer.gui, drawer.z + 10)
	local sprite_hovered = drawer:draw_nine_piece(x - 5, y - 5, width * mult + 10, height * mult + 10, 1)
	for image_x, image_y, pixel in every_pixels(skins.current) do
		local target_x = x + image_x * mult
		local target_y = y + image_y * mult
		local hovered = sprite_hovered and drawer:draw_nine_piece(target_x + 0.1, target_y + 0.1, mult, mult) or false

		if hovered then drawer:draw_border(target_x, target_y) end

		GuiColorSetForNextWidget(drawer.gui, pixel.r, pixel.g, pixel.b, 1)
		drawer:draw_pixel(target_x, target_y, mult, mult)

		if hovered and InputIsMouseButtonDown(const.keycodes.Mouse_left) then tools[selected_tool](image_x, image_y) end
	end
end

---Draws tool list
---@param x number
---@param y number
local function draw_tools(x, y)
	local picked
	for i, tool in ipairs(tool_list) do
		local target_y = y + (i - 1) * 12
		local text_width, text_height = GuiGetTextDimensions(drawer.gui, tool)
		if tool == selected_tool then
			GuiZSetForNextWidget(drawer.gui, drawer.z + 2)
			drawer:draw_pixel(x - 1, target_y, text_width + 2, text_height, 0.3)
		else
			local hovered = drawer:draw_nine_piece(x, target_y, text_width, text_height)
			if hovered then
				GuiColorSetForNextWidget(drawer.gui, 1, 1, 0.7, 1)
				if InputIsMouseButtonJustDown(const.keycodes.Mouse_left) then
					picked = tool
					GamePlaySound("ui", "ui/button_click", 0, 0)
				end
			end
		end
		GuiText(drawer.gui, x, target_y, tool)
	end
	if picked then selected_tool = picked end
end

---Draws color bar
---@param x number
---@param y number
---@param width number
---@param height number
---@param value string
---@param color_table pixels_colors
---@param get_colors fun(t: number):number,number,number
---@param multiplier number
---@return boolean
local function draw_color_bar(x, y, width, height, value, color_table, get_colors, multiplier)
	local picked_value = false
	local bar_hovered = drawer:draw_nine_piece(x, y, width, height, 0)
	if bar_hovered then
		if InputIsKeyJustDown(const.keycodes.Key_LEFT) or InputIsMouseButtonJustDown(const.keycodes.Mouse_wheel_down) then
			local new_value = math.max(0, math.min(multiplier, color_table[value] * multiplier - 1))
			color_table[value] = new_value / multiplier
			picked_value = true
		end
		if InputIsKeyJustDown(const.keycodes.Key_RIGHT) or InputIsMouseButtonJustDown(const.keycodes.Mouse_wheel_up) then
			local new_value = math.max(0, math.min(multiplier, color_table[value] * multiplier + 1))
			color_table[value] = new_value / multiplier
			picked_value = true
		end
	end
	local current_t = color_table[value]
	GuiText(drawer.gui, x, y, string.upper(value))
	x = x + 8
	local bar_width = width - 9

	for i = 0, bar_width do
		local t = i / bar_width

		local r, g, b = get_colors(t)
		GuiColorSetForNextWidget(drawer.gui, r, g, b, 1)
		drawer:draw_pixel(x + i, y, 1, height)

		local hovered = bar_hovered and drawer:draw_nine_piece(x + i + 0.1, y, 0.9, height, 0)

		if hovered and InputIsMouseButtonDown(const.keycodes.Mouse_left) then
			color_table[value] = t
			picked_value = true
		end
	end

	local indicator_x = x + math.floor(current_t * bar_width)

	GuiZSetForNextWidget(drawer.gui, drawer.z - 2)
	GuiColorSetForNextWidget(drawer.gui, 0, 0, 0, 1)
	drawer:draw_pixel(indicator_x - 1, y, 3, height, 0.5)

	GuiZSetForNextWidget(drawer.gui, drawer.z - 3)
	drawer:draw_pixel(indicator_x, y, 1, height)

	return picked_value
end

---Color input box
---@param x number
---@param y number
---@param value number
---@param multiplier number
---@param set_fn fun(new_value: number)
---@return boolean
local function color_input_box(x, y, value, multiplier, set_fn)
	value = value * multiplier
	local old_value = tostring(math.floor(value + 0.5))
	local result = GuiTextInput(drawer.gui, drawer.id(), x, y, old_value, 21, 4, "0123456789")
	if result ~= old_value then
		if result == "" then result = "0" end
		local new_value = math.min(tonumber(result) / multiplier, 1)
		set_fn(new_value)
		return true
	end
	return false
end

---Draws hsl bars
---@param x number
---@param y number
---@param width number
---@param height number
local function draw_hsl_picker(x, y, width, height)
	local hsl = colors.hsl
	local bar_spacing = height + 4
	GuiText(drawer.gui, x + 49, y, "HSL")
	y = y + 11
	GuiZSetForNextWidget(drawer.gui, drawer.z + 10)
	drawer:draw_nine_piece(x - 5, y - 11, width + 35, bar_spacing * 3 + 11, 1)

	local function draw_bar(value, multiplier)
		local bar = draw_color_bar(x, y, width, height, value, hsl, function(t)
			local color_table = {}
			for k, v in pairs(hsl) do
				color_table[k] = v
			end
			color_table[value] = t
			return colors.hsl_to_rgb(color_table.h, color_table.s, color_table.l)
		end, multiplier)

		local text = color_input_box(x + width + 5, y, hsl[value], multiplier, function(v)
			hsl[value] = v
		end)
		y = y + bar_spacing
		return bar or text
	end

	local new_h = draw_bar("h", 360)
	local new_s = draw_bar("s", 100)
	local new_l = draw_bar("l", 100)

	if new_h or new_s or new_l then
		local r, g, b = colors.hsl_to_rgb(hsl.h, hsl.s, hsl.l)
		colors.rgb = { r = r, g = g, b = b }
	end
end

---Draws rgb bars
---@param x number
---@param y number
---@param width number
---@param height number
local function draw_rgb_picker(x, y, width, height)
	local rgb = colors.rgb
	local bar_spacing = height + 4
	GuiText(drawer.gui, x + 49, y, "RGB")
	y = y + 11
	GuiZSetForNextWidget(drawer.gui, drawer.z + 10)
	drawer:draw_nine_piece(x - 5, y - 11, width + 35, bar_spacing * 3 + 11, 1)

	local function draw_bar(value)
		local bar = draw_color_bar(x, y, width, height, value, rgb, function(t)
			local color_table = {}
			for k, v in pairs(rgb) do
				color_table[k] = v
			end
			color_table[value] = t
			return color_table.r, color_table.g, color_table.b
		end, 255)

		local text = color_input_box(x + width + 5, y, rgb[value], 255, function(v)
			rgb[value] = v
		end)
		y = y + bar_spacing
		return bar or text
	end

	local new_r = draw_bar("r")
	local new_g = draw_bar("g")
	local new_b = draw_bar("b")

	if new_r or new_g or new_b then
		local h, s, l = colors.rgb_to_hsl(rgb.r, rgb.g, rgb.b)
		colors.hsl = { h = h, s = s, l = l }
	end
end

---Draws canvas window
local function draw_canvas()
	local x, y = 502, 43
	gui_id = 1000
	GuiStartFrame(drawer.gui)

	GuiZSet(drawer.gui, drawer.z)

	GuiZSetForNextWidget(drawer.gui, drawer.z + 100)
	drawer:draw_nine_piece(x, y, 133, 275, 1)
	x = x + 10
	y = y + 10
	draw_sprite(x, y)

	local offset_x = x + const.sprite.width * const.sprite.multiplier + 10
	draw_tools(offset_x, y)

	GuiZSetForNextWidget(drawer.gui, drawer.z + 99)
	offset_x = offset_x + 2
	local color_size = 35
	GuiText(drawer.gui, offset_x, y + 78, colors.rgb_to_hex(colors.rgb.r, colors.rgb.g, colors.rgb.b))
	drawer:draw_nine_piece(offset_x, y + 90, color_size, color_size, 1)
	GuiColorSetForNextWidget(drawer.gui, colors.rgb.r, colors.rgb.g, colors.rgb.b, 1)
	drawer:draw_pixel(offset_x, y + 90, color_size, color_size)

	draw_hsl_picker(x, y + 132, 90, 11)
	draw_rgb_picker(x, y + 194, 90, 11)

	if GuiButton(drawer.gui, x + 43, y + 254, "[Apply]", drawer.id()) then
		ModSettingSet("skin_editor.current_skin", pixels_to_base64(skins.current))
	end

	-- GuiText(drawer.gui, 502, 27, "gui objects: " .. gui_id - 1001)
end

local states = {
	canvas_showing = false,
	new_preset_name = nil,
}

---Draws presets
---@param gui gui
---@param local_id number
local function render_presets(gui, local_id)
	local presets_count = #skins.presets
	states.new_preset_name = states.new_preset_name or string.format("Preset%d", presets_count + 1)
	local_id = local_id + 100
	local function id()
		local_id = local_id + 1
		return local_id
	end
	GuiText(gui, 0, 0, "Presets:")
	local skin_to_remove
	for i, skin in ipairs(skins.presets) do
		GuiOptionsAdd(gui, const.gui_options.layout_NextSameLine)
		GuiText(gui, 8, 0, skin.name)
		if GuiButton(gui, 80, 0, "[Load]", id()) then
			skins.current = base64_to_pixels(skin.base64)
			ModSettingSet("skin_editor.current_skin", pixels_to_base64(skins.current))
		end
		if GuiButton(gui, 115, 0, "[Save]", id()) then
			skin.base64 = pixels_to_base64(skins.current)
			ModSettingSet("skin_editor.presets", save_presets(skins.presets))
		end
		GuiOptionsRemove(gui, const.gui_options.layout_NextSameLine)
		if GuiButton(gui, 150, 0, "[Delete]", id()) then skin_to_remove = i end
	end
	if skin_to_remove then
		table.remove(skins.presets, skin_to_remove)
		ModSettingSet("skin_editor.presets", save_presets(skins.presets))
	end
	GuiOptionsAddForNextWidget(gui, const.gui_options.layout_NextSameLine)
	states.new_preset_name = GuiTextInput(gui, id(), 0, 0, states.new_preset_name, 60, 10, const.encoder.base64_chars)
	if GuiButton(gui, 80, 0, "[Create]", id() + 1) then
		skins.presets[presets_count + 1] = {
			name = states.new_preset_name,
			base64 = pixels_to_base64(skins.current),
		}
		states.new_preset_name = nil
		ModSettingSet("skin_editor.presets", save_presets(skins.presets))
	end
end

---@type mod_settings_global
mod_settings = {
	{
		not_setting = true,
		ui_fn = function(_, gui, _, im_id, setting)
			local text = states.canvas_showing and "[Hide Canvas]" or "[Show Canvas]"
			if GuiButton(gui, 0, 0, text, im_id) then states.canvas_showing = not states.canvas_showing end
			if states.canvas_showing then draw_canvas() end
			GuiText(gui, 0, -5, "____________________________________")
			GuiOptionsAdd(gui, const.gui_options.layout_NextSameLine)
			GuiText(gui, 0, 0, "Current skin")
			if GuiButton(gui, 80, 0, "[Load]", im_id + 1) then skins.current = load_current_skin() end
			GuiOptionsRemove(gui, const.gui_options.layout_NextSameLine)
			if GuiButton(gui, 151, 0, "[Load Default]", im_id + 3) then skins.current = skins.default end
			GuiText(gui, 0, -5, "____________________________________")
			render_presets(gui, im_id)
		end,
	},
}

---@param init_scope mod_setting_scopes
function ModSettingsUpdate(init_scope)
	mod_settings_update(mod_id, mod_settings, init_scope)
end

---@return number
function ModSettingsGuiCount()
	return mod_settings_gui_count(mod_id, mod_settings)
end

---@param gui gui
---@param in_main_menu boolean
function ModSettingsGui(gui, in_main_menu)
	mod_settings_gui(mod_id, mod_settings, gui, in_main_menu)
end
