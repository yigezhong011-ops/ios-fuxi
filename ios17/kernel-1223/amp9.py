# amp9：显卡放行名单分档。fuxi-metal-widgets 默认 1 = 和以前完全一样；2 = 加健康/健身/查找/SBRendererService/截图；3 = 再加 AegirPoster、WeatherPoster
import pathlib, sys
w = pathlib.Path.home() / 'i17/ws'
def edit(p, pairs):
    f = w / p; s = f.read_text()
    for a, b in pairs:
        assert s.count(a) == 1, (p, a[:60], s.count(a)); s = s.replace(a, b)
    if '--apply' in sys.argv: f.write_text(s)
    print('可以改' if '--apply' not in sys.argv else '已改', p)
L = 'PosterBoard,CollectionsPoster,PhotosPosterProvider,KaleidoscopePoster,Preferences,Maps,com.apple.MapKit,CoreLocationVani,chronod,FitnessWidget,AppStore,Weather,MobileNotes,MobileSlideShow'
base = 'backboardd,iconservicesagent,WidgetRenderer_Default,' + L
old = f'accelerator->setProperty("NativeSandboxGrantProcess", bootArg("fuxi-metal-widgets", 1) ? "{base}" : "backboardd,iconservicesagent");'
two = base + ',SBRendererService,Health,Fitness,FindMy,ScreenshotServicesService'
new = (f'// fuxi 2026-12-23: 0 = the two servers only, 1 = the old list (default), 2 = plus apps the log showed refused, 3 = plus the two live posters\n'
       f'    const unsigned grantLevel = bootArg("fuxi-metal-widgets", 1);\n'
       f'    accelerator->setProperty("NativeSandboxGrantProcess", !grantLevel ? "backboardd,iconservicesagent" : grantLevel == 2 ? "{two}"\n'
       f'        : grantLevel == 3 ? "{two},AegirPoster,WeatherPoster" : "{base}");\n'
       f'    if (grantLevel > 1) IOLog("fuxi gpu: grant list level %u\\n", grantLevel);')
edit('device/package/GpuPowerProbe.cpp', [(old, new)])
edit('UniXNU/drivers/Adreno740/NativeAdrenoPublish.cpp', [(
 '        if(!kernel && !strncmp(who,"AegirPoster",sizeof who)) {\n',
 '        unsigned grantLevel=1;PE_parse_boot_argn("fuxi-metal-widgets",&grantLevel,sizeof grantLevel);   // 3 = let it in (2026-12-23)\n'
 '        if(!kernel && grantLevel!=3 && !strncmp(who,"AegirPoster",sizeof who)) {\n')])
