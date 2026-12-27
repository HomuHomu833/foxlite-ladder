package;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.group.FlxGroup.FlxTypedGroup;
import openfl.display.BitmapData;
import openfl.geom.ColorTransform;
import openfl.geom.Point;

private typedef Letter =
{
	final outline:FlxSprite;
	final sprite:FlxSprite;
}

/** The thoughts of the player, as in the mod's CinematicTextOverlay. **/
class Captions extends FlxTypedGroup<FlxSprite>
{
	static inline final FADE:Float = 0.35;
	static inline final STAGGER:Float = 0.055;
	static inline final HOLD:Float = 2.2;
	static inline final RISE:Float = 5;
	static inline final OUTLINE:Float = 0.25;

	final size:Int;
	final letters:Array<Letter> = [];
	final waiting:Array<String> = [];
	var clock:Float = 0;

	public function new(size:Int)
	{
		super();
		this.size = size;
	}

	/** One after the other, if there is one already. **/
	public function say(words:String):Void
	{
		if (letters.length > 0)
		{
			waiting.push(words);
			return;
		}
		clock = 0;
		final images:Array<BitmapData> = [for (i in 0...words.length) Gui.text(words.charAt(i), 0xFFFFFF, false)];
		var x:Int = 0;
		for (image in images)
			x -= image.width;
		x = Math.round((Math.ceil(FlxG.width / size) + x) / 2);
		for (image in images)
		{
			letters.push({outline: show(outlineOf(image), x - 1), sprite: show(image, x)});
			x += image.width;
		}
	}

	function show(image:BitmapData, x:Int):FlxSprite
	{
		final sprite:FlxSprite = new FlxSprite(x * size, 0, image);
		sprite.antialiasing = false;
		sprite.origin.set();
		sprite.scale.set(size, size);
		sprite.alpha = 0;
		return add(sprite);
	}

	/** It's drawn in all 8 directions around it. **/
	static function outlineOf(image:BitmapData):BitmapData
	{
		final black:BitmapData = image.clone();
		black.colorTransform(black.rect, new ColorTransform(0, 0, 0, OUTLINE));
		final result:BitmapData = new BitmapData(image.width + 2, image.height + 2, true, 0);
		for (x in 0...3)
			for (y in 0...3)
				if (x != 1 || y != 1)
					result.copyPixels(black, black.rect, new Point(x, y), null, null, true);
		return result;
	}

	override function update(elapsed:Float):Void
	{
		if (letters.length == 0)
			return;
		clock += elapsed;
		final base:Float = Math.ceil(FlxG.height / size) - 68;
		for (i => letter in letters)
		{
			final time:Float = clock - i * STAGGER;
			final shown:Float = Peak.smooth(0, FADE, time);
			letter.sprite.alpha = letter.outline.alpha = shown * (1 - Peak.smooth(FADE + HOLD, FADE * 2 + HOLD, time));
			letter.sprite.y = (base + (1 - shown) * RISE) * size;
			letter.outline.y = letter.sprite.y - size;
		}
		if (clock > (letters.length - 1) * STAGGER + FADE * 2 + HOLD + 0.05)
		{
			for (letter in letters)
			{
				remove(letter.outline, true).destroy();
				remove(letter.sprite, true).destroy();
			}
			letters.resize(0);
			if (waiting.length > 0)
				say(waiting.shift());
		}
	}
}
