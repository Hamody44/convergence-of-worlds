# Prompt — تجهيز شخصية اللاعب للـ Rig والأنيميشن

استخدم النص الإنجليزي التالي مع أداة إنشاء/تحريك الشخصيات، وأرفق معها النموذج الحالي `assets/models/player.glb` إذا كانت الأداة تقبل مرجعًا:

```text
Prepare the supplied humanoid player model for a real-time third-person action RPG in Godot 4.7. Inspect the source model first; preserve its recognizable design, proportions, materials, UVs, and texture maps. If it already contains a usable rig or animations, retain and improve them rather than replacing them unnecessarily.

DELIVERABLES
- Export a clean, game-ready, skinned humanoid character as one glTF 2.0 binary file (.glb), plus the editable source project (.blend or the tool's native project).
- The GLB must import in Godot 4.7 as a scene containing a MeshInstance3D, Skeleton3D, and AnimationPlayer (or an equivalent standard glTF animation setup). Do not deliver only a rendered image or a static mesh.
- Keep the character facing Godot's forward direction (-Z), Y-up, at a consistent human scale in meters, with the origin at the floor between the feet. Apply transforms and avoid unintended offsets.

SKELETON AND SKINNING
- Create a clean, named humanoid armature with a root/pelvis, spine, chest, neck, head, left/right clavicles, upper arms, forearms, hands, upper legs, lower legs, and feet. Add finger bones only if they deform cleanly and do not create needless complexity.
- Use normalized skin weights with smooth, believable deformation at shoulders, elbows, hips, knees, and wrists. Test the full range of motion; avoid collapsing joints, detached limbs, or mesh clipping.
- Keep the skeleton hierarchy stable and the bone names consistent across every animation. Use a single root/pelvis convention suitable for Godot's Skeleton3D and AnimationTree.

ANIMATION CLIPS
Create separate, clearly named clips with clean starts/ends and no unintended foot sliding:
1. Idle — seamless loop, subtle breathing and relaxed weight shifts.
2. Walk — seamless in-place loop, readable footfalls and natural arm swing.
3. Run — seamless in-place loop, stronger forward lean and faster footfalls.
4. Jump_Start, Jump_Loop, and Jump_Land — distinct takeoff, airborne, and landing poses.
5. Attack — a responsive, readable melee strike with anticipation, impact, and recovery.
6. Skill_1, Skill_2, and Skill_3 — three distinct, readable combat ability motions; keep each clip self-contained.
7. Dash — short, low, forward-leaning evasion pose with a clear start and recovery.
8. Hit — brief reaction that does not permanently displace the character.
9. Death — controlled fall and settle, ending in a stable pose.

For this project, movement and collision are controlled by Godot's CharacterBody3D gameplay code. Therefore make locomotion, jump, dash, attack, and skill clips in-place: do not translate the character root through the world and do not bake gameplay movement/root motion into the clips. Animate the armature only. Make loopable clips truly loopable and keep one-shot clips from looping.

GODOT IMPORT / QUALITY
- Ensure the exported model is performant for a mobile-friendly 3D game: use a sensible polygon count, a single material where practical, and keep textures/materials intact without adding unnecessary lights, cameras, rig controls, or hidden geometry.
- Use stable clip names exactly as listed above, preserve animation timing, and include all clips in the GLB animation library.
- Before export, verify the model opens in Blender/the source tool, all clips play on the same skeleton, and the exported GLB can be imported into Godot without missing textures, broken materials, scale problems, or animation errors.
- Do not modify the gameplay code, collision capsule, camera, or player controller. Deliver the asset and source project, and include a short note listing the skeleton root, clip names, clip durations, and any required import settings.
```

عند إدخال الناتج في المشروع، اجعل المشهد المستورد ابنًا مرئيًا لعقدة `PlayerVisual` داخل اللاعب؛ أبقِ `CharacterBody3D` و`CollisionShape3D` والكاميرا و`Area3D` الخاصة بالهجوم كما هي. بعدها يمكن توصيل حالات Idle/Walk/Run/Jump/Attack بالـ`AnimationTree` أو `AnimationPlayer` في سكريبت اللاعب.