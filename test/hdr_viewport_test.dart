import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kazumi/pages/player/hdr_viewport.dart';
import 'package:media_kit_video/media_kit_video.dart';

void main() {
  test('controller defaults preserve the configured HDR peak', () {
    const config = VideoControllerConfiguration(windowsHdrPeak: 650);
    expect(config.copyWith(hwdec: 'auto').windowsHdrPeak, 650);
  });

  testWidgets('HDR geometry follows Flutter and coalesces in-flight changes', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetDevicePixelRatio);
    final updates = <HdrLayout>[];
    final changes = <bool>[];
    final delayed = Completer<void>();
    Widget scene(double x, {BoxFit fit = BoxFit.contain, int player = 1}) =>
        Stack(
          textDirection: TextDirection.ltr,
          children: [
            Positioned(
              left: x,
              top: 4,
              width: 100,
              height: 50,
              child: HdrViewport(
                key: ValueKey(player),
                fit: fit,
                onLayout: (layout, changed) async {
                  updates.add(layout);
                  changes.add(changed);
                  if (updates.length == 2) await delayed.future;
                },
                child: const SizedBox.expand(),
              ),
            ),
          ],
        );
    await tester.pumpWidget(scene(5));
    await tester.pumpWidget(scene(5.1));
    expect(updates.single.bounds, const Rect.fromLTWH(10, 8, 200, 100));
    await tester.pumpWidget(scene(10));
    await tester.pumpWidget(scene(15));
    await tester.pumpWidget(scene(5));
    delayed.complete();
    await tester.pump();
    expect(updates.map((u) => u.bounds.left), [10, 20, 10]);
    await tester.pumpWidget(scene(5, fit: BoxFit.cover));
    await tester.pumpWidget(scene(5, fit: BoxFit.cover, player: 2));
    expect(changes, [true, false, false, true, true]);
  });
}
