package;

import foxlite.material.FoxMaterial;
import foxlite.mesh.FoxMesh;

/** Collects quads for a mesh. **/
class MeshData
{
	final vertices:Array<Float> = [];
	final uvs:Array<Float> = [];
	final normals:Array<Float> = [];
	final colors:Array<Float> = [];
	final indices:Array<Int> = [];

	public function new() {}

	/** Corners go around the quad from its top left, `uv` is left, top, right and bottom. `shades` is how bright each corner is. **/
	public function quad(corners:Array<Array<Float>>, normal:Array<Float>, uv:Array<Float>, ?shades:Array<Float>):Void
	{
		final first:Int = Std.int(vertices.length / 3);
		for (i in 0...4)
		{
			for (c in 0...3)
			{
				vertices.push(corners[i][c]);
				normals.push(normal[c]);
				colors.push(shades == null ? 1 : shades[i]);
			}
			colors.push(1);
			uvs.push(i == 0 || i == 3 ? uv[0] : uv[2]);
			uvs.push(i < 2 ? uv[1] : uv[3]);
		}
		// Split where it is brighter, or shaded corners look different depending on their side
		final other:Bool = shades != null && shades[0] + shades[2] < shades[1] + shades[3];
		for (i in (other ? [1, 2, 3, 1, 3, 0] : [0, 1, 2, 0, 2, 3]))
			indices.push(first + i);
	}

	public function build(material:FoxMaterial):FoxMesh
	{
		final mesh:FoxMesh = new FoxMesh();
		mesh.setArrays(vertices, uvs, indices, material, normals, colors);
		mesh.calculateBounds(vertices);
		return mesh;
	}
}
