package;

/** The health of the player, which doesn't come back by itself in the worlds of the mod. **/
class Vitals
{
	public static inline final MAX:Int = 20;
	static inline final HURT_TICKS:Int = 10;
	static inline final BLINK_TICKS:Int = 20;

	public var health(default, null):Int = MAX;

	/** What the hearts showed before the last hit. **/
	public var before(default, null):Int = MAX;

	/** Ticks since it died. **/
	public var deadFor(default, null):Int = 0;

	var hurt:Int = 0;
	var blink:Int = 0;

	public function new() {}

	public function tick():Void
	{
		if (hurt > 0)
			hurt--;
		if (blink > 0 && --blink == 0)
			before = health;
		if (isDead())
			deadFor++;
	}

	public function damage(amount:Int):Void
	{
		before = health;
		health = Std.int(Math.max(0, health - amount));
		hurt = HURT_TICKS;
		blink = BLINK_TICKS;
	}

	public inline function isDead():Bool
		return health <= 0;

	/** Whether it's drawn red. **/
	public inline function isRed():Bool
		return hurt > 0 || isDead();

	/** The hearts blink white in every other 3 ticks. **/
	public inline function isBlinking():Bool
		return blink > 0 && Std.int(blink / 3) % 2 == 1;

	/** How far the view turns to the side, in degrees. **/
	public function tilt(part:Float):Float
	{
		var result:Float = 0;
		if (isDead())
			result += 40 - 8000 / (Math.min(deadFor + part, 20) + 200);
		final left:Float = (hurt - part) / HURT_TICKS;
		if (left >= 0)
			result -= Math.sin(Math.pow(left, 4) * Math.PI) * 14;
		return result;
	}

	/** How far it fell over, in degrees. **/
	public function fallenOver(part:Float):Float
		return isDead() ? 90 * Math.min(1, Math.sqrt(Math.max(0, deadFor + part - 1) / 20 * 1.6)) : 0;
}
