package;

import openfl.display.BitmapData;
import openfl.geom.ColorTransform;
import openfl.geom.Point;
import openfl.geom.Rectangle;
import openfl.utils.Assets;

/** Minecraft's font and buttons. **/
class Gui
{
	static inline final GLYPH:Int = 8;

	public static function load(name:String):BitmapData
		return Assets.getBitmapData('assets/hud/$name.png', true, false, false);

	/** Its two halves are put together, as it can have another width than its image. **/
	public static function button(name:String, width:Int, height:Int):BitmapData
	{
		final from:BitmapData = load(name);
		final result:BitmapData = new BitmapData(width, height, true, 0);
		final half:Int = width >> 1;
		result.copyPixels(from, new Rectangle(0, 0, half, height), new Point());
		result.copyPixels(from, new Rectangle(from.width - half, 0, half, height), new Point(half, 0));
		return result;
	}

	/** Every letter is as wide as what is drawn of it, with a shadow behind it. **/
	public static function text(words:String, color:Int = 0xFFFFFF, shaded:Bool = true):BitmapData
	{
		final font:BitmapData = load('font');
		final widths:Array<Int> = [for (i in 0...words.length) widthOf(font, words.charCodeAt(i))];
		var length:Int = 0;
		for (width in widths)
			length += width + 1;

		final letters:BitmapData = new BitmapData(length, GLYPH, true, 0);
		var x:Int = 0;
		for (i => width in widths)
		{
			final code:Int = words.charCodeAt(i);
			letters.copyPixels(font, new Rectangle(code % 16 * GLYPH, (code >> 4) * GLYPH, width, GLYPH), new Point(x, 0));
			x += width + 1;
		}
		letters.colorTransform(letters.rect, new ColorTransform((color >> 16 & 0xFF) / 255, (color >> 8 & 0xFF) / 255, (color & 0xFF) / 255));
		if (!shaded)
			return letters;
		final shadow:BitmapData = letters.clone();
		shadow.colorTransform(shadow.rect, new ColorTransform(0.25, 0.25, 0.25));
		final result:BitmapData = new BitmapData(length, GLYPH + 1, true, 0);
		result.copyPixels(shadow, shadow.rect, new Point(1, 1));
		result.copyPixels(letters, letters.rect, new Point(), null, null, true);
		return result;
	}

	static function widthOf(font:BitmapData, code:Int):Int
	{
		if (code == ' '.code)
			return 3;
		var width:Int = GLYPH;
		while (width > 0)
		{
			for (y in 0...GLYPH)
				if (font.getPixel32(code % 16 * GLYPH + width - 1, (code >> 4) * GLYPH + y) >>> 24 != 0)
					return width;
			width--;
		}
		return width;
	}
}
