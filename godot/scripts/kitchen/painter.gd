extends Node
## Painter: turns drawing code into textures, the way the demo drew its textures on a <canvas>.
##
## Godot can draw shapes and text very well on its 2D layer, so each texture is drawn once on a
## small hidden screen (a SubViewport), copied into an ordinary texture one frame later, and the
## hidden screen is thrown away. Until the copy arrives the texture is blank, so scenes wait for
## the `flushed` signal before they show themselves.
##
##   var t := painter.paint(256, 256, func(c): c.draw_rect(Rect2(0, 0, 256, 256), Color.RED))
##   painter.paint(256, 256, other_drawing, t)    # draw it again into the same texture (refresh)
##
## The drawing helpers that mimic the canvas (speckle, gradients, text that fits) are in draw.gd.

signal flushed

var _jobs := []        # {vp, tex, frame}
var _pumping := false

class _Canvas extends Control:
	var fn: Callable
	func _draw() -> void:
		fn.call(self)

## Draw into a w x h texture. fn(canvas) does the drawing. Pass tex to redraw an existing texture.
func paint(w: int, h: int, fn: Callable, tex: ImageTexture = null) -> ImageTexture:
	if tex == null:
		var blank := Image.create(w, h, false, Image.FORMAT_RGBA8)
		blank.fill(Color(0.8, 0.8, 0.8))
		tex = ImageTexture.create_from_image(blank)
	var vp := SubViewport.new()
	vp.size = Vector2i(w, h)
	vp.disable_3d = true
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var cv := _Canvas.new()
	cv.fn = fn
	cv.size = Vector2(w, h)
	vp.add_child(cv)
	add_child(vp)
	_jobs.append({"vp": vp, "tex": tex, "frame": Engine.get_frames_drawn()})
	if not _pumping: _pump()
	return tex

## True while textures are still being drawn
func busy() -> bool:
	return not _jobs.is_empty()

func _pump() -> void:
	_pumping = true
	while not _jobs.is_empty():
		await RenderingServer.frame_post_draw
		var now := Engine.get_frames_drawn()
		for job in _jobs.duplicate():
			if now - int(job.frame) < 2: continue
			var img: Image = job.vp.get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			img.generate_mipmaps()
			job.tex.set_image(img)
			job.vp.queue_free()
			_jobs.erase(job)
	_pumping = false
	flushed.emit()
