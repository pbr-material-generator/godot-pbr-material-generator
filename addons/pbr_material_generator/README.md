# PBR Material Generator

Turns an image of a surface into a seamless PBR material without visible tiling, inside the
Godot editor. Needs Godot 4.7 or later.

1. Enable **PBR Material Generator** in *Project > Project Settings > Plugins*. The
   **PBR Generator** dock opens on the right of the editor.
2. **Open…** or **Paste** an image, crop a flat patch of the surface and pick a **Preset**.
3. **Export material…** writes the albedo, normal, ORM and height maps and a material into a
   folder of the project. The material uses this addon's shader, so keep the addon in the
   project.

Full guide: https://github.com/pbr-material-generator/godot-pbr-material-generator

A material keeps the licence of the image it was made from: for a published game, use your own
images or images whose licence allows it.

Made by Joaquim Martins, Diogo Veríssimo and António von Hafe. MIT licence: see `LICENSE` in this
folder.

## Credits

`ui/parameter_text.gd` follows the rule and the word lists that the Godot Engine 4.7.2 Inspector
uses for property names, from
https://github.com/godotengine/godot/blob/4.7.2-stable/editor/inspector/editor_property_name_processor.cpp
under this licence:

```
Copyright (c) 2014-present Godot Engine contributors (see AUTHORS.md).
Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur.

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```
