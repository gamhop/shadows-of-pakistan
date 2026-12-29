extends RefCounted
# Asli (recorded) awaazein. File na ho to null: purani code wali awaaz chalti rehti hai.

const DIR := "res://assets/sounds/"


static func one(file: String) -> AudioStream:
	var path := DIR + file + ".mp3"
	if not ResourceLoader.exists(path):
		return null
	return load(path) as AudioStream


# kai files: har baar koi ek chalti hai
static func mix_of(files: Array) -> AudioStream:
	var mix := AudioStreamRandomizer.new()
	for f in files:
		var s := one(f)
		if s:
			mix.add_stream(-1, s)
	return mix if mix.streams_count > 0 else null


static func loop(file: String) -> AudioStream:
	var s := one(file)
	if s == null:
		return null
	var copy := s.duplicate() as AudioStreamMP3
	copy.loop = true
	return copy
