import 'package:flutter/widgets.dart';

/// Mobile counterpart of web/index.html, visible while the catalog loads.
class StartupSplash extends StatefulWidget {
  const StartupSplash({super.key});

  @override
  State<StartupSplash> createState() => _StartupSplashState();
}

class _StartupSplashState extends State<StartupSplash> with SingleTickerProviderStateMixin {
  late final _loading = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
  late final _slide = Tween<Offset>(begin: const Offset(-1, 0), end: const Offset(2.6, 0)).animate(_loading.drive(CurveTween(curve: Curves.easeInOut)));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _loading.stop();
    } else if (!_loading.isAnimating) {
      _loading.repeat();
    }
  }

  @override
  void dispose() {
    _loading.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: ColoredBox(
      color: const Color(0xFF0B0913),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 20,
            children: [
              ClipRRect(borderRadius: BorderRadius.circular(24), child: Image.asset('web/icons/Icon-192.png', width: 96, height: 96)),
              const Text(
                'LangQuest',
                style: TextStyle(inherit: false, color: Color(0xFFF4F1FA), fontSize: 18, fontWeight: FontWeight.w600, height: 1.2),
              ),
              ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: SizedBox(
                  width: 112,
                  height: 4,
                  child: ColoredBox(
                    color: const Color(0x1FFFFFFF),
                    child: MediaQuery.disableAnimationsOf(context)
                        ? const ColoredBox(color: Color(0x99F2A93B))
                        : Align(
                            alignment: Alignment.centerLeft,
                            child: FractionallySizedBox(
                              widthFactor: 0.4,
                              heightFactor: 1,
                              child: SlideTransition(
                                position: _slide,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(color: const Color(0xFFF2A93B), borderRadius: BorderRadius.circular(2)),
                                ),
                              ),
                            ),
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
