package;

import flixel.math.FlxMath;
import foxlite.FoxModel;
import foxlite.FoxScene;
import foxlite.material.FoxMaterial;
import foxlite.mesh.FoxMesh;

private typedef Part =
{
	final walls:Array<FoxMesh>;
	final cubes:Map<Int, String>;
	final wires:Map<Int, Bool>;
	final height:Int;
}

/** The shaft, which goes on forever by moving its pieces up with the player, and its ladder. **/
class Tower
{
	/** The middle of the shaft. **/
	public static inline final AXIS:Float = 5.5;

	/** Where the mod starts to build it. **/
	public static inline final BOTTOM:Int = -2030;

	/** Where the blue part starts: the mod builds 96 blocks ahead, and there the next piece is over the build limit. **/
	public static inline final PEAK_Y:Float = -87;

	/** The blocks that have a ladder on every wall: their X, Z, and where the wall is. **/
	public static final LADDERS:Array<Array<Int>> = [[5, 9, 0, 1], [5, 1, 0, -1], [1, 5, -1, 0], [9, 5, 1, 0]];

	static inline final BELOW:Int = 2;
	static inline final ABOVE:Int = 5;
	static inline final LADDER_LENGTH:Int = 16;
	static inline final LADDER_PIECES:Int = 12;

	static final SIDES:Array<Array<Int>> = [[1, 0, 0], [-1, 0, 0], [0, 1, 0], [0, -1, 0], [0, 0, 1], [0, 0, -1]];

	final start:Part;
	final middle:Part;
	final pieces:Array<FoxModel> = [];
	final ladders:Array<FoxModel> = [];
	final wallMaterial:String->FoxMaterial;
	final materials:Map<String, FoxMaterial> = [];
	var lowest:Int = -1;

	public function new(scene:FoxScene, wallMaterial:String->FoxMaterial, ladderMaterial:FoxMaterial)
	{
		this.wallMaterial = wallMaterial;
		start = load('ladder_start', false);
		middle = load('ladder_south', true);

		for (_ in 0...BELOW + ABOVE + 1)
		{
			final piece:FoxModel = new FoxModel();
			piece.frustumCulling = false; // Its size isn't known, as its meshes change
			pieces.push(piece);
			scene.add(piece);
		}

		final data:MeshData = new MeshData();
		for (at in LADDERS)
		{
			// Its middle, and to the right as seen from inside
			final x:Float = at[0] + 0.5 + at[2] * 0.45;
			final z:Float = at[1] + 0.5 + at[3] * 0.45;
			final rightX:Float = -at[3] * 0.5;
			final rightZ:Float = at[2] * 0.5;
			for (y in 0...LADDER_LENGTH)
				data.quad([[x - rightX, y + 1, z - rightZ], [x + rightX, y + 1, z + rightZ], [x + rightX, y, z + rightZ], [x - rightX, y, z - rightZ]], [-at[2], 0, -at[3]], [0, 0, 1, 1]);
		}
		final ladder:FoxMesh = data.build(ladderMaterial);
		for (_ in 0...LADDER_PIECES)
		{
			final model:FoxModel = new FoxModel();
			model.addMesh(ladder);
			ladders.push(model);
			scene.add(model);
		}
	}

	static inline final WIRE_BLOCK:String = 'belowland:scrambled_wires';

	/** The walls of wire go along Z, this is how much of them is empty on both sides. **/
	public static inline final WIRE_SIDE:Float = 5 / 16;

	/** Whether there is a whole block there. **/
	public function isSolid(x:Int, y:Int, z:Int):Bool
	{
		if (x < 0 || z < 0 || x >= 11 || z >= 11 || y < BOTTOM)
			return true;
		return partAt(y).cubes.exists(indexOf(x, y, z));
	}

	public function hasWire(x:Int, y:Int, z:Int):Bool
		return x >= 0 && z >= 0 && x < 11 && z < 11 && y >= BOTTOM && partAt(y).wires.exists(indexOf(x, y, z));

	/** The name of the block there, or null. **/
	public function blockAt(x:Int, y:Int, z:Int):Null<String>
	{
		if (hasWire(x, y, z))
			return WIRE_BLOCK;
		if (x < 0 || z < 0 || x >= 11 || z >= 11 || y < BOTTOM)
			return null;
		return partAt(y).cubes.get(indexOf(x, y, z));
	}

	/** Whether that point is in a block. **/
	public function isInside(x:Float, y:Float, z:Float):Bool
	{
		final blockX:Int = Math.floor(x);
		final blockY:Int = Math.floor(y);
		final blockZ:Int = Math.floor(z);
		if (isSolid(blockX, blockY, blockZ))
			return true;
		return hasWire(blockX, blockY, blockZ) && x > blockX + WIRE_SIDE && x < blockX + 1 - WIRE_SIDE;
	}

	inline function partAt(y:Int):Part
		return y - BOTTOM < start.height ? start : middle;

	function indexOf(x:Int, y:Int, z:Int):Int
	{
		final height:Int = y - BOTTOM;
		return x + (z + (height < start.height ? height : (height - start.height) % middle.height) * 11) * 11;
	}

	/** Whether that block has a ladder. **/
	public static function hasLadder(x:Int, y:Int, z:Int):Bool
	{
		for (at in LADDERS)
			if (at[0] == x && at[1] == z)
				return y > BOTTOM;
		return false;
	}

	public function update(y:Float, wallsVisible:Bool):Void
	{
		y -= BOTTOM;
		final here:Int = y < start.height ? 0 : 1 + Math.floor((y - start.height) / middle.height);
		final first:Int = here > BELOW ? here - BELOW : 0;
		for (i => piece in pieces)
		{
			piece.visible = wallsVisible;
			if (first == lowest)
				continue;
			final number:Int = first + i;
			piece.meshes = (number == 0 ? start : middle).walls;
			piece.y = BOTTOM + (number == 0 ? 0 : start.height + (number - 1) * middle.height);
		}
		lowest = first;

		final bottom:Int = FlxMath.maxInt(0, Math.floor(y / LADDER_LENGTH) - 4);
		for (i => model in ladders)
		{
			model.visible = wallsVisible;
			model.y = BOTTOM + 1 + (bottom + i) * LADDER_LENGTH;
		}
	}

	function load(name:String, repeats:Bool):Part
	{
		final structure:Dynamic = Files.structure(name);
		final palette:Array<Dynamic> = structure.palette;
		final size:Array<Int> = structure.size;
		final width:Int = size[0];
		final height:Int = size[1];
		final depth:Int = size[2];
		final blocks:Array<Dynamic> = structure.blocks;
		final cubes:Map<Int, String> = [];
		final wires:Array<Array<Int>> = [];

		inline function index(x:Int, y:Int, z:Int):Int
			return x + (z + y * depth) * width;

		for (block in blocks)
		{
			final id:String = palette[block.state].Name;
			final at:Array<Int> = block.pos;
			switch (id)
			{
				case 'minecraft:air', 'minecraft:ladder', 'minecraft:lever', 'minecraft:iron_trapdoor':
				case 'belowland:scrambled_wires_wall':
					wires.push(at);
				default:
					cubes.set(index(at[0], at[1], at[2]), id);
			}
		}

		// Above and below are the same walls again
		function filled(x:Int, y:Int, z:Int):Bool
		{
			if (x < 0 || z < 0 || x >= width || z >= depth || (y < 0 && !repeats))
				return false;
			return cubes.exists(index(x, y >= height ? y - height + (repeats ? 0 : 1) : y < 0 ? y + height : y, z));
		}

		final meshes:Map<String, MeshData> = [];
		function meshOf(id:String):MeshData
		{
			var data:Null<MeshData> = meshes.get(id);
			if (data == null)
				meshes.set(id, data = new MeshData());
			return data;
		}

		for (y in 0...height)
			for (z in 0...depth)
				for (x in 0...width)
				{
					final id:Null<String> = cubes.get(index(x, y, z));
					if (id == null)
						continue;
					for (side in SIDES)
						if (!filled(x + side[0], y + side[1], z + side[2]) && !isOutside(x + side[0], z + side[2], width, depth))
							addSide(meshOf(id), x, y, z, side);
				}

		for (at in wires)
			addWire(meshOf('belowland:scrambled_wires'), at[0], at[1], at[2]);

		return {cubes: cubes, wires: [for (at in wires) index(at[0], at[1], at[2]) => true], walls: [for (id => data in meshes) data.build(materialOf(id))], height: height};
	}

	static inline function isOutside(x:Int, z:Int, width:Int, depth:Int):Bool
		return x < 0 || z < 0 || x >= width || z >= depth;

	function materialOf(id:String):FoxMaterial
	{
		var material:Null<FoxMaterial> = materials.get(id);
		if (material == null)
			materials.set(id, material = wallMaterial(id));
		return material;
	}

	// Up and right of a side, seen from outside
	static function axesOf(side:Array<Int>):{up:Array<Int>, right:Array<Int>}
	{
		final up:Array<Int> = side[1] == 0 ? [0, 1, 0] : [0, 0, -side[1]];
		return {
			up: up,
			right: [up[1] * side[2] - up[2] * side[1], up[2] * side[0] - up[0] * side[2], up[0] * side[1] - up[1] * side[0]]
		};
	}

	static function addSide(data:MeshData, x:Int, y:Int, z:Int, side:Array<Int>):Void
	{
		final axes:{up:Array<Int>, right:Array<Int>} = axesOf(side);
		final up:Array<Int> = axes.up;
		final right:Array<Int> = axes.right;
		final block:Array<Int> = [x, y, z];
		final corners:Array<Array<Float>> = [];
		for (corner in [[-1, 1], [1, 1], [1, -1], [-1, -1]])
			corners.push([for (c in 0...3) block[c] + 0.5 + (side[c] + right[c] * corner[0] + up[c] * corner[1]) / 2]);
		// How bright Minecraft draws every side, the mod turns smooth lighting off
		final shade:Float = side[1] > 0 ? 1 : side[1] < 0 ? 0.5 : side[2] != 0 ? 0.8 : 0.6;
		data.quad(corners, [side[0], side[1], side[2]], [0, 0, 1, 1], [shade, shade, shade, shade]);
	}

	// A thin wall that goes along Z
	static function addWire(data:MeshData, x:Int, y:Int, z:Int):Void
	{
		for (side in [-1, 1])
		{
			final at:Float = x + 0.5 + side * 3 / 16;
			final left:Float = side > 0 ? z + 1 : z;
			final right:Float = side > 0 ? z : z + 1;
			data.quad([[at, y + 1, left], [at, y + 1, right], [at, y, right], [at, y, left]], [side, 0, 0], [0, 0, 1, 1], [0.6, 0.6, 0.6, 0.6]);
		}
	}
}
