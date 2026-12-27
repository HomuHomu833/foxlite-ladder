package;

/** Moves like a player of Minecraft, in its ticks. **/
class Walker
{
	static inline final HALF:Float = 0.3;
	static inline final TALL:Float = 1.8;
	static inline final CROUCH_TALL:Float = 1.5;
	static inline final STEP:Float = 0.6;
	static inline final CLIMB:Float = 0.1176;
	static inline final FAST_CLIMB:Float = 0.2352;
	static inline final TIRED_CLIMB:Float = 0.0882;
	static inline final LADDER_DEPTH:Float = 3 / 16;

	public var x:Float;
	public var y:Float;
	public var z:Float;
	public var lastX:Float;
	public var lastY:Float;
	public var lastZ:Float;
	public var onLadder:Bool = true;
	public var onGround:Bool = false;
	public var crouching:Bool = false;
	public final stamina:Stamina = new Stamina();

	final tower:Tower;
	var speedX:Float = 0;
	var speedY:Float = 0;
	var speedZ:Float = 0;
	var hitWall:Bool = false;
	var fallen:Float = 0;

	/** How far it fell when it landed in the last tick, or 0. **/
	public var landed(default, null):Float = 0;

	var jumpDelay:Int = 0;
	var ladderY:Float;

	public function new(tower:Tower, x:Float, y:Float, z:Float)
	{
		this.tower = tower;
		lastX = this.x = x;
		lastY = this.y = ladderY = y;
		lastZ = this.z = z;
	}

	/**
		In the order of LocalPlayer.aiStep and LivingEntity.travel.

		@param forward From -1 to 1, like `right`
		@param yaw Where it looks at, in radians
	**/
	public function tick(forward:Float, right:Float, yaw:Float, jump:Bool, sneak:Bool, sprint:Bool, blue:Bool):Void
	{
		landed = 0;
		lastX = x;
		lastY = y;
		lastZ = z;

		stamina.tick(sprint, touchesLadder(), blue);
		crouching = isFree(0, 0, 0, CROUCH_TALL) && (sneak || !isFree(0, 0, 0, TALL));
		final slow:Float = crouching ? 0.3 : 1;
		// Whoever touches a wall can't sprint, so nobody does on a ladder
		final sprinting:Bool = sprint && forward > 0 && !crouching && !hitWall;

		speedX = cut(speedX);
		speedY = cut(speedY);
		speedZ = cut(speedZ);

		final sin:Float = Math.sin(yaw);
		final cos:Float = Math.cos(yaw);
		if (jumpDelay > 0)
			jumpDelay--;
		if (!jump)
			jumpDelay = 0;
		else if (onGround && jumpDelay == 0)
		{
			jumpDelay = 10;
			speedY = 0.42;
			if (sprinting)
			{
				speedX -= sin * 0.2;
				speedZ -= cos * 0.2;
			}
		}

		forward *= slow * 0.98;
		right *= slow * 0.98;
		final length:Float = Math.max(1, Math.sqrt(forward * forward + right * right));
		final push:Float = (onGround ? 0.1 : 0.02) * (sprinting ? 1.3 : 1) / length;
		final friction:Float = onGround ? 0.546 : 0.91;
		speedX += (cos * right - sin * forward) * push;
		speedZ += (-sin * right - cos * forward) * push;

		if (touchesLadder())
		{
			fallen = 0;
			speedX = Math.max(-0.15, Math.min(0.15, speedX));
			speedZ = Math.max(-0.15, Math.min(0.15, speedZ));
			speedY = sneak && speedY < 0 ? 0 : Math.max(-0.15, speedY);
		}

		move(sneak);
		onLadder = touchesLadder();
		if (onLadder && (hitWall || jump))
			speedY = stamina.boosting ? FAST_CLIMB : stamina.tired ? TIRED_CLIMB : CLIMB;
		else
			speedY = (speedY - 0.08) * 0.98;
		speedX *= friction;
		speedZ *= friction;

		// shortcut: whoever falls in the blue part goes back to the ladder, as falls don't hurt there and never end
		if (onLadder || onGround)
			ladderY = y;
		else if (blue && y < ladderY - 60)
		{
			lastX = x = Tower.AXIS;
			lastZ = z = 9.5125;
			lastY = y = ladderY;
			speedX = speedY = speedZ = fallen = 0;
		}
	}

	static inline function cut(speed:Float):Float
		return Math.abs(speed) < 0.003 ? 0 : speed;

	/** How far it's falling. **/
	public inline function falling():Float
		return fallen;

	inline function touchesLadder():Bool
		return Tower.hasLadder(Math.floor(x), Math.floor(y), Math.floor(z));

	function move(sneak:Bool):Void
	{
		if (sneak && speedY <= 0 && (onGround || (fallen < STEP && !isFree(0, fallen - STEP, 0, 0))))
			stayOnEdge();

		final wantedX:Float = speedX;
		final wantedY:Float = speedY;
		final wantedZ:Float = speedZ;
		final movedY:Float = clip(1, wantedY);
		y += movedY;
		// The longer way goes first
		var movedX:Float = 0;
		if (Math.abs(wantedX) >= Math.abs(wantedZ))
			x += movedX = clip(0, wantedX);
		final movedZ:Float = clip(2, wantedZ);
		z += movedZ;
		if (Math.abs(wantedX) < Math.abs(wantedZ))
			x += movedX = clip(0, wantedX);

		onGround = wantedY < 0 && movedY != wantedY;
		if (onGround)
			landed = fallen;
		fallen = onGround ? 0 : movedY < 0 ? fallen - movedY : fallen;
		if (movedY != wantedY)
			speedY = 0;
		final hitX:Bool = Math.abs(movedX - wantedX) >= 0.00001;
		final hitZ:Bool = Math.abs(movedZ - wantedZ) >= 0.00001;
		if (hitX)
			speedX = 0;
		if (hitZ)
			speedZ = 0;
		hitWall = hitX || hitZ;
	}

	/** Who sneaks doesn't walk off a block. **/
	function stayOnEdge():Void
	{
		while (speedX != 0 && isFree(speedX, -STEP, 0, 0))
			speedX = less(speedX);
		while (speedZ != 0 && isFree(0, -STEP, speedZ, 0))
			speedZ = less(speedZ);
		while (speedX != 0 && speedZ != 0 && isFree(speedX, -STEP, speedZ, 0))
		{
			speedX = less(speedX);
			speedZ = less(speedZ);
		}
	}

	static inline function less(speed:Float):Float
		return Math.abs(speed) <= 0.05 ? 0 : speed - (speed > 0 ? 0.05 : -0.05);

	/** Whether nothing is there, from as much lower as `down` up to `top` over the feet. **/
	function isFree(moveX:Float, down:Float, moveZ:Float, top:Float):Bool
	{
		final from:Array<Float> = [x + moveX - HALF, y + down, z + moveZ - HALF];
		final to:Array<Float> = [x + moveX + HALF, y + top, z + moveZ + HALF];
		for (box in boxes(from, to))
		{
			var inside:Bool = true;
			for (i in 0...3)
				if (to[i] <= box.low[i] + 0.0000001 || from[i] >= box.high[i] - 0.0000001)
					inside = false;
			if (inside)
				return false;
		}
		return true;
	}

	/** How far it can go before something is in the way. **/
	function clip(axis:Int, distance:Float):Float
	{
		if (distance == 0)
			return 0;
		final tall:Float = crouching ? CROUCH_TALL : TALL;
		final from:Array<Float> = [x - HALF, y, z - HALF];
		final to:Array<Float> = [x + HALF, y + tall, z + HALF];
		// Everything on the way there, a fall can be faster than a block in every tick
		final wayFrom:Array<Float> = from.copy();
		final wayTo:Array<Float> = to.copy();
		if (distance < 0)
			wayFrom[axis] += distance;
		else
			wayTo[axis] += distance;
		var result:Float = distance;
		for (box in boxes(wayFrom, wayTo))
			result = clipBox(axis, result, from, to, box.low, box.high);
		return result;
	}

	/** The blocks around there, and the ladders. **/
	function boxes(from:Array<Float>, to:Array<Float>):Array<{low:Array<Float>, high:Array<Float>}>
	{
		final result:Array<{low:Array<Float>, high:Array<Float>}> = [];
		for (blockX in Math.floor(from[0]) - 1...Math.floor(to[0]) + 2)
			for (blockY in Math.floor(from[1]) - 1...Math.floor(to[1]) + 2)
				for (blockZ in Math.floor(from[2]) - 1...Math.floor(to[2]) + 2)
				{
					final low:Array<Float> = [blockX, blockY, blockZ];
					final high:Array<Float> = [blockX + 1, blockY + 1, blockZ + 1];
					if (tower.hasWire(blockX, blockY, blockZ))
					{
						// Nobody can jump over them
						low[0] += Tower.WIRE_SIDE;
						high[0] -= Tower.WIRE_SIDE;
						high[1] += 0.5;
					}
					else if (!tower.isSolid(blockX, blockY, blockZ))
					{
						if (!Tower.hasLadder(blockX, blockY, blockZ))
							continue;
						for (at in Tower.LADDERS)
							if (at[0] == blockX && at[1] == blockZ)
								for (i in [0, 2])
								{
									final wall:Int = at[i == 0 ? 2 : 3];
									if (wall > 0)
										low[i] = high[i] - LADDER_DEPTH;
									else if (wall < 0)
										high[i] = low[i] + LADDER_DEPTH;
								}
					}
					result.push({low: low, high: high});
				}
		return result;
	}

	static function clipBox(axis:Int, distance:Float, from:Array<Float>, to:Array<Float>, low:Array<Float>, high:Array<Float>):Float
	{
		for (i in 0...3)
			if (i != axis && (to[i] <= low[i] + 0.0000001 || from[i] >= high[i] - 0.0000001))
				return distance;
		if (distance > 0 && to[axis] <= low[axis] + 0.0000001)
			return Math.max(0, Math.min(distance, low[axis] - to[axis]));
		if (distance < 0 && from[axis] >= high[axis] - 0.0000001)
			return Math.min(0, Math.max(distance, high[axis] - from[axis]));
		return distance;
	}
}
