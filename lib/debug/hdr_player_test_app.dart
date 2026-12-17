import 'dart:io';
import 'package:window_manager/window_manager.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kazumi/pages/player/hdr_viewport.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

/// End-to-end diagnostic for mpv -> DXGI PQ swapchain -> Flutter DComp.
class HdrPlayerTestApp extends StatefulWidget {
  const HdrPlayerTestApp({super.key, required this.path});

  final String path;

  @override
  State<HdrPlayerTestApp> createState() => _HdrPlayerTestAppState();
}

class _HdrPlayerTestAppState extends State<HdrPlayerTestApp> {
  late final Player _player;
  late final VideoController _controller;

  @override
  void initState() {
    super.initState();
    _player = Player();
    _controller = VideoController(
      _player,
      configuration: const VideoControllerConfiguration(
        // Deliberately match the formal player's historical renderer value.
        // The Windows HDR controller must coerce this to libmpv without
        // allowing mpv to create a separate top-level window.
        vo: 'gpu-next',
        hwdec: 'd3d11va',
        windowsNativeWindow: true,
      ),
    );
    unawaited(_start());
  }

  Future<void> _start() async {
    final native = _player.platform as NativePlayer;
    await native.waitForPlayerInitialization;
    await native.setProperty('gpu-api', 'd3d11');
    await native.setProperty('d3d11-output-format', 'rgb10_a2');
    await native.setProperty('d3d11-output-csp', 'pq');
    await native.setProperty('target-trc', 'pq');
    await native.setProperty('target-prim', 'bt.2020');
    await native.setProperty('target-peak', '1000');
    await native.setProperty('inverse-tone-mapping', 'yes');
    await native.setProperty('hdr-compute-peak', 'no');
    await _player.open(Media(widget.path), play: true);
    if (Platform.environment['KAZUMI_HDR_FULLSCREEN_TEST'] == '1') {
      await Future<void>.delayed(const Duration(seconds: 3));
      if (!mounted) return;
      await _player.pause();
      await windowManager.setFullScreen(true);
      await Future<void>.delayed(const Duration(seconds: 12));
      if (!mounted) return;
      await windowManager.setFullScreen(false);
      await _player.play();
      await Future<void>.delayed(const Duration(seconds: 2));
      if (mounted) await windowManager.setFullScreen(true);
    }
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      color: Colors.transparent,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: Colors.transparent,
      ),
      home: Scaffold(
        backgroundColor: Colors.transparent,
        body: ColoredBox(
          color: Colors.black,
          child: SafeArea(
            child: Stack(
              children: [
                Positioned.fill(
                  child: HdrViewport(
                    fit: BoxFit.contain,
                    onLayout: (layout, _) async {
                      final handle = await _player.handle;
                      if (!mounted) return;
                      await const MethodChannel(
                        'com.alexmercerind/media_kit_video',
                      ).invokeMethod<void>(
                        'VideoOutputManager.SetNativeRect',
                        layout.arguments(handle),
                      );
                    },
                    child: Video(
                      controller: _controller,
                      controls: NoVideoControls,
                      fill: Colors.transparent,
                    ),
                  ),
                ),
                const Positioned(
                  left: 24,
                  top: 24,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Color(0xB0000000),
                      borderRadius: BorderRadius.all(Radius.circular(8)),
                    ),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: Text('Flutter UI over embedded mpv HDR'),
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
}
