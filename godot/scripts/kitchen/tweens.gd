extends Node
## Tweens: little animations and timers for the kitchen and the ending (the demo's tween() and
## setTimeout()). They live inside the scene, so they all stop when the scene goes away.
##
##   tweens.tween(0.5, func(k): door.rotation.y = -2.5 * k, func(): print("done"))
##       calls the first function every frame with k going 0 -> 1 over 0.5 seconds, then the second.
##   tweens.later(0.65, some_function)     calls it after 0.65 seconds.

var _list := []     # {t, dur, fn, done}

func tween(dur: float, fn: Callable, done := Callable()) -> void:
	_list.append({"t": 0.0, "dur": maxf(dur, 0.0001), "fn": fn, "done": done})

func later(sec: float, fn: Callable) -> void:
	tween(sec, func(_k): pass, fn)

func busy() -> bool:
	return not _list.is_empty()

## Ported from the demo's updateTweens(dt)
func step(dt: float) -> void:
	var i := _list.size() - 1
	while i >= 0:
		if i >= _list.size(): i -= 1; continue
		var tw: Dictionary = _list[i]
		tw.t += dt
		var k := minf(1.0, tw.t / tw.dur)
		if tw.fn.is_valid(): tw.fn.call(k)
		if k >= 1.0:
			_list.erase(tw)
			if tw.done.is_valid(): tw.done.call()
		i -= 1
