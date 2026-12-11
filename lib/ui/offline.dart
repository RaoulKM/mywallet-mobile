import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/scope.dart';

/// Puts a slim "Offline · updated at HH:MM" bar above the whole app while the server cannot be reached.
class OfflineFrame extends StatelessWidget {
  const OfflineFrame({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final show = app.offline && app.user != null;
    final mq = MediaQuery.of(context);
    final at = app.lastSync;
    final text = at == null ? app.t('offline.bannerNoDate') : app.t('offline.banner', {'time': Fmt.clock(at)});
    return Column(children: [
      AnimatedSize(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
        child: show
            ? Container(
                width: double.infinity,
                color: const Color(0xFFB8E94A),
                padding: EdgeInsets.fromLTRB(16, mq.padding.top + 6, 16, 7),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Icon(Icons.cloud_off_rounded, size: 16, color: Color(0xFF0B4A2F)),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontFamily: 'Manrope', fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF0B4A2F), decoration: TextDecoration.none)),
                  ),
                ]),
              )
            : const SizedBox(width: double.infinity),
      ),
      Expanded(child: show ? MediaQuery.removePadding(context: context, removeTop: true, child: child) : child),
    ]);
  }
}
