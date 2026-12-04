# Convergence of Worlds — Godot Edition

لعبة Ascension Action RPG مبنية باستخدام Godot 4.7.

## التشغيل

1. ثبّت Godot 4.7 أو أحدث.
2. افتح هذا المجلد في Godot.
3. اضغط **Run Project** أو نفّذ:

```bash
godot --path .
```

المشهد الرئيسي هو `scenes/main.tscn`.

## التحكم

- الحركة: `W A S D` أو الأسهم
- القفز: `Space`
- الهجوم: `J` أو زر الفأرة الأيسر
- المهارات: `1`, `2`, `3`
- شجرة الروح: `K`
- البوابة: `E`
- الصندوق: `F`

النموذج `assets/models/player.glb` مستخدم داخل `scripts/player.gd` مع بديل إجرائي عند تعذر تحميله.

tes TaskMesh