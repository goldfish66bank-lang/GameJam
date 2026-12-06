IMMORTAL SOULS — КАТАКОМБЫ
================================

Что изменено
------------
- Добавлена готовая карта катакомб из архива catacombs.
- Карта подключена в основную сцену scenes/main.tscn.
- Добавлена генерация коллизий стен по изображению карты.
- Игрок и противники расставлены по доступным участкам карты.
- Камера игрока плавно следует за персонажем и ограничена размерами карты.
- Исходные тайлы пола и стен также добавлены в textures/catacombs.

Запуск
------
Открой папку immortal-souls в Godot 4.7 и запусти проект (F6/F5).
Основная сцена: res://scenes/main.tscn.

Как работает коллизия
---------------------
Скрипт scripts/catacombs_environment.gd читает карту 16x16 тайлами и
создаёт объединённые прямоугольные CollisionShape2D на тёмных стенах.
Если отдельный участок пола случайно блокируется или стена проходима,
можно настроить WALL_MEAN_LIMIT и WALL_RED_BIAS в начале скрипта.

Файлы окружения
---------------
textures/catacombs/catacombs_map_preview.png
textures/catacombs/floors_tileset.png
textures/catacombs/walls_tileset.png
scenes/catacombs_environment.tscn
scripts/catacombs_environment.gd
