import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:kazumi/pages/player/hdr_viewport.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:kazumi/pages/player/player_controller.dart';

class PlayerItemSurface extends StatefulWidget {
  const PlayerItemSurface({super.key, required this.playerController});

  final PlayerController playerController;

  @override
  State<PlayerItemSurface> createState() => _PlayerItemSurfaceState();
}

class _PlayerItemSurfaceState extends State<PlayerItemSurface> {
  static const MethodChannel _mediaKitVideoChannel = MethodChannel(
    'com.alexmercerind/media_kit_video',
  );
  static const String _androidNativeSurfaceViewType =
      'com.alexmercerind/media_kit_video/native_surface_view';

  bool get _usesWindowsDcompHdr =>
      Platform.isWindows &&
      widget.playerController.playback.usesWindowsDcompHdr;

  @override
  Widget build(BuildContext context) {
    final playerController = widget.playerController;
    return Observer(
      builder: (context) {
        Widget surface;
        if (playerController.playback.loading ||
            playerController.playback.videoController == null) {
          surface = Container(
            color: _usesWindowsDcompHdr ? Colors.transparent : Colors.black,
            child: const Center(child: CircularProgressIndicator()),
          );
        } else {
          final aspectRatioMode = playerController.panel.aspectRatioMode;
          final Widget video;
          if (playerController.playback.usesAndroidNativeMpvHdr) {
            video = _AndroidNativeSurfaceVideo(
              key: ObjectKey(playerController.playback.mediaPlayer),
              playerController: playerController,
              fit: aspectRatioMode.fit,
            );
          } else {
            video = Video(
              controller: playerController.playback.videoController!,
              controls: NoVideoControls,
              pauseUponEnteringBackgroundMode: false,
              fill: _usesWindowsDcompHdr ? Colors.transparent : Colors.black,
              fit: aspectRatioMode.fit,
              subtitleViewConfiguration: SubtitleViewConfiguration(
                style: TextStyle(
                  color: Colors.pink,
                  fontSize: 48.0,
                  background: Paint()..color = Colors.transparent,
                  decoration: TextDecoration.none,
                  fontWeight: FontWeight.bold,
                  shadows: const [
                    Shadow(
                      offset: Offset(1.0, 1.0),
                      blurRadius: 3.0,
                      color: Color.fromARGB(255, 255, 255, 255),
                    ),
                    Shadow(
                      offset: Offset(-1.0, -1.0),
                      blurRadius: 3.0,
                      color: Color.fromARGB(125, 255, 255, 255),
                    ),
                  ],
                ),
                textAlign: TextAlign.center,
                padding: const EdgeInsets.all(24.0),
              ),
            );
          }
          final frameAspectRatio = aspectRatioMode.frameAspectRatio;
          surface = frameAspectRatio == null
              ? video
              : AspectRatio(aspectRatio: frameAspectRatio, child: video);
        }

        final player = playerController.playback.mediaPlayer;
        if (!_usesWindowsDcompHdr || player == null) return surface;
        return HdrViewport(
          key: ObjectKey(player),
          fit: playerController.panel.aspectRatioMode.fit,
          onLayout: (layout, fitChanged) async {
            final handle = await player.handle;
            if (!mounted ||
                !identical(player, playerController.playback.mediaPlayer)) {
              return;
            }
            await _mediaKitVideoChannel.invokeMethod<void>(
              'VideoOutputManager.SetNativeRect',
              layout.arguments(handle),
            );
            if (fitChanged &&
                mounted &&
                identical(player, playerController.playback.mediaPlayer)) {
              final mpv = player.platform as NativePlayer;
              await mpv.setProperty(
                'keepaspect',
                layout.fit == BoxFit.fill ? 'no' : 'yes',
              );
              await mpv.setProperty(
                'panscan',
                layout.fit == BoxFit.cover ? '1' : '0',
              );
            }
          },
          child: surface,
        );
      },
    );
  }
}

class _AndroidNativeSurfaceVideo extends StatefulWidget {
  const _AndroidNativeSurfaceVideo({
    super.key,
    required this.playerController,
    required this.fit,
  });

  final PlayerController playerController;
  final BoxFit fit;

  @override
  State<_AndroidNativeSurfaceVideo> createState() =>
      _AndroidNativeSurfaceVideoState();
}

class _AndroidNativeSurfaceVideoState
    extends State<_AndroidNativeSurfaceVideo> {
  Future<int>? _handleFuture;

  @override
  void initState() {
    super.initState();
    _handleFuture = widget.playerController.playback.mediaPlayer?.handle;
  }

  @override
  void didUpdateWidget(_AndroidNativeSurfaceVideo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.fit != widget.fit) unawaited(_syncFit());
  }

  Future<void> _syncFit() async {
    final handle = await _handleFuture;
    if (!mounted || handle == null) return;
    await _PlayerItemSurfaceState._mediaKitVideoChannel.invokeMethod<void>(
      'VideoOutputManager.SetNativeFit',
      {'handle': handle.toString(), 'fit': widget.fit.name},
    );
  }

  @override
  Widget build(BuildContext context) {
    final videoController = widget.playerController.playback.videoController;
    final handleFuture = _handleFuture;
    if (videoController == null || handleFuture == null) {
      return const ColoredBox(color: Colors.black);
    }

    return FutureBuilder<int>(
      future: handleFuture,
      builder: (context, snapshot) {
        final handle = snapshot.data;
        if (handle == null) {
          return const ColoredBox(color: Colors.black);
        }
        return ValueListenableBuilder<Rect?>(
          valueListenable: videoController.rect,
          builder: (context, rect, _) {
            final width = (rect?.width ?? 1).clamp(1.0, double.infinity);
            final height = (rect?.height ?? 1).clamp(1.0, double.infinity);
            return PlatformViewLink(
              key: ValueKey('android-native-surface-$handle'),
              viewType: _PlayerItemSurfaceState._androidNativeSurfaceViewType,
              surfaceFactory: (context, controller) {
                return AndroidViewSurface(
                  controller: controller as AndroidViewController,
                  hitTestBehavior: PlatformViewHitTestBehavior.transparent,
                  gestureRecognizers:
                      const <Factory<OneSequenceGestureRecognizer>>{},
                );
              },
              onCreatePlatformView: (params) {
                return PlatformViewsService.initExpensiveAndroidView(
                    id: params.id,
                    viewType: params.viewType,
                    layoutDirection: TextDirection.ltr,
                    creationParams: {
                      'handle': handle.toString(),
                      'width': width.round().toString(),
                      'height': height.round().toString(),
                      'fit': widget.fit.name,
                    },
                    creationParamsCodec: const StandardMessageCodec(),
                    onFocus: () => params.onFocusChanged(true),
                  )
                  ..addOnPlatformViewCreatedListener(
                    params.onPlatformViewCreated,
                  )
                  ..create();
              },
            );
          },
        );
      },
    );
  }
}
