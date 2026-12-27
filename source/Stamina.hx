package;

/** What the mod's LadderClimbHandler does: climbing fast makes tired. **/
class Stamina
{
	static inline final MAX:Float = 400;
	static inline final RECOVERED:Float = 100;
	static inline final REST:Int = 20;

	public var left:Float = MAX;
	public var boosting:Bool = false;
	/** It ran out, and climbing is slower until it recovers. **/
	public var tired:Bool = false;

	/** How much it's seen that it climbs fast, or that it's tired. **/
	public var fastLook:Float = 0;

	public var tiredLook:Float = 0;

	var rest:Int = 0;
	var wasHeld:Bool = false;
	var pulse:Float = 0;

	public function new() {}

	public function tick(held:Bool, onLadder:Bool, blue:Bool):Void
	{
		if (rest > 0)
			rest--;
		if (wasHeld && !held)
			rest = REST;
		wasHeld = held;

		boosting = held && onLadder && !tired && rest == 0 && left > 0;
		if (boosting)
		{
			left--;
			if (left <= 0)
			{
				left = 0;
				tired = true;
				boosting = false;
			}
		}
		else
			left = Math.min(MAX, left + 0.8);
		if (left >= RECOVERED)
			tired = false;
		if (blue)
		{
			left = MAX;
			tired = false;
		}

		fastLook += ((boosting ? 1 : 0) - fastLook) * 0.2;
		tiredLook += ((tired ? 1 : 0) - tiredLook) * 0.2;
		pulse = (pulse + 0.4) % (Math.PI * 2);
	}

	public inline function part():Float
		return left / MAX;

	/** The white edges, which pulse. **/
	public inline function white():Float
		return fastLook * 0.03 * (0.3 + 0.7 * (0.5 + 0.5 * Math.sin(pulse)));

	public inline function black():Float
		return tiredLook * 0.38;
}
