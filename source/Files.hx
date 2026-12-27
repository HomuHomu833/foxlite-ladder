package;

import foxlite.renderer.FoxRenderer;
import foxlite.texture.FoxTexture;
import foxlite.texture.FoxTextureFilter;
import foxlite.texture.FoxWrapMode;
import haxe.io.Bytes;
import lime.graphics.Image;
import lime.media.AudioBuffer;
import lime.utils.Float32Array;
import lime.utils.Int16Array;
import openfl.display3D.Context3DTextureFormat;
import openfl.display3D.textures.Texture;
import openfl.media.Sound;
import openfl.utils.Assets;

/** What `tools/copy_assets.py` took from the mod and Minecraft. **/
class Files
{
	static inline final LOOP_FROM:Int = 16;
	static inline final SONG_SECONDS:Int = 184;
	static inline final FADE_FRAMES:Int = 192;

	static final textures:Map<String, FoxTexture> = [];

	public static function block(id:String):FoxTexture
		return texture('blocks/${id.split(":")[1]}', true);

	public static function effect(name:String):FoxTexture
		return texture('effects/$name', false);

	public static function skin():FoxTexture
		return texture('skin', true);

	public static function sound(name:String):Sound
		return Assets.getSound('assets/sounds/$name.ogg');

	static var longSong:Null<Sound> = null;

	/** The song of the blue part as the mod plays it: once, and then only its second half again and again. It's as long as that part. **/
	public static function song():Sound
	{
		if (longSong != null)
			return longSong;
		final whole:AudioBuffer = AudioBuffer.fromBytes(Assets.getBytes('assets/sounds/peak.ogg'));
		final from:Float32Array = cast whole.data;
		final frame:Int = whole.channels * 2;
		final once:Bytes = Bytes.alloc(from.length * 2);
		for (i in 0...from.length)
			once.setUInt16(i * 2, Std.int(Math.max(-1, Math.min(1, from[i])) * 32767) & 0xFFFF);

		final start:Int = LOOP_FROM * whole.sampleRate * frame;
		final again:Bytes = once.sub(start, once.length - start);
		// It gets quiet for a moment where it jumps, or that clicks
		fade(once, once.length - FADE_FRAMES * frame, frame, true);
		fade(again, 0, frame, false);
		fade(again, again.length - FADE_FRAMES * frame, frame, true);

		final data:Bytes = Bytes.alloc(SONG_SECONDS * whole.sampleRate * frame);
		data.blit(0, once, 0, once.length);
		var at:Int = once.length;
		while (at < data.length)
		{
			final size:Int = Std.int(Math.min(again.length, data.length - at));
			data.blit(at, again, 0, size);
			at += size;
		}

		final result:AudioBuffer = new AudioBuffer();
		result.channels = whole.channels;
		result.sampleRate = whole.sampleRate;
		result.format = S16;
		result.frames = SONG_SECONDS * whole.sampleRate;
		result.data = new Int16Array(data);
		return longSong = Sound.fromAudioBuffer(result);
	}

	static function fade(data:Bytes, at:Int, frame:Int, out:Bool):Void
	{
		for (i in 0...FADE_FRAMES)
		{
			final level:Float = (out ? FADE_FRAMES - i : i) / FADE_FRAMES;
			for (channel in 0...frame >> 1)
			{
				final place:Int = at + i * frame + channel * 2;
				final value:Int = data.getUInt16(place);
				data.setUInt16(place, Std.int((value > 32767 ? value - 65536 : value) * level) & 0xFFFF);
			}
		}
	}

	public static function shader(name:String):String
		return StringTools.replace(Assets.getBytes('assets/peak/$name.txt').toString(), '\r', '');

	public static function structure(name:String):Dynamic
		return Nbt.parse(Assets.getBytes('assets/structures/$name.nbt'));

	static function texture(name:String, pixelated:Bool):FoxTexture
	{
		var result:Null<FoxTexture> = textures.get(name);
		if (result == null)
		{
			// The effects keep other things than colors in there, so it's uploaded as it is in the file
			final image:Image = Image.fromBytes(Assets.getBytes('assets/$name.png'));
			final uploaded:Texture = FoxRenderer.getContext().createTexture(image.width, image.height, Context3DTextureFormat.BGRA, false);
			@:privateAccess uploaded.__uploadFromImage(image);
			result = FoxTexture.wrapGL(uploaded);
			result.wrapMode = FoxWrapMode.REPEAT;
			result.filter = pixelated ? FoxTextureFilter.NEAREST : FoxTextureFilter.LINEAR;
			textures.set(name, result);
		}
		return result;
	}
}
