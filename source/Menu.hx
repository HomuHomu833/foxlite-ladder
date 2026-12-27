package;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.group.FlxGroup.FlxTypedGroup;
import openfl.display.BitmapData;

typedef Option =
{
	final text:String;
	final click:() -> Void;
	/** The one of the mod breaks when the mouse is over it. **/
	final ?broken:Bool;
}

private typedef Button =
{
	final option:Option;
	final normal:FlxSprite;
	final hovered:FlxSprite;
	final off:FlxSprite;
	final label:FlxSprite;
	final x:Int;
	final y:Int;
	var words:String;
	var color:Int;
}

/** A screen with Minecraft's buttons. **/
class Menu extends FlxTypedGroup<FlxSprite>
{
	static inline final BUTTON_HEIGHT:Int = 20;
	static inline final BROKEN_LETTERS:String = '#@$%&!*?<>~^';

	/** Whether the buttons can be clicked. **/
	public var enabled(default, set):Bool = true;

	final size:Int;
	final width:Int;
	final height:Int;
	final buttonWidth:Int;
	final buttons:Array<Button> = [];
	var clock:Float = 0;
	var brokenStep:Int = -1;

	function new(size:Int, buttonWidth:Int, top:Int, bottom:Int)
	{
		super();
		this.size = size;
		this.buttonWidth = buttonWidth;
		width = Math.ceil(FlxG.width / size);
		height = Math.ceil(FlxG.height / size);

		// From one color at the top to another one at the bottom
		final shade:FlxSprite = new FlxSprite(flixel.util.FlxGradient.createGradientBitmapData(1, 64, [top, bottom]));
		shade.origin.set();
		shade.scale.set(FlxG.width, FlxG.height / 64);
		add(shade);
	}

	/** Pause: only darker. **/
	public static function pause(size:Int, options:Array<Option>):Menu
	{
		final menu:Menu = new Menu(size, 204, 0xC0101010, 0xD0101010);
		menu.write('Game Menu', 40);
		for (i => option in options)
			menu.addButton(option, Std.int(menu.height / 4) + 32 + i * 24);
		return menu;
	}

	/** What DeathScreen shows. **/
	public static function death(size:Int, cause:String, options:Array<Option>):Menu
	{
		final menu:Menu = new Menu(size, 200, 0x60500000, 0xA0803030);
		menu.write('You Died!', 60, 0xFFFFFF, 2);
		menu.write(cause, 85);
		final score:Int = Gui.text('Score: 0').width;
		final left:Int = (menu.width - score) >> 1;
		menu.show(Gui.text('Score: '), left, 100);
		menu.show(Gui.text('0', 0xFFFF55), left + score - Gui.text('0').width, 100);
		for (i => option in options)
			menu.addButton(option, Std.int(menu.height / 4) + 72 + i * 24);
		menu.enabled = false;
		return menu;
	}

	function write(words:String, y:Int, color:Int = 0xFFFFFF, bigger:Int = 1):Void
	{
		final image:BitmapData = Gui.text(words, color);
		show(image, (width - image.width * bigger) >> 1, y).scale.scale(bigger);
	}

	function addButton(option:Option, y:Int):Void
	{
		final x:Int = (width - buttonWidth) >> 1;
		buttons.push({
			option: option,
			normal: show(Gui.button('button', buttonWidth, BUTTON_HEIGHT), x, y),
			hovered: show(Gui.button('button_highlighted', buttonWidth, BUTTON_HEIGHT), x, y),
			off: show(Gui.button('button_disabled', buttonWidth, BUTTON_HEIGHT), x, y),
			label: show(Gui.text(option.text), x, y + 6),
			x: x,
			y: y,
			words: '',
			color: 0
		});
		enabled = enabled;
	}

	function show(image:BitmapData, x:Int, y:Int):FlxSprite
	{
		final sprite:FlxSprite = new FlxSprite(x * size, y * size, image);
		sprite.antialiasing = false;
		sprite.origin.set();
		sprite.scale.set(size, size);
		return add(sprite);
	}

	function set_enabled(value:Bool):Bool
	{
		enabled = value;
		for (button in buttons)
		{
			button.off.visible = !value;
			button.hovered.visible = false;
			say(button, button.option.text, value ? 0xFFFFFF : 0xA0A0A0);
			place(button, 0, 0);
		}
		return value;
	}

	static function say(button:Button, words:String, color:Int):Void
	{
		if (button.words == words && button.color == color)
			return;
		button.words = words;
		button.color = color;
		final scale:Float = button.label.scale.x;
		button.label.loadGraphic(Gui.text(words, color));
		button.label.origin.set();
		button.label.scale.set(scale, scale);
	}

	function place(button:Button, x:Float, y:Float):Void
	{
		for (sprite in [button.normal, button.hovered, button.off])
			sprite.setPosition((button.x + x) * size, (button.y + y) * size);
		button.label.setPosition((button.x + ((buttonWidth - button.label.frameWidth) >> 1) + x) * size, (button.y + 6 + y) * size);
	}

	override function update(elapsed:Float):Void
	{
		clock += elapsed;
		if (!enabled)
			return;
		for (button in buttons)
		{
			final x:Float = FlxG.mouse.viewX / size - button.x;
			final y:Float = FlxG.mouse.viewY / size - button.y;
			final over:Bool = x >= 0 && y >= 0 && x < buttonWidth && y < BUTTON_HEIGHT;
			button.hovered.visible = over;
			if (button.option.broken)
				shatter(button, over);
			if (over && FlxG.mouse.justPressed)
			{
				// Restart and Retry would cut it off
				FlxG.sound.play(Files.sound('click'), 0.25).persist = true;
				button.option.click();
				return;
			}
		}
	}

	/** What the mod's RetryButton does. **/
	function shatter(button:Button, over:Bool):Void
	{
		if (!over)
		{
			say(button, button.option.text, 0xFFFFFF);
			place(button, 0, 0);
			return;
		}
		final step:Int = Std.int(clock * 1000 / 90);
		if (step != brokenStep)
		{
			brokenStep = step;
			var words:String = button.option.text;
			for (_ in 0...FlxG.random.int(0, 2))
			{
				final at:Int = FlxG.random.int(0, words.length - 1);
				words = words.substr(0, at) + BROKEN_LETTERS.charAt(FlxG.random.int(0, BROKEN_LETTERS.length - 1)) + words.substr(at + 1);
			}
			say(button, words, FlxG.random.int(0, 2) == 0 ? 0x000000 : 0xFFFFFF);
		}
		final time:Float = clock * 1000;
		place(button, (Math.sin(time * 0.2) + 0.5 * Math.sin(time * 0.55)) * 1.8, (Math.cos(time * 0.186) + 0.4 * Math.cos(time * 0.5885)) * 1.26);
	}
}
