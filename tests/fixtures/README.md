# Android Echo fixture

`eridan-echo-stage3.profile` is the unmodified Defold save from a Linux test
playthrough on Defold 1.14.1 after extracting the forest guardian's core.
It contains only test game state: both Eridan II contracts, banked forest
core, 163 credits after three completed expeditions, Pulse selected, no
active checkpoint. The two terminal slots in that test were identical.
The next Eridan II expedition generates seed 1636322743.

The Android touch probe copies it into both slots of its disposable smoke app
after the early-story tests. From that point the route, fight, cargo, cold
resume and payout run through the normal game on Android. No fixture is part
of the regular game bundle or reads any user save.

## Состояние перед обсерваторией

`eridan-observatory-stage5.profile` — новый профиль Defold 1.14.1, записанный
в Linux через штатное хранилище для теста. Он содержит только синтетические
отметки пяти предыдущих этапов, 0 кредитов, 0 экспедиций и не содержит
активной вылазки. Ни одно кольцо ещё не повёрнуто, карта не доставлена.
Обе копии профиля в изолированном Android smoke-приложении заменяются перед
проверкой. Маршрут, головоломка, перезапуск, эвакуация и начисление идут
через обычный интерфейс; в игровой APK этот файл не включается.
