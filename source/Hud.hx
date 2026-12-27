package;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.math.FlxMath;
import flixel.util.FlxColor;
import openfl.display.BitmapData;
import openfl.utils.Assets;

private typedef Mote =
{
	final sprite:FlxSprite;
	var x:Float;
	var y:Float;
	var fall:Float;
	var random:Float;
}

/** Minecraft's HUD with the sprites of the mod. It's only for looks, but the slots can be changed. **/
class Hud extends FlxTypedGroup<FlxSprite>
{
	static final KEYS:Array<flixel.input.keyboard.FlxKey> = [ONE, TWO, THREE, FOUR, FIVE, SIX, SEVEN, EIGHT, NINE];

	static inline final STAMINA_WIDTH:Int = 44;
	public static inline final VINES_WIDTH:Int = 198;
	public static inline final VINES_HEIGHT:Int = 44;

	/** The auto GUI scale of Minecraft. **/
	public final size:Int;

	final width:Float;
	final height:Float;
	final hearts:Array<Array<FlxSprite>> = [];
	final tiredEdges:FlxSprite;
	final fastEdges:FlxSprite;
	final staminaBack:FlxSprite;
	final staminaBar:FlxSprite;
	final crosshair:FlxSprite;
	final selection:FlxSprite;

	static var selected:Int = 0;

	/** Whether the slot can't be changed. **/
	public var locked:Bool = false;

	/** Where the frame of the slot is, it moves to the selected one. **/
	var slot:Float = selected;

	var settle:Float = 0;

	/** How full the bar of the stamina is shown. **/
	var shownStamina:Float = 1;

	final dust:Array<Mote> = [];
	var untilDust:Float = 0;
	var clock:Float = 0;

	public function new(vines:BitmapData)
	{
		super();
		size = FlxMath.maxInt(1, Std.int(Math.min(FlxG.width / 320, FlxG.height / 240)));
		width = Math.ceil(FlxG.width / size);
		height = Math.ceil(FlxG.height / size);
		final left:Float = Math.ffloor(width / 2) - 91;

		tiredEdges = edges(0);
		fastEdges = edges(0xFFFFFF);
		crosshair = sprite('crosshair', Math.ffloor((width - 15) / 2), Math.ffloor((height - 15) / 2));
		sprite('hotbar', left, height - 22);
		sprite('experience_bar_background', left, height - 29);
		for (i in 0...10)
		{
			final style:Int = FlxG.random.int(1, 3);
			hearts.push([
				for (name in ['container', 'container_damaged', 'full_damaged_$style', 'half_damaged_$style', 'full_$style', 'half_$style'])
					sprite('heart_$name', left + i * 8, height - 39)
			]);
		}
		final moving:FlxSprite = sprite('vines', left - 8, height - 33);
		moving.loadGraphic(vines);
		moving.origin.set();
		sprite('vines', left - 8, height - 29);
		for (_ in 0...10)
		{
			final mote:FlxSprite = sprite('dust_${FlxG.random.int(1, 3)}', 0, 0);
			mote.origin.set(1, 2);
			mote.kill();
			dust.push({sprite: mote, x: 0, y: 0, fall: 0, random: 0});
		}
		selection = sprite('selection', 0, 0);

		// The only thing that doesn't follow the GUI scale
		staminaBack = bar(0x40000000);
		staminaBar = bar(FlxColor.WHITE);
	}

	function sprite(name:String, x:Float, y:Float):FlxSprite
	{
		final result:FlxSprite = new FlxSprite(x * size, y * size, 'assets/hud/$name.png');
		result.antialiasing = false;
		result.origin.set();
		result.scale.set(size, size);
		result.scrollFactor.set();
		return add(result);
	}

	/** The corners of the screen, in one color. **/
	function edges(color:Int):FlxSprite
	{
		final shape:BitmapData = Assets.getBitmapData('assets/hud/vignette.png', false, false, false);
		final image:BitmapData = new BitmapData(shape.width, shape.height, true, 0);
		for (y in 0...shape.height)
			for (x in 0...shape.width)
				image.setPixel32(x, y, (shape.getPixel(x, y) & 0xFF) << 24 | color);
		final result:FlxSprite = new FlxSprite(image);
		result.origin.set();
		result.scale.set(FlxG.width / image.width, FlxG.height / image.height);
		result.visible = false;
		return add(result);
	}

	function bar(color:FlxColor):FlxSprite
	{
		final result:FlxSprite = new FlxSprite((FlxG.width >> 1) - STAMINA_WIDTH / 2, (FlxG.height >> 1) + 13).makeGraphic(1, 1, color);
		result.origin.set();
		result.scale.set(STAMINA_WIDTH, 2);
		return add(result);
	}

	public function showHealth(vitals:Vitals):Void
	{
		final blinking:Bool = vitals.isBlinking();
		for (i => heart in hearts)
		{
			// A heart is two points
			final shown:Array<Bool> = [
				!blinking,
				blinking,
				blinking && vitals.before >= i * 2 + 2,
				blinking && vitals.before == i * 2 + 1,
				vitals.health >= i * 2 + 2,
				vitals.health == i * 2 + 1
			];
			for (k => sprite in heart)
				sprite.visible = shown[k];
		}
	}

	/** They shake when there are only two left. **/
	public function shakeHearts(vitals:Vitals):Void
	{
		for (heart in hearts)
		{
			final y:Float = height - 39 + (vitals.health <= 4 ? FlxG.random.int(0, 1) : 0);
			for (sprite in heart)
				sprite.y = y * size;
		}
	}

	/** @param shown Only in first person **/
	public function showStamina(stamina:Stamina, shown:Bool, elapsed:Float):Void
	{
		shownStamina += (stamina.part() - shownStamina) * (1 - Math.exp(-Math.min(elapsed, 0.1) / 0.1));
		staminaBack.visible = staminaBar.visible = shown && (stamina.boosting || stamina.tired || stamina.part() < 0.999 || shownStamina < 0.999);
		staminaBar.scale.x = Math.round(STAMINA_WIDTH * shownStamina);
		show(tiredEdges, stamina.black());
		show(fastEdges, stamina.white());
	}

	static function show(edges:FlxSprite, strength:Float):Void
	{
		edges.visible = strength > 0.003;
		edges.alpha = strength;
	}

	public function showCrosshair(value:Bool):Void
		crosshair.visible = value;

	override function update(elapsed:Float):Void
	{
		super.update(elapsed);
		for (i => key in KEYS)
			if (!locked && FlxG.keys.checkStatus(key, JUST_PRESSED))
				selected = i;
		if (!locked && FlxG.mouse.wheel != 0)
			selected = FlxMath.wrap(selected - FlxMath.signOf(FlxG.mouse.wheel), 0, 8);

		clock += elapsed;
		updateDust(elapsed);

		if (slot != selected)
		{
			slot += (selected - slot) * (1 - Math.exp(-18 * Math.min(elapsed, 0.1)));
			if (Math.abs(selected - slot) < 0.08)
			{
				slot = selected;
				settle = 0.25;
			}
		}
		// It shrinks a bit when it gets there
		settle = Math.max(0, settle - elapsed);
		final grown:Float = 1 - 0.12 * Math.pow(settle / 0.25, 2);
		selection.scale.set(size * grown, size * grown);
		selection.setPosition((Math.ffloor(width / 2) - 79 + slot * 20 - 13 * grown) * size, (height - 11.5 - 12.5 * grown) * size);
	}

	function updateDust(elapsed:Float):Void
	{
		untilDust -= elapsed;
		for (mote in dust)
		{
			if (!mote.sprite.exists)
			{
				if (untilDust > 0)
					continue;
				untilDust = FlxG.random.float(0.45, 1.3);
				mote.x = Math.ffloor(width / 2) - 99 + FlxG.random.float(0, 198);
				mote.y = height - 29 + FlxG.random.float(0, 9);
				mote.fall = FlxG.random.float(3.5, 8);
				mote.random = FlxG.random.float();
				mote.sprite.revive();
			}

			mote.y += mote.fall * elapsed;
			if (mote.y > height + 6)
			{
				mote.sprite.kill();
				continue;
			}
			final wave:Float = Math.sin(3 * clock + mote.random * 90);
			final grown:Float = size * (0.7 + 0.6 * mote.random);
			mote.sprite.setPosition((mote.x + wave * (0.1 + 0.9 * mote.random) * 7) * size - 1, mote.y * size - 2);
			mote.sprite.angle = wave * 0.08 * 180;
			mote.sprite.scale.set(grown, grown);
			mote.sprite.alpha = 0.5 + 0.5 * mote.random;
		}
	}
}
