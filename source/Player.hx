package;

import flixel.math.FlxMath;
import foxlite.FoxModel;
import foxlite.group.FoxObjectGroup;
import foxlite.material.FoxMaterial;
import foxlite.math.EulerOrder;

/** A Minecraft player. It looks at -Z when it isn't turned. **/
class Player extends FoxObjectGroup
{
	public static inline final EYES:Float = 1.62;
	public static inline final SNEAK_EYES:Float = 1.27;

	/** How much lower it's drawn when it crouches. **/
	public static inline final SNEAK_DOWN:Float = 0.125;

	final head:FoxModel;
	final body:FoxModel;
	final rightArm:FoxModel;
	final leftArm:FoxModel;
	final rightLeg:FoxModel;
	final leftLeg:FoxModel;
	// How it is in this tick and was in the last one, in degrees
	var bodyYaw:Float = 180;
	var lastBodyYaw:Float = 180;
	var walked:Float = 0;
	var walkSpeed:Float = 0;
	var lastWalkSpeed:Float = 0;
	var age:Float = 0;

	public function new(material:FoxMaterial)
	{
		super();
		// Pixels to blocks, players are a bit smaller than their model
		setScale(0.9375 / 16, 0.9375 / 16, 0.9375 / 16);

		head = part(material, 0, 24, 0, [-4, 0, -4], [8, 8, 8], [0, 0], [32, 0], 0.5);
		body = part(material, 0, 24, 0, [-4, -12, -2], [8, 12, 4], [16, 16], [16, 32], 0.25);
		rightArm = part(material, 5, 22, 0, [-1, -10, -2], [4, 12, 4], [40, 16], [40, 32], 0.25);
		leftArm = part(material, -5, 22, 0, [-3, -10, -2], [4, 12, 4], [32, 48], [48, 48], 0.25);
		rightLeg = part(material, 1.9, 12, 0, [-2, -12, -2], [4, 12, 4], [0, 16], [0, 32], 0.25);
		leftLeg = part(material, -1.9, 12, 0, [-2, -12, -2], [4, 12, 4], [16, 48], [0, 48], 0.25);
		
	}

	/** What LivingEntity does. Minecraft has no animation for ladders, only for moving sideways. **/
	public function tick(moveX:Float, moveZ:Float, yaw:Float):Void
	{
		age++;
		final moved:Float = Math.sqrt(moveX * moveX + moveZ * moveZ);
		lastWalkSpeed = walkSpeed;
		walkSpeed += (Math.min(moved * 4, 1) - walkSpeed) * 0.4;
		walked += walkSpeed;

		lastBodyYaw = bodyYaw;
		var wanted:Float = bodyYaw;
		if (moved * moved > 0.0025)
		{
			wanted = Math.atan2(-moveX, -moveZ) * 180 / Math.PI;
			final away:Float = Math.abs(wrap(yaw - wanted));
			if (away > 95 && away < 265)
				wanted -= 180;
		}
		bodyYaw += wrap(wanted - bodyYaw) * 0.3;
		final head:Float = wrap(yaw - bodyYaw);
		if (Math.abs(head) > 50)
			bodyYaw += head - (head > 0 ? 50 : -50);
	}

	/** What HumanoidModel does. **/
	public function pose(part:Float, pitch:Float, yaw:Float, crouch:Bool, fallenOver:Float):Void
	{
		angleZ = fallenOver;
		angleY = lastBodyYaw + (bodyYaw - lastBodyYaw) * part;
		head.setAngle(pitch, wrap(yaw - angleY), 0);

		final speed:Float = Math.min(FlxMath.lerp(lastWalkSpeed, walkSpeed, part), 1);
		final swing:Float = Math.cos((walked - walkSpeed * (1 - part)) * 0.6662) * speed * 180 / Math.PI;
		final time:Float = age + part;
		final sway:Float = Math.sin(time * 0.067) * 0.05 * 180 / Math.PI;
		final spread:Float = (Math.cos(time * 0.09) * 0.05 + 0.05) * 180 / Math.PI;
		rightArm.setAngle(swing - sway, 0, spread);
		leftArm.setAngle(-swing + sway, 0, -spread);

		// The old way to crouch, which the mod brings back
		body.angleX = crouch ? -28.6 : 0;
		if (crouch)
		{
			rightArm.angleX -= 22.9;
			leftArm.angleX -= 22.9;
		}
		head.y = crouch ? 23 : 24;
		rightLeg.y = leftLeg.y = crouch ? 15 : 12;
		rightLeg.z = leftLeg.z = crouch ? 4 : 0;
		rightLeg.setAngle(-swing * 1.4, 0, 0);
		leftLeg.setAngle(swing * 1.4, 0, 0);
	}

	static function wrap(degrees:Float):Float
		return ((degrees + 180) % 360 + 360) % 360 - 180;

	public function setGroup(group:Int):Void
	{
		for (model in [head, body, rightArm, leftArm, rightLeg, leftLeg])
			model.groups = [group];
	}

	function part(material:FoxMaterial, x:Float, y:Float, z:Float, from:Array<Float>, size:Array<Int>, skin:Array<Int>, layer:Array<Int>, bigger:Float):FoxModel
	{
		final model:FoxModel = new FoxModel(x, y, z);
		final data:MeshData = new MeshData();
		addBox(data, from, size, skin, 0);
		addBox(data, from, size, layer, bigger);
		model.addMesh(data.build(material));
		model.frustumCulling = false;
		model.rotationOrder = EulerOrder.ZXY; // Up and down first, and then to the side
		add(model);
		return model;
	}

	static function addBox(data:MeshData, from:Array<Float>, size:Array<Int>, skin:Array<Int>, bigger:Float):Void
	{
		final x0:Float = from[0] - bigger;
		final y0:Float = from[1] - bigger;
		final z0:Float = from[2] - bigger;
		final x1:Float = from[0] + size[0] + bigger;
		final y1:Float = from[1] + size[1] + bigger;
		final z1:Float = from[2] + size[2] + bigger;
		final w:Int = size[0];
		final h:Int = size[1];
		final d:Int = size[2];

		function uv(x:Int, y:Int, width:Int, height:Int):Array<Float>
			return [(skin[0] + x) / 64, (skin[1] + y) / 64, (skin[0] + x + width) / 64, (skin[1] + y + height) / 64];

		// Its right is +X
		data.quad([[x1, y1, z1], [x1, y1, z0], [x1, y0, z0], [x1, y0, z1]], [1, 0, 0], uv(0, d, d, h), [0.55, 0.55, 0.55, 0.55]);
		data.quad([[x1, y1, z0], [x0, y1, z0], [x0, y0, z0], [x1, y0, z0]], [0, 0, -1], uv(d, d, w, h), [0.8, 0.8, 0.8, 0.8]);
		data.quad([[x0, y1, z0], [x0, y1, z1], [x0, y0, z1], [x0, y0, z0]], [-1, 0, 0], uv(d + w, d, d, h), [0.55, 0.55, 0.55, 0.55]);
		data.quad([[x0, y1, z1], [x1, y1, z1], [x1, y0, z1], [x0, y0, z1]], [0, 0, 1], uv(d * 2 + w, d, w, h), [0.8, 0.8, 0.8, 0.8]);
		data.quad([[x1, y1, z1], [x0, y1, z1], [x0, y1, z0], [x1, y1, z0]], [0, 1, 0], uv(d, 0, w, d), [1.0, 1.0, 1.0, 1.0]);
		data.quad([[x1, y0, z1], [x0, y0, z1], [x0, y0, z0], [x1, y0, z0]], [0, -1, 0], uv(d + w, 0, w, d), [0.4, 0.4, 0.4, 0.4]);
	}
}
