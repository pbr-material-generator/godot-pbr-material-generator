# PBR Material Generator

A Godot 4 editor addon that turns an image of a surface into a seamless PBR material without
visible tiling.

![A crop of a stone texture and the material made from it, on a sphere](docs/images/overview.jpg)

Open a photo or a screenshot, crop a flat patch of the surface and export a material. The addon
makes the albedo, height, normal and ORM (occlusion, roughness, metallic) maps, makes them tile
without seams, and hides the repetition with hex-tiling. Everything runs inside the editor.

## Features

- **Full set of maps** from one image: albedo, height, normal and ORM.
- **Image preparation:** crop, perspective correction, lighting removal and JPEG cleanup.
- **Seamless edges**, and *Grow sample* to make a small crop larger.
- **No visible tiling:** the exported material uses hex-tiling on all three textures.
- **Live preview** with Cook-Torrance and Phong shading, and a repetition meter that compares
  eight tiling modes.
- **Presets** for stone, wood, brick, fabric and hand-painted surfaces.
- **Recipes:** reopen an exported material later and keep tuning it.
- **Undo and redo** for every edit in the dock.

![The dock in the Godot editor, with the crop on the source image and the material on a floor](docs/images/editor.webp)

## Requirements

Godot 4.7 or later. Works in Forward+, Mobile and Compatibility.

## Installation

1. Copy `addons/pbr_material_generator/` into your project's `addons/` folder.
2. Enable **PBR Material Generator** in *Project > Project Settings > Plugins*.

The **PBR Generator** dock opens on the right of the editor.

## Quick start

1. **Open…** an image file, or **Paste** one from the clipboard.
2. In **Image**, drag the crop onto a flat patch of the surface. If the surface is seen at an
   angle, open **Perspective** under **Stages** and drag the four corners onto it.
3. Pick a **Preset** and tune from there. Hover a parameter for its help.
4. Set **Tiles** in the **Material** section, and try the result on the selected mesh with
   **Apply to selected**.
5. **Export material…** writes the full-resolution maps and the material into a folder of your
   project.

The exported material uses the addon's shader, so keep the addon in your project.

## Choosing an image

Good results come from a flat surface under soft, even light, and from a large crop: the dock
previews a 512 px copy, but the export runs at full resolution.

The addon cannot recover:

- hard shadows and highlights, which stay in the texture;
- motion blur;
- depth that the brightness does not show. Height is estimated from brightness, so a dark stain
  reads as a hollow.

Roughness is an estimate too, so expect to adjust it.

## What gets exported

![The source crop and its albedo, height, normal and ORM maps](docs/images/maps.jpg)

| File | Contents |
|---|---|
| `<name>.tres` | The material, with hex-tiling |
| `<name>_albedo.png` | Colour (sRGB) |
| `<name>_normal.png` | Normal map, OpenGL or DirectX |
| `<name>_orm.png` | Occlusion, roughness and metallic |
| `<name>_height.png` | Height |
| `<name>_recipe.tres` | The source image and every setting, for **Open recipe…** |

The import settings of each map are set for you. An image from outside the project is copied next
to the material as `<name>_source.<ext>`, so the recipe can always find it.

**Export large PNG…** writes each map as one large image without visible repetition instead, for
use without a custom shader.

## Hiding the repetition

![Plain tiling on the left, the exported material on the right, and the repetition meter in the dock](docs/images/tiling.webp)

Hex-tiling reads the maps with a different offset and rotation in each hexagonal cell and blends
the cells. The material's inspector has these settings:

| Parameter | Effect |
|---|---|
| `tiles` | How many times the texture repeats across the mesh's UV |
| `cells` | How many cells fit in a tile |
| `rotation` | How much each cell may rotate; 0 turns rotation off |
| `cell_seed` | Picks another arrangement |

Each cell also shifts the texture, so the joints of bricks and planks break at the cell borders,
even with `rotation` at 0.

## Texture streaming

On Godot 4.8, with *Rendering > Textures > Streaming > Enabled* on and the Forward+ or Mobile
renderer, the export imports the albedo, normal and ORM maps as streamed textures, an experimental
feature of the engine. DirectX normal maps keep the regular import.

## Limitations

- The height map is exported, but the material does not use it for parallax.
- Very large photos can take a few minutes to export, so crop first.

## Image licences

A material made from an image keeps that image's licence. For a published game, use your own photos
or images whose licence allows it, such as CC0. The dock's **Credits** save the source and the
licence of the image in the recipe.

## References

- A. Efros and W. Freeman, [Image Quilting for Texture Synthesis and Transfer](https://doi.org/10.1145/383259.383296), SIGGRAPH 2001.
- L. Moisan, [Periodic Plus Smooth Image Decomposition](https://helios2.mi.parisdescartes.fr/~moisan/p+s), Journal of Mathematical Imaging and Vision, 2011.
- P. Burt and E. Adelson, [The Laplacian Pyramid as a Compact Image Code](https://doi.org/10.1109/TCOM.1983.1095851), IEEE Transactions on Communications, 1983.
- N. Otsu, [A Threshold Selection Method from Gray-Level Histograms](https://doi.org/10.1109/TSMC.1979.4310076), IEEE Transactions on Systems, Man, and Cybernetics, 1979.
- M. Mikkelsen, [Practical Real-Time Hex-Tiling](https://jcgt.org/published/0011/03/05/), JCGT, 2022.
- E. Heitz and F. Neyret, [High-Performance By-Example Noise using a Histogram-Preserving Blending Operator](https://doi.org/10.1145/3233304), 2018.
- M. Cohen, J. Shade, S. Hiller and O. Deussen, [Wang Tiles for Image and Texture Generation](https://doi.org/10.1145/882262.882265), SIGGRAPH 2003.
- R. Cook and K. Torrance, [A Reflectance Model for Computer Graphics](https://doi.org/10.1145/357290.357293), ACM Transactions on Graphics, 1982.
- B. Walter, S. Marschner, H. Li and K. Torrance, [Microfacet Models for Refraction through Rough Surfaces](https://doi.org/10.2312/EGWR/EGSR07/195-206), EGSR 2007.
- P. J. Acklam's rational approximation of the inverse normal distribution, and K. Narkowicz's fit of
  the ACES tone mapping curve (2015).

## Credits

- The labels in the dock follow the rule and the word lists of the Godot Engine Inspector (MIT). The
  notice is in the [addon's README](addons/pbr_material_generator/README.md#credits).
- The images on this page use [Rock 030](https://ambientcg.com/a/Rock030) from ambientCG (CC0 1.0).

## Authors

Joaquim Martins, Diogo Veríssimo and António von Hafe.

## License

MIT. See [LICENSE](LICENSE).
