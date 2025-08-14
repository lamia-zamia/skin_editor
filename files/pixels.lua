---@class pixels
---@field get_pixel fun(image: pixels_data_y, x: number, y: number): pixels_colors
---@field set_pixel fun(image: pixels_data_y, x: number, y: number, colors: pixels_colors)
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

return pixels
